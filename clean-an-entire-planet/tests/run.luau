-- Unit tests for the pure shared logic. Run from the project root:  lune run tests/run.luau
local Loader = require("./loader")
local R = function(p)
	return Loader.require("src/shared/" .. p)
end

local Hash = R("Logic/Hash")
local SphereGrid = R("Logic/SphereGrid")
local RubbishField = R("Logic/RubbishField")
local Bitset = R("Logic/Bitset")
local ProfileSchema = R("Logic/ProfileSchema")
local Progression = R("Logic/Progression")
local CollectValidator = R("Logic/CollectValidator")
local MissionLogic = R("Logic/MissionLogic")
local Planets = R("Config/Planets")
local Equipment = R("Config/Equipment")
local Rubbish = R("Config/Rubbish")
local Monetization = R("Config/Monetization")
local Missions = R("Config/Missions")
local Milestones = R("Config/Milestones")
local MilestoneLogic = R("Logic/MilestoneLogic")

local passed, failed = 0, 0
local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL  " .. name .. "\n      " .. tostring(err))
	end
end
local function eq(a, b, msg)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", msg or "eq", tostring(b), tostring(a)), 2)
	end
end
local function ok(c, msg)
	if not c then
		error(msg or "assertion failed", 2)
	end
end

local EDEN = Planets.ById.EDEN
local t0 = os.clock()
local field = RubbishField.new(EDEN)
local buildMs = (os.clock() - t0) * 1000

-- Hash -----------------------------------------------------------------------
test("hash is deterministic and spreads", function()
	eq(Hash.mix(1, 2, 3), Hash.mix(1, 2, 3))
	ok(Hash.mix(1, 2, 3) ~= Hash.mix(1, 2, 4), "different inputs collide")
	local r = Hash.rng(42)
	local sum, n = 0, 20000
	for _ = 1, n do
		local v = Hash.next(r)
		ok(v >= 0 and v < 1, "rng out of range")
		sum += v
	end
	ok(math.abs(sum / n - 0.5) < 0.02, "rng mean off: " .. sum / n)
end)

test("mul32 matches exact arithmetic on small values", function()
	eq(Hash.mul32(65535, 65537), (65535 * 65537) % 4294967296)
	eq(Hash.mul32(0xFFFFFFFF, 0xFFFFFFFF), 1)
end)

-- Sphere grid -------------------------------------------------------------------
test("every chunk center maps back to its own chunk", function()
	for c = 0, SphereGrid.chunkCount(EDEN.gridSize) - 1 do
		eq(SphereGrid.dirToChunk(EDEN.gridSize, SphereGrid.chunkCenterDir(EDEN.gridSize, c)), c, "chunk " .. c)
	end
end)

-- Field ----------------------------------------------------------------------------
test("field totals are consistent and in the planned range", function()
	local sum = 0
	for _, n in field.regionTotals do
		sum += n
	end
	eq(sum, field.total, "region totals")
	eq(field.total, 1000000, "EDEN must hold exactly one million items")
	eq(field.chunkStart[field.chunkTotal + 1], 1000000, "id space")
	local maxc = 0
	for c = 1, field.chunkTotal do
		maxc = math.max(maxc, field.countOfChunk[c])
		eq(field.chunkStart[c + 1] - field.chunkStart[c], field.countOfChunk[c], "chunkStart " .. c)
	end
	ok(maxc <= EDEN.maxPerChunk, "chunk cap exceeded: " .. maxc)
	for _, region in EDEN.regions do
		ok(field.regionTotals[region.id] > 1000, "region too small: " .. region.id .. " " .. field.regionTotals[region.id])
	end
end)

