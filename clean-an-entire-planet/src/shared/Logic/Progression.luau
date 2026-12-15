--!strict
-- Pure gameplay rules: storage, recycling, shop purchases, restoration percentages and stage rewards.
-- Every function takes a Profile and returns results; the server is the only caller that mutates saves.

local Equipment = require(script.Parent.Parent.Config.Equipment)
local Rubbish = require(script.Parent.Parent.Config.Rubbish)
local Economy = require(script.Parent.Parent.Config.Economy)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.Profile

local Progression = {}

-- Storage ------------------------------------------------------------------

function Progression.capacity(p: Profile): number
	local s = Equipment.StorageById[p.equippedStorage] or Equipment.StorageById[Equipment.DefaultStorage]
	return s.capacity
end

function Progression.freeSpace(p: Profile): number
	return math.max(0, Progression.capacity(p) - p.inventoryCount)
end

function Progression.addToInventory(p: Profile, typeIndex: number)
	local t = Rubbish.get(typeIndex)
	p.inventory[t.id] = (p.inventory[t.id] or 0) + 1
	p.inventoryCount += 1
	p.stats.collected += 1
end

function Progression.inventoryValue(p: Profile): number
	local total = 0
	for typeId, count in p.inventory do
		local idx = Rubbish.IndexById[typeId]
		if idx then
			total += Rubbish.get(idx).value * count
		end
	end
	return math.floor(total * Economy.RecycleMultiplier)
end

-- Empties storage, pays out. Returns credits earned and items recycled.
function Progression.recycle(p: Profile): (number, number)
	local value = Progression.inventoryValue(p)
	local items = p.inventoryCount
	if items == 0 then
		return 0, 0
	end
	p.credits += value
	p.lifetimeCredits += value
	p.stats.recycled += items
	p.stats.recycleTrips += 1
	p.inventory = {}
	p.inventoryCount = 0
	return value, items
end

-- Shop ---------------------------------------------------------------------

local function highestOwnedTier(owned: { [string]: boolean }, byId: { [string]: any }): number
	local best = 0
	for id in owned do
		local item = byId[id]
		if item and item.tier > best then
			best = item.tier
		end
	end
	return best
end

-- kind: "Tool" | "Storage". Returns ok, reason.
function Progression.canBuy(p: Profile, kind: string, id: string): (boolean, string)
	local byId = if kind == "Tool" then Equipment.ToolById elseif kind == "Storage" then Equipment.StorageById else nil
	if not byId then
		return false, "BadKind"
	end
	local item = byId[id]
	if not item then
		return false, "Unknown"
	end
	if not item.released then
		return false, "NotReleased"
	end
	local owned = if kind == "Tool" then p.tools else p.storage
	if owned[id] then
		return false, "Owned"
	end
	if item.tier > highestOwnedTier(owned, byId) + 1 then
		return false, "Locked"
	end
	if p.credits < item.cost then
		return false, "NotEnough"
	end
	return true, "OK"
end

function Progression.buy(p: Profile, kind: string, id: string): (boolean, string)
	local ok, reason = Progression.canBuy(p, kind, id)
	if not ok then
		return false, reason
	end
	if kind == "Tool" then
		local item = Equipment.ToolById[id]
		p.credits -= item.cost
		p.tools[id] = true
		p.equippedTool = id
	else
		local item = Equipment.StorageById[id]
		p.credits -= item.cost
		p.storage[id] = true
		p.equippedStorage = id
	end
	return true, "OK"
end

function Progression.equip(p: Profile, kind: string, id: string): boolean
	if kind == "Tool" and p.tools[id] then
		p.equippedTool = id
		return true
	elseif kind == "Storage" and p.storage[id] then
		p.equippedStorage = id
		return true
	end
	return false
end

-- Restoration --------------------------------------------------------------

function Progression.percent(collected: number, total: number): number
	if total <= 0 then
		return 100
	end
	return math.clamp(collected / total * 100, 0, 100)
end

-- 0-based stage index into Economy.RestorationStages (0 = Heavily Polluted ... 5 = Fully Restored)
function Progression.stageOf(pct: number): number
	local stage = 0
	for i, s in Economy.RestorationStages do
		if pct >= s.min then
			stage = i - 1
		end
	end
	return stage
end

-- Returns credits owed for newly reached stages in one region and marks them paid.
function Progression.claimStageRewards(save: ProfileSchema.PlanetSave, regionId: string, regionTotal: number): (number, number)
	local collected = save.regionCollected[regionId] or 0
	local stage = Progression.stageOf(Progression.percent(collected, regionTotal))
	local paid = save.stagesPaid[regionId] or 0
	local credits = 0
	for s = paid + 1, stage do
		credits += math.floor(regionTotal * (Economy.StageRewardPerItem[s] or 0))
	end
	if stage > paid then
		save.stagesPaid[regionId] = stage
	end
	return credits, stage
end

function Progression.planetPercent(save: ProfileSchema.PlanetSave, total: number): number
	local sum = 0
	for _, n in save.regionCollected do
		sum += n
	end
	return Progression.percent(sum, total)
end

return Progression
