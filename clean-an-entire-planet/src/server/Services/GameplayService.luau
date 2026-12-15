--!strict
-- Core loop on the server: collect -> store -> recycle -> earn -> upgrade -> restore, plus missions.
-- All rules come from shared pure modules (tested in tests/run.luau); this file only wires Roblox to them.
-- Planet progression is PERSONAL: each player's rubbish field state is their own. Players share a server
-- and can clean side by side; nobody can affect another player's planet (no griefing by design).

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Planets = require(Shared.Config.Planets)
local Equipment = require(Shared.Config.Equipment)
local Economy = require(Shared.Config.Economy)
local Monetization = require(Shared.Config.Monetization)
local RubbishField = require(Shared.Logic.RubbishField)
local Bitset = require(Shared.Logic.Bitset)
local Progression = require(Shared.Logic.Progression)
local ProfileSchema = require(Shared.Logic.ProfileSchema)
local CollectValidator = require(Shared.Logic.CollectValidator)
local MissionLogic = require(Shared.Logic.MissionLogic)
local MilestoneLogic = require(Shared.Logic.MilestoneLogic)
local Remotes = require(Shared.Net.Remotes)

local Services = script.Parent
local Data = require(Services.PlayerDataService)
local World = require(Services.WorldService)
local Analytics = require(Services.AnalyticsService)
local Community = require(Services.CommunityService)

local PLANET_BITS_PART = 60000 -- characters per PlanetBits message (large saves are sent in parts)

local GameplayService = {}

local fields: { [string]: any } = {}
local dirty: { [Player]: boolean } = {}

local function fieldFor(planetId: string)
	local f = fields[planetId]
	if not f then
		f = RubbishField.new(Planets.ById[planetId])
		fields[planetId] = f
	end
	return f
end

local function planetSave(session: Data.Session, planetId: string): ProfileSchema.PlanetSave
	local p = session.profile
	local planet = Planets.ById[planetId]
	local save = p.planets[planetId]
	if not save or save.layoutVersion ~= planet.layoutVersion then
		-- New planet, or the layout was re-rolled: old bits are meaningless. (Never re-roll a released planet.)
		save = ProfileSchema.newPlanetSave(planet.layoutVersion)
		p.planets[planetId] = save
	end
	return save :: ProfileSchema.PlanetSave
end

local function bitsFor(session: Data.Session, planetId: string): Bitset.Bitset
	local bits = session.bits[planetId]
	if not bits then
		local f = fieldFor(planetId)
		local save = planetSave(session, planetId)
		bits = Bitset.decode(save.bits, RubbishField.bitCount(f))
		-- Rebuild counters from the bitset: the bitset is the source of truth for every number shown.
		local counts: { [string]: number } = {}
		for _, rid in f.regionIds do
			counts[rid] = 0
		end
		local cleaned = 0
		for chunk = 0, f.chunkTotal - 1 do
			local n = Bitset.countRange(bits, f.chunkStart[chunk + 1], f.chunkStart[chunk + 2])
			if n > 0 then
				local rid = RubbishField.regionIdOfChunk(f, chunk)
				counts[rid] += n
				cleaned += n
			end
		end
		save.regionCollected = counts
		save.cleaned = cleaned
		session.bits[planetId] = bits
	end
	return bits
end

local function percentFn(session: Data.Session)
	return function(kind: string, param: string?): number
		local planetId = session.profile.currentPlanet
		local f = fieldFor(planetId)
		local save = planetSave(session, planetId)
		if kind == "region" and param then
			return Progression.percent(save.regionCollected[param] or 0, f.regionTotals[param] or 0)
		end
		return Progression.planetPercent(save, f.total)
	end
end

-- The client-facing snapshot. Small; sent whenever something changes (coalesced).
function GameplayService.view(session: Data.Session)
	local p = session.profile
	local planetId = p.currentPlanet
	local f = fieldFor(planetId)
	local save = planetSave(session, planetId)
	local regions = {}
	for _, region in Planets.ById[planetId].regions do
		local total = f.regionTotals[region.id]
		local pct = Progression.percent(save.regionCollected[region.id] or 0, total)
		regions[region.id] = { pct = pct, stage = Progression.stageOf(pct) }
	end
	return {
		credits = p.credits,
		inventoryCount = p.inventoryCount,
		inventory = p.inventory,
		capacity = Progression.capacity(p),
		equippedTool = p.equippedTool,
		equippedStorage = p.equippedStorage,
		tools = p.tools,
		storage = p.storage,
		planet = planetId,
		planetPct = Progression.planetPercent(save, f.total),
		regions = regions,
		mission = p.missions,
		tutorialDone = p.tutorialDone,
		settings = p.settings,
		cosmetics = p.cosmetics,
		stats = p.stats,
		-- THE COUNTER (all from validated collections)
		cleaned = save.cleaned,
		total = f.total,
		remaining = f.total - save.cleaned,
		rate = session.state.rate or 0,
		bestRate = p.stats.bestRate,
		lifetime = p.stats.collected,
		together = Community.together(),
		community = Community.community(),
		milestoneLast = (MilestoneLogic.bracket(save.cleaned) or {}).at or 0,
		milestoneNext = (select(2, MilestoneLogic.bracket(save.cleaned)) or {}).at,
		envLevel = MilestoneLogic.envLevel(save.cleaned),
		completed = save.completed,
		unlockedPlanets = p.unlockedPlanets,
		shopUnlocked = p.missions.index > 4 or p.tutorialDone, -- no paid prompts during onboarding
		ephemeral = session.ephemeral,
	}