test("field is deterministic across builds", function()
	local f2 = RubbishField.new(EDEN)
	eq(f2.total, field.total)
	for _, c in { 0, 17, 999, 13823 } do
		local a, b = RubbishField.chunkItems(field, c), RubbishField.chunkItems(f2, c)
		eq(#a, #b)
		for k = 1, #a do
			eq(a[k].typeIndex, b[k].typeIndex)
			eq(a[k].pos.x, b[k].pos.x)
		end
	end
end)

test("items lie on the sphere, inside their chunk, with valid types", function()
	for _, c in { 0, 100, 1500, 3000 } do
		for _, it in RubbishField.chunkItems(field, c) do
			local dx, dy, dz = it.pos.x - EDEN.center.x, it.pos.y - EDEN.center.y, it.pos.z - EDEN.center.z
			ok(math.abs(math.sqrt(dx * dx + dy * dy + dz * dz) - EDEN.radius) < 1e-6, "not on surface")
			eq(SphereGrid.dirToChunk(EDEN.gridSize, it.dir), c, "item outside chunk")
			ok(Rubbish.get(it.typeIndex) ~= nil, "bad type")
			eq(RubbishField.item(field, it.id), it, "item lookup")
		end
	end
end)

test("item lookup rejects malformed ids", function()
	for _, bad in { -1, 0.5, 0 / 0, math.huge, 1e12, 1000000, "5", {} } do
		eq(RubbishField.item(field, bad), nil, "id " .. tostring(bad))
	end
	-- dense ids: first and last of chunks map back to their chunk
	for _, c in { 0, 1, 5000, 13823 } do
		local first = field.chunkStart[c + 1]
		local last = field.chunkStart[c + 2] - 1
		eq(RubbishField.chunkOf(field, first), c, "first id chunk")
		eq(RubbishField.chunkOf(field, last), c, "last id chunk")
		eq(RubbishField.item(field, last).id, last)
	end
	eq(RubbishField.item(field, 0).id, 0)
	eq(RubbishField.item(field, 999999).id, 999999)
end)

test("landing zone spawns only light starter rubbish", function()
	local north = SphereGrid.dirToChunk(EDEN.gridSize, { x = 0, y = 1, z = 0 })
	eq(RubbishField.regionIdOfChunk(field, north), "Landing")
	for _, it in RubbishField.chunkItems(field, north) do
		ok(Rubbish.get(it.typeIndex).weightClass <= 2, "heavy item at spawn")
	end
end)

test("chunksNear returns a local neighbourhood", function()
	local near = RubbishField.chunksNear(field, { x = 0, y = 1, z = 0 }, 60 / EDEN.radius)
	ok(#near >= 4 and #near < 200, "neighbourhood size " .. #near)
end)

-- Bitset --------------------------------------------------------------------------
test("bitset set/get/count/countRange and compressed round trip", function()
	local bits = RubbishField.bitCount(field)
	local s = Bitset.new(bits)
	for _, i in { 0, 1, 7, 8, 9, 1000, bits - 1 } do
		Bitset.set(s, i)
	end
	Bitset.set(s, bits) -- out of range ignored
	eq(Bitset.count(s), 7)
	eq(Bitset.countRange(s, 1, 10), 4)
	eq(Bitset.countRange(s, 2, 8), 1)
	local s2 = Bitset.decode(Bitset.encode(s), bits)
	eq(Bitset.count(s2), 7)
	ok(Bitset.get(s2, bits - 1) and Bitset.get(s2, 9) and not Bitset.get(s2, 10), "bits differ")
	-- legacy plain base64 still loads
	eq(Bitset.count(Bitset.decode(Bitset.toBase64(s), bits)), 7)
end)

test("save size: fresh, finished, area-by-area and worst case", function()
	local bits = RubbishField.bitCount(field)
	local empty = Bitset.new(bits)
	ok(#Bitset.encode(empty) < 40, "fresh save " .. #Bitset.encode(empty))
	local full = Bitset.new(bits)
	for i = 0, bits - 1 do
		Bitset.set(full, i)
	end
	ok(#Bitset.encode(full) < 40, "finished save")
	eq(Bitset.count(Bitset.decode(Bitset.encode(full), bits)), bits)
	-- realistic: 300k cleaned as whole chunks with a few stragglers left in each
	local area = Bitset.new(bits)
	local r = Hash.rng(9)
	for c = 0, 4000 do
		for id = field.chunkStart[c + 1], field.chunkStart[c + 2] - 1 do
			if Hash.next(r) < 0.97 then
				Bitset.set(area, id)
			end
		end
	end
	local enc = Bitset.encode(area)
	eq(Bitset.count(Bitset.decode(enc, bits)), Bitset.count(area))
	ok(#enc < 120000, "area save " .. #enc)
	-- worst case: random half
	local rnd = Bitset.new(bits)
	for i = 0, bits - 1 do
		if Hash.next(r) < 0.5 then
			Bitset.set(rnd, i)
		end
	end
	local renc = Bitset.encode(rnd)
	eq(Bitset.count(Bitset.decode(renc, bits)), Bitset.count(rnd))
	ok(#renc < 200000, "worst save " .. #renc)
	print(string.format("  save sizes: fresh %d B, finished %d B, area-by-area(%d cleaned) %d B, random half %d B",
		#Bitset.encode(empty), #Bitset.encode(full), Bitset.count(area), #enc, #renc))
end)

test("bitset tolerates corrupt save strings", function()
	eq(Bitset.count(Bitset.decode("!!!!", 64)), 0)
	eq(Bitset.count(Bitset.decode("abc", 64)), 0)
	eq(Bitset.count(Bitset.decode(nil, 64)), 0)
	eq(Bitset.count(Bitset.decode("R1:////", 64)), 0)
	eq(Bitset.count(Bitset.decode("R1:", 64)), 0)
end)

-- Profile -------------------------------------------------------------------------------
test("migrate handles nil, partial and corrupt data", function()
	local p = ProfileSchema.migrate(nil, 100)
	eq(p.equippedTool, "BasicPicker")
	local partial = ProfileSchema.migrate({ credits = 55, tools = { BasicPicker = true, HandVacuum = true } }, 100)
	eq(partial.credits, 55)
	ok(partial.tools.HandVacuum, "lost owned tool")
	eq(partial.settings.sfx, 0.8)
	eq(ProfileSchema.migrate({ credits = -5 }, 1).credits, 0)
	eq(ProfileSchema.migrate({ credits = 0 / 0 }, 1).credits, 0)
	eq(ProfileSchema.migrate("garbage", 1).version, ProfileSchema.Version)
end)

test("receipts are idempotent and capped", function()
	local p = ProfileSchema.default(0)
	ProfileSchema.addReceipt(p, "A")
	ok(ProfileSchema.hasReceipt(p, "A") and not ProfileSchema.hasReceipt(p, "B"), "receipt lookup")
	for i = 1, 500 do
		ProfileSchema.addReceipt(p, tostring(i))
	end
	eq(#p.receipts, ProfileSchema.ReceiptCap)
	ok(ProfileSchema.hasReceipt(p, "500"), "newest kept")
end)

-- Progression --------------------------------------------------------------------------------
test("inventory, recycling and shop rules", function()
	local p = ProfileSchema.default(0)
	eq(Progression.capacity(p), 25)
	for _ = 1, 10 do
		Progression.addToInventory(p, Rubbish.IndexById.Can)
	end
	eq(Progression.freeSpace(p), 15)
	local credits, items = Progression.recycle(p)
	eq(credits, 20)
	eq(items, 10)
	eq(p.inventoryCount, 0)
	eq(select(2, Progression.canBuy(p, "Tool", "HandVacuum")), "Locked")
	eq(select(2, Progression.canBuy(p, "Tool", "ImprovedPicker")), "NotEnough")
	eq(select(2, Progression.canBuy(p, "Tool", "BasicPicker")), "Owned")
	eq(select(2, Progression.canBuy(p, "Tool", "HeavyDebris")), "NotReleased")
	eq(select(2, Progression.canBuy(p, "Tool", "Nope")), "Unknown")
	eq(select(2, Progression.canBuy(p, "Robux", "X")), "BadKind")
	p.credits = 1000
	ok(Progression.buy(p, "Tool", "ImprovedPicker"), "buy picker")
	eq(p.credits, 1000 - Equipment.ToolById.ImprovedPicker.cost)
	eq(p.equippedTool, "ImprovedPicker")
	ok(Progression.buy(p, "Storage", "ReinforcedBackpack"), "buy bag")
	eq(Progression.capacity(p), 70)
	ok(not Progression.equip(p, "Tool", "HandVacuum"), "equipped unowned tool")
end)

test("restoration stages pay out once each", function()
	local save = ProfileSchema.newPlanetSave(1)
	save.regionCollected.Landing = 450
	local credits, stage = Progression.claimStageRewards(save, "Landing", 1000)
	eq(stage, 2)
	eq(credits, math.floor(1000 * 0.05) + math.floor(1000 * 0.08))
	eq((Progression.claimStageRewards(save, "Landing", 1000)), 0, "double pay")
	save.regionCollected.Landing = 1000
	local c2, s2 = Progression.claimStageRewards(save, "Landing", 1000)
	eq(s2, 5)
	ok(c2 > 0, "final stage reward")
	eq(Progression.stageOf(0), 0)
	eq(Progression.stageOf(100), 5)
end)

-- Collection validation (anti-exploit) -----------------------------------------------------------
local function ctxFor(item, overrides)
	local bits = Bitset.new(RubbishField.bitCount(field))
	local ctx = {
		field = field,
		bits = bits,
		rootPos = { x = item.pos.x, y = item.pos.y + 3, z = item.pos.z },
		tool = Equipment.ToolById.BasicPicker,
		freeSpace = 25,
		bucket = CollectValidator.newBucket(Equipment.ToolById.BasicPicker.rate, 0),
		now = 0,
		isRegionOpen = function()
			return true
		end,
	}
	for k, v in overrides or {} do
		ctx[k] = v
	end
	return ctx
end

local north = SphereGrid.dirToChunk(EDEN.gridSize, { x = 0, y = 1, z = 0 })
local light
for _, it in RubbishField.chunkItems(field, north) do
	if Rubbish.get(it.typeIndex).weightClass == 1 then
		light = it
		break
	end
end

test("valid nearby item is accepted once", function()
	local ctx = ctxFor(light)
	local r = CollectValidator.validate({ light.id, light.id }, ctx)
	eq(#r.accepted, 1)
	eq(r.rejected.Duplicate, 1)
	Bitset.set(ctx.bits, light.id)
	eq(CollectValidator.validate({ light.id }, ctx).rejected.AlreadyCollected, 1)
end)

test("far, heavy, locked, full and malformed requests are rejected", function()
	local far = ctxFor(light, { rootPos = { x = light.pos.x + 200, y = light.pos.y, z = light.pos.z } })
	eq(CollectValidator.validate({ light.id }, far).rejected.TooFar, 1)
	eq(CollectValidator.validate({ light.id }, ctxFor(light, { freeSpace = 0 })).rejected.StorageFull, 1)
	local locked = ctxFor(light, { isRegionOpen = function()
		return false
	end })
	eq(CollectValidator.validate({ light.id }, locked).rejected.RegionLocked, 1)
	eq(CollectValidator.validate("x", ctxFor(light)).rejected.BadPayload, 1)
	local many = table.create(100, light.id)
	eq(CollectValidator.validate(many, ctxFor(light)).rejected.TooMany, 1)
	eq(CollectValidator.validate({ "1", -4, 0.5 }, ctxFor(light)).rejected.Invalid, 3)
	-- heavy item: find a weightClass 3 item anywhere
	local heavy
	for c = 0, field.chunkTotal - 1 do
		for _, it in RubbishField.chunkItems(field, c) do
			if Rubbish.get(it.typeIndex).weightClass >= 3 then
				heavy = it
				break
			end
		end
		if heavy then
			break
		end
	end
	ok(heavy ~= nil, "no heavy item on planet")
	eq(CollectValidator.validate({ heavy.id }, ctxFor(heavy)).rejected.TooHeavy, 1)
end)

test("rate limit caps collection speed", function()
	local items = {}
	for _, it in RubbishField.chunkItems(field, north) do
		if #items < 30 then
			table.insert(items, it.id)
		end
	end
	local ctx = ctxFor(light, { rootPos = light.pos, tool = { radius = 1000, maxWeightClass = 4, rate = 2.5 }, freeSpace = 999 })
	local r = CollectValidator.validate(items, ctx)
	ok(#r.accepted <= math.max(2, 2.5 * 1.5), "burst too large: " .. #r.accepted)
	ok((r.rejected.RateLimited or 0) > 0, "no rate limiting")
end)

-- Missions -------------------------------------------------------------------------------------
test("tutorial missions chain and pay rewards", function()
	local p = ProfileSchema.default(0)
	local pct = function()
		return 0
	end
	for _ = 1, 9 do
		eq(MissionLogic.onEvent(p, { kind = "collect", amount = 1 }, pct), nil)
	end
	eq(MissionLogic.onEvent(p, { kind = "collect", amount = 1 }, pct).id, "M01")
	eq(p.credits, Missions.Story[1].reward)
	eq(MissionLogic.onEvent(p, { kind = "recycle", amount = 1 }, pct).id, "M02")
	p.tools.ImprovedPicker = true -- bought earlier: should still complete
	eq(MissionLogic.onEvent(p, { kind = "tick" }, pct).id, "M03")
	eq(MissionLogic.current(p).id, "M04")
end)

-- Milestones ----------------------------------------------------------------------------------------
test("milestones: the twelve required thresholds, granted once, gear fallback to credits", function()
	local want = { 100, 500, 1000, 5000, 10000, 25000, 50000, 100000, 250000, 500000, 750000, 1000000 }
	eq(#Milestones.List, #want)
	for i, m in Milestones.List do
		eq(m.at, want[i], "threshold")
		ok(m.credits > 0, "every milestone pays")
		ok(m.grantTool or m.grantStorage or m.cosmetics or m.env, "milestone " .. m.at .. " has no progression reward")
		if m.grantTool then
			ok(Equipment.ToolById[m.grantTool].released, m.grantTool)
		end
		if m.grantStorage then
			ok(Equipment.StorageById[m.grantStorage].released, m.grantStorage)
		end
		for _, c in m.cosmetics or {} do
			local cos = Monetization.CosmeticById[c]
			ok(cos and cos.source == "Earned" and cos.unlock == "MS_" .. m.at, "milestone cosmetic " .. c)
		end
	end
	ok(Milestones.List[#Milestones.List].finale, "1,000,000 is the finale")

	local p = ProfileSchema.default(0)
	local save = ProfileSchema.newPlanetSave(2)
	save.cleaned = 99
	eq(#MilestoneLogic.claim(p, save), 0)
	save.cleaned = 5200
	local grants = MilestoneLogic.claim(p, save)
	eq(#grants, 4) -- 100, 500, 1000, 5000
	ok(p.storage.ReinforcedBackpack and p.equippedStorage == "ReinforcedBackpack", "bag granted + equipped")
	ok(p.tools.HandVacuum and p.equippedTool == "HandVacuum", "vacuum granted + equipped")
	ok(p.cosmetics.owned.Title_Rookie and p.cosmetics.owned.Trail_Leaf, "cosmetics")
	local credits = p.credits
	eq(#MilestoneLogic.claim(p, save), 0, "no double grant")
	eq(p.credits, credits)
	-- already own the 50k tool -> half price in credits instead
	p.tools.IndustrialVacuum = true
	save.cleaned = 50000
	local g = MilestoneLogic.claim(p, save)
	local last = g[#g]
	eq(last.milestone.at, 50000)
	eq(last.credits, 20000 + Equipment.ToolById.IndustrialVacuum.cost // 2)
	eq(MilestoneLogic.envLevel(0), 0)
	eq(MilestoneLogic.envLevel(1000000), #Milestones.EnvOrder)
	local before, after = MilestoneLogic.bracket(1234)
	eq(before.at, 1000)
	eq(after.at, 5000)
end)

-- Monetization config safety ----------------------------------------------------------------------
test("monetization is cosmetic-only and inert until ids are set", function()
	eq(Monetization.grantsForProduct(0), nil)
	for _, c in Monetization.Cosmetics do
		eq(c.productId, 0, "real product id committed without approval: " .. c.id)
		ok(Equipment.ToolById[c.id] == nil and Equipment.StorageById[c.id] == nil, "paid item is gear: " .. c.id)
	end
	for _, b in Monetization.Bundles do
		for _, g in b.grants do
			ok(Monetization.CosmeticById[g] ~= nil, "bundle grants unknown cosmetic " .. g)
		end
	end
end)

test("config integrity: tiers ascend, costs grow, mission params exist", function()
	for i = 2, #Equipment.Tools do
		local a, b = Equipment.Tools[i - 1], Equipment.Tools[i]
		eq(b.tier, a.tier + 1)
		ok(b.cost > a.cost and b.rate > a.rate and b.radius >= a.radius, "tool curve " .. b.id)
	end
	for _, m in Missions.Story do
		if m.kind == "buyTool" then
			ok(Equipment.ToolById[m.param] and Equipment.ToolById[m.param].released, m.id)
		elseif m.kind == "buyStorage" then
			ok(Equipment.StorageById[m.param] and Equipment.StorageById[m.param].released, m.id)
		end
	end
	for _, region in EDEN.regions do
		for typeId in region.weights do
			ok(Rubbish.IndexById[typeId], "unknown rubbish " .. typeId)
		end
	end
end)

print(string.format("\nEDEN field: %d items in %d chunks, built in %.0f ms", field.total, field.chunkTotal, buildMs))
for _, region in EDEN.regions do
	print(string.format("  %-24s %6d items", region.name, field.regionTotals[region.id]))
end
print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
	local process = require("@lune/process")
	process.exit(1)
end
