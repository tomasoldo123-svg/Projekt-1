-- Economy pacing simulation (a model, not a playtest). Run: lune run tools/simulate_economy.luau
-- Models one focused player: collects at min(tool rate, sweep rate), walks back to the nearest recycler
-- when storage is full, buys the next tool/storage tier as soon as affordable (cheapest first),
-- and moves to the next open region when the current one is 60% clean.
local Loader = require("../tests/loader")
local R = function(p)
	return Loader.require("src/shared/" .. p)
end
local Planets, Equipment, Rubbish = R("Config/Planets"), R("Config/Equipment"), R("Config/Rubbish")
local RubbishField, Progression, ProfileSchema, MissionLogic, MilestoneLogic =
	R("Logic/RubbishField"), R("Logic/Progression"), R("Logic/ProfileSchema"), R("Logic/MissionLogic"), R("Logic/MilestoneLogic")

local EDEN = Planets.ById.EDEN
local field = RubbishField.new(EDEN)
local WALK = 16 -- studs/s (Roblox default WalkSpeed)
local CHUNK_AREA = 4 * math.pi * EDEN.radius ^ 2 / field.chunkTotal
local regionChunks = {}
for c = 0, field.chunkTotal - 1 do
	local rid = RubbishField.regionIdOfChunk(field, c)
	regionChunks[rid] = (regionChunks[rid] or 0) + 1
end
local function itemsPerChunk(region)
	return field.regionTotals[region.id] / regionChunks[region.id]
end
local p = ProfileSchema.default(0)
local save = ProfileSchema.newPlanetSave(EDEN.layoutVersion)
p.planets.EDEN = save

local function avgValue(region)
	local sum, wsum = 0, 0
	for id, w in region.weights do
		sum += Rubbish.get(Rubbish.IndexById[id]).value * w
		wsum += w
	end
	return sum / wsum
end

local function liftable(region, tool)
	local ok, all = 0, 0
	for id, w in region.weights do
		all += w
		if Rubbish.get(Rubbish.IndexById[id]).weightClass <= tool.maxWeightClass then
			ok += w
		end
	end
	return ok / all
end

local function planetPct()
	return Progression.planetPercent(save, field.total)
end
local function percentOf(kind, param)
	if kind == "region" then
		return Progression.percent(save.regionCollected[param] or 0, field.regionTotals[param])
	end
	return planetPct()
end

local t = 0
-- Earliest open region under 60% clean; otherwise the open region with most rubbish left.
local function pickRegion()
	local best, bestLeft = nil, 0
	for _, region in EDEN.regions do
		if region.unlockRestoration <= planetPct() then
			local total = field.regionTotals[region.id]
			local left = total - (save.regionCollected[region.id] or 0)
			if left > 0 and Progression.percent(total - left, total) < 60 then
				return region
			end
			if left > bestLeft then
				best, bestLeft = region, left
			end
		end
	end
	return best
end
local milestones, logged = {}, {}
local function mark(name)
	if not logged[name] then
		logged[name] = true
		table.insert(milestones, string.format("%7.1f h  %s", t / 3600, name))
	end
end

local function tryBuy()
	local bought = true
	while bought do
		bought = false
		local options = {}
		for _, kind in { "Tool", "Storage" } do
			for _, item in (if kind == "Tool" then Equipment.Tools else Equipment.Storage) do
				if Progression.canBuy(p, kind, item.id) then
					table.insert(options, { kind = kind, item = item })
				end
			end
		end
		table.sort(options, function(a, b)
			return a.item.cost < b.item.cost
		end)
		if options[1] then
			Progression.buy(p, options[1].kind, options[1].item.id)
			MissionLogic.onEvent(p, { kind = "buy" .. options[1].kind, param = options[1].item.id }, percentOf)
			mark("bought " .. options[1].item.name .. string.format(" (%d)", options[1].item.cost))
			bought = true
		end
	end
end

local LIMIT = 60 * 3600
while t < LIMIT and planetPct() < 100 do
	local region = pickRegion()
	if not region then
		break
	end
	local tool = Equipment.ToolById[p.equippedTool]
	local remaining = field.regionTotals[region.id] - (save.regionCollected[region.id] or 0)
	-- heavy items the tool cannot lift stay behind; model them as unreachable until upgrade
	local reachable = math.floor(remaining * liftable(region, tool))
	if reachable <= 0 then
		save.regionCollected[region.id] = field.regionTotals[region.id] -- stop the model stalling
		continue
	end
	local density = (itemsPerChunk(region) / CHUNK_AREA) * (remaining / field.regionTotals[region.id]) * liftable(region, tool)
	local sweep = WALK * 2 * tool.radius * density * 0.5 -- half efficiency: turning, overlap
	local rate = math.max(0.05, math.min(tool.rate, sweep))
	local cap = Progression.capacity(p)
	local n = math.min(cap, reachable)
	t += n / rate
	if t > 0 then
		mark("first collection")
	end
	save.regionCollected[region.id] = (save.regionCollected[region.id] or 0) + n
	save.cleaned += n
	for _, g in MilestoneLogic.claim(p, save) do
		mark(string.format("MILESTONE %s (+%d)%s", g.milestone.title, g.credits, if g.tool then " +" .. g.tool elseif g.storage then " +" .. g.storage else ""))
	end
	local typeIdx = Rubbish.IndexById.Bottle
	for _ = 1, n do
		Progression.addToInventory(p, typeIdx)
	end
	MissionLogic.onEvent(p, { kind = "collect", amount = n }, percentOf)
	-- walk back: grows with the collected footprint, capped (recyclers in several regions)
	t += math.min(25, math.sqrt(n / density) * 0.5 + 3) / WALK * 2 + 2
	p.inventory = { Bottle = 0 }
	local value = math.floor(n * avgValue(region))
	p.inventoryCount = 0
	p.credits += value
	p.lifetimeCredits += value
	p.stats.recycleTrips += 1
	MissionLogic.onEvent(p, { kind = "recycle", amount = 1 }, percentOf)
	mark("first recycle")
	local reward, stage = Progression.claimStageRewards(save, region.id, field.regionTotals[region.id])
	p.credits += reward
	if stage >= 5 then
		mark(region.name .. " fully restored")
	end
	tryBuy()

end

print("Simulated pacing (focused player, no breaks):\n")
for _, line in milestones do
	print(line)
end
print(string.format("\nEnd: %.1f h, planet %.1f%%, credits %d, lifetime %d, tool %s, storage %s, mission %d",
	t / 3600, planetPct(), p.credits, p.lifetimeCredits, p.equippedTool, p.equippedStorage, p.missions.index))