end

local function markDirty(player: Player)
	dirty[player] = true
end

local function notify(player: Player, kind: string, data: { [string]: any })
	Remotes.get("Notify"):FireClient(player, kind, data)
end

local function grantEarnedCosmetics(session: Data.Session, unlockId: string)
	for _, c in Monetization.Cosmetics do
		if c.source == "Earned" and c.unlock == unlockId and not session.profile.cosmetics.owned[c.id] then
			session.profile.cosmetics.owned[c.id] = true
			notify(session.player, "Cosmetic", { id = c.id, name = c.name })
		end
	end
end

-- Runs the mission chain until no further mission completes.
local function missionEvent(session: Data.Session, event: { [string]: any })
	local pf = percentFn(session)
	local m = MissionLogic.onEvent(session.profile, event, pf)
	local guard = 0
	while m and guard < 10 do
		guard += 1
		notify(session.player, "MissionComplete", { id = m.id, title = m.title, reward = m.reward })
		Analytics.economy(session.player, "Source", m.reward, session.profile.credits, "Gameplay", "Mission_" .. m.id)
		Analytics.event(session.player, "MissionComplete_" .. m.id)
		grantEarnedCosmetics(session, m.id)
		if session.profile.tutorialDone then
			Analytics.funnel(session.player, "TutorialDone")
		end
		m = MissionLogic.onEvent(session.profile, { kind = "tick" }, pf)
	end
end

local function regionOpen(session: Data.Session, planetId: string)
	local planet = Planets.ById[planetId]
	local byId = {}
	for _, r in planet.regions do
		byId[r.id] = r
	end
	return function(regionId: string): boolean
		local r = byId[regionId]
		if not r then
			return false
		end
		if r.unlockRestoration <= 0 then
			return true
		end
		return Progression.planetPercent(planetSave(session, planetId), fieldFor(planetId).total) >= r.unlockRestoration
	end
end

-- Planet completion: every one of the planet's items validated as cleaned.
function GameplayService.completePlanet(session: Data.Session, planetId: string)
	local save = planetSave(session, planetId)
	if save.completed then
		return
	end
	save.completed = true
	save.completedAt = os.time()
	local nextPlanet = nil
	local idx = table.find(Planets.Order, planetId)
	if idx and Planets.Order[idx + 1] then
		nextPlanet = Planets.Order[idx + 1]
		session.profile.unlockedPlanets[nextPlanet] = true
	end
	notify(session.player, "PlanetComplete", {
		planet = planetId,
		cleaned = save.cleaned,
		lifetime = session.profile.stats.collected,
		bestRate = session.profile.stats.bestRate,
		playSeconds = session.profile.stats.playSeconds,
		regions = #Planets.ById[planetId].regions,
		nextPlanet = nextPlanet,
		nextReleased = nextPlanet ~= nil and Planets.ById[nextPlanet].released,
		together = Community.together(),
	})
	Analytics.event(session.player, "PlanetComplete_" .. planetId)
	task.spawn(Data.saveNow, session.player)
end

-- Collect -------------------------------------------------------------------

local function onCollect(player: Player, planetId: any, ids: any)
	local session = Data.get(player)
	if not session or type(planetId) ~= "string" or planetId ~= session.profile.currentPlanet then
		return
	end
	-- request-rate guard (independent of the per-item token bucket)
	local st = session.state
	local t = os.clock()
	if (st.reqWindow or 0) < t - 1 then
		st.reqWindow, st.reqCount = t, 0
	end
	st.reqCount += 1
	if st.reqCount > Economy.Validation.MaxRequestsPerSecond then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local tool = Equipment.ToolById[session.profile.equippedTool] or Equipment.ToolById[Equipment.DefaultTool]
	if not st.bucket then
		st.bucket = CollectValidator.newBucket(tool.rate, t)
	end
	CollectValidator.setRate(st.bucket, tool.rate)
	local field = fieldFor(planetId)
	local bits = bitsFor(session, planetId)
	local rp = root.Position
	local result = CollectValidator.validate(ids, {
		field = field,
		bits = bits,
		rootPos = { x = rp.X, y = rp.Y, z = rp.Z },
		tool = tool,
		freeSpace = Progression.freeSpace(session.profile),
		bucket = st.bucket,
		now = t,
		isRegionOpen = regionOpen(session, planetId),
	})
	local save = planetSave(session, planetId)
	local acceptedIds, touched = {}, {}
	for _, item in result.accepted do
		Bitset.set(bits, item.id)
		Progression.addToInventory(session.profile, item.typeIndex)
		local rid = RubbishField.regionIdOfChunk(field, item.chunk)
		save.regionCollected[rid] = (save.regionCollected[rid] or 0) + 1
		touched[rid] = true
		table.insert(acceptedIds, item.id)
	end
	-- tell the client which of its requested ids to put back (numbers only, bounded by validator)
	local rejectedIds = {}
	if type(ids) == "table" and #ids <= Economy.Validation.MaxIdsPerRequest then
		local ok = {}
		for _, id in acceptedIds do
			ok[id] = true
		end
		for _, id in ids do
			if type(id) == "number" and not ok[id] then
				table.insert(rejectedIds, id)
			end
		end
	end
	Remotes.get("CollectResult"):FireClient(player, acceptedIds, rejectedIds)
	if #acceptedIds == 0 then
		return
	end
	Analytics.funnel(player, "FirstCollect")
	for rid in touched do
		local reward, stage = Progression.claimStageRewards(save, rid, field.regionTotals[rid])
		if reward > 0 then
			session.profile.credits += reward
			session.profile.lifetimeCredits += reward
			Analytics.economy(player, "Source", reward, session.profile.credits, "Gameplay", "RegionStage")
			notify(player, "RegionStage", { region = rid, stage = stage, reward = reward })
			Analytics.funnel(player, "RegionStage1")
			if stage >= 5 then
				session.profile.stats.regionsRestored += 1
			end
		end
	end
	save.cleaned += #acceptedIds
	Community.add(#acceptedIds)
	-- rolling 5 s collection rate (validated items only)
	local window = st.rateWindow or {}
	st.rateWindow = window
	table.insert(window, { t = t, n = #acceptedIds })
	while #window > 0 and window[1].t < t - 5 do
		table.remove(window, 1)
	end
	local sum = 0
	for _, w in window do
		sum += w.n
	end
	st.rate = sum / 5
	if t - (st.sessionStart or t) >= 5 and st.rate > session.profile.stats.bestRate then
		session.profile.stats.bestRate = math.floor(st.rate * 10) / 10
	end
	for _, g in MilestoneLogic.claim(session.profile, save) do
		local m = g.milestone
		notify(player, "Milestone", {
			at = m.at, title = m.title, credits = g.credits, tool = g.tool, storage = g.storage,
			cosmetics = g.cosmetics, envText = m.envText, finale = m.finale,
		})
		Analytics.event(player, "Milestone_" .. m.at)
		Analytics.economy(player, "Source", g.credits, session.profile.credits, "Gameplay", "Milestone_" .. m.at)
		if m.finale then
			GameplayService.completePlanet(session, planetId)
		end
	end
	missionEvent(session, { kind = "collect", amount = #acceptedIds })
	markDirty(player)
end

-- Recycle (automatic when standing on a station pad: no remote, so nothing to spoof) ----------------

local function recycleLoop()
	while true do
		task.wait(0.4)
		for _, player in Players:GetPlayers() do
			local session = Data.get(player)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if session and root and session.profile.inventoryCount > 0 then
				local station, dist = World.nearestStation(root.Position)
				if station and dist <= Economy.Validation.RecycleDistance then
					local inventory = table.clone(session.profile.inventory)
					local earned, items = Progression.recycle(session.profile)
					if items > 0 then
						notify(player, "Recycled", { credits = earned, items = items, station = station.id, inventory = inventory })
						Analytics.economy(player, "Source", earned, session.profile.credits, "Gameplay", "Recycle")
						Analytics.funnel(player, "FirstRecycle")
						missionEvent(session, { kind = "recycle", amount = 1 })
						missionEvent(session, { kind = "earn", amount = earned })
						local ls = player:FindFirstChild("leaderstats")
						local stat = ls and ls:FindFirstChild("Recycled") :: IntValue?
						if stat then
							stat.Value = session.profile.stats.recycled
						end
						markDirty(player)
					end
				end
			end
		end
	end
end

-- Shop ----------------------------------------------------------------------------------------

local function onBuy(player: Player, kind: any, id: any)
	local session = Data.get(player)
	if not session or type(kind) ~= "string" or type(id) ~= "string" or #id > 64 then
		return
	end
	local ok, reason = Progression.buy(session.profile, kind, id)
	if not ok then
		notify(player, "BuyFailed", { id = id, reason = reason })
		return
	end
	local item = if kind == "Tool" then Equipment.ToolById[id] else Equipment.StorageById[id]
	Analytics.economy(player, "Sink", item.cost, session.profile.credits, "Shop", id)
	Analytics.funnel(player, if kind == "Tool" then "FirstUpgrade" else "BiggerBag")
	notify(player, "Bought", { kind = kind, id = id, name = item.name })
	missionEvent(session, { kind = "buy" .. kind, param = id })
	markDirty(player)
end

local function onEquip(player: Player, kind: any, id: any)
	local session = Data.get(player)
	if session and type(kind) == "string" and type(id) == "string" and Progression.equip(session.profile, kind, id) then
		markDirty(player)
	end
end

local SETTINGS: { [string]: string } = {
	music = "number", sfx = "number", reducedMotion = "boolean", graphics = "string", autoCollect = "boolean",
}
local GRAPHICS = { Auto = true, Low = true, Medium = true, High = true }

local function onSetSetting(player: Player, key: any, value: any)
	local session = Data.get(player)
	if not session or type(key) ~= "string" or SETTINGS[key] ~= type(value) then
		return
	end
	if type(value) == "number" then
		if value ~= value then
			return
		end
		value = math.clamp(value, 0, 1)
	elseif key == "graphics" and not GRAPHICS[value] then
		return
	end
	(session.profile.settings :: any)[key] = value
	markDirty(player)
end

local function onSkipTutorial(player: Player)
	local session = Data.get(player)
	if session then
		session.profile.tutorialDone = true
		Analytics.event(player, "TutorialSkipped")
		markDirty(player)
	end
end

-- Session start ------------------------------------------------------------------------------------

local function onLoaded(session: Data.Session)
	local player = session.player
	local planetId = session.profile.currentPlanet
	if not Planets.ById[planetId] or not Planets.ById[planetId].released then
		planetId = Planets.Default
		session.profile.currentPlanet = planetId
	end
	local bits = bitsFor(session, planetId)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local recycled = Instance.new("IntValue")
	recycled.Name = "Recycled"
	recycled.Value = session.profile.stats.recycled
	recycled.Parent = ls
	ls.Parent = player
	local encoded = Bitset.encode(bits)
	local parts = math.max(1, math.ceil(#encoded / PLANET_BITS_PART))
	for i = 1, parts do
		local piece = string.sub(encoded, (i - 1) * PLANET_BITS_PART + 1, i * PLANET_BITS_PART)
		Remotes.get("PlanetBits"):FireClient(player, planetId, i, parts, piece)
	end
	session.state.sessionStart = os.clock()
	Remotes.get("Sync"):FireClient(player, GameplayService.view(session))
	Analytics.funnel(player, "Joined")
	if session.profile.sessions > 1 then
		Analytics.event(player, "ReturningSession", session.profile.sessions)
	end
	missionEvent(session, { kind = "tick" })
end

function GameplayService.start()
	fieldFor(Planets.Default) -- build once at boot (~25 ms)
	Remotes.get("Collect").OnServerEvent:Connect(onCollect)
	Remotes.get("Buy").OnServerEvent:Connect(onBuy)
	Remotes.get("Equip").OnServerEvent:Connect(onEquip)
	Remotes.get("SetSetting").OnServerEvent:Connect(onSetSetting)
	Remotes.get("SkipTutorial").OnServerEvent:Connect(onSkipTutorial)
	Data.onLoaded(onLoaded)
	Players.PlayerRemoving:Connect(function(player)
		dirty[player] = nil
		Analytics.forget(player)
	end)
	task.spawn(recycleLoop)
	task.spawn(function()
		while true do
			task.wait(10)
			for _, player in Players:GetPlayers() do
				local session = Data.get(player)
				if session then
					session.profile.stats.playSeconds += 10
					local st = session.state
					if st.rateWindow and #st.rateWindow > 0 and st.rateWindow[#st.rateWindow].t < os.clock() - 5 then
						st.rateWindow = {}
						st.rate = 0
					end
					markDirty(player) -- refresh together/community counters
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			for player in dirty do
				dirty[player] = nil
				local session = Data.get(player)
				if session then
					Remotes.get("Sync"):FireClient(player, GameplayService.view(session))
				end
			end
		end
	end)
end

GameplayService.markDirty = markDirty
GameplayService.notify = notify

return GameplayService
