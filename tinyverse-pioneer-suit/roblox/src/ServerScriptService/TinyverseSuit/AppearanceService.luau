--!strict
-- Server authority for the Explorer Suit: loads/saves appearance, validates every request,
-- dresses characters on spawn and handles helmet / visor / lamp state.
--
-- Other server systems may use:
--   AppearanceService.get(player)              -> Appearance (sanitized)
--   AppearanceService.setHelmet(player, on)     e.g. force the helmet on in vacuum
--   AppearanceService.isOnboarded(player)
--   AppearanceService.Changed                   (player, appearance) after any change

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("TinyverseSuit")
local Schema = require(Shared.AppearanceSchema)
local SuitAssembler = require(Shared.SuitAssembler)
local Remotes = require(Shared.Remotes)
local EquipmentMounts = require(Shared.EquipmentMounts)
local Ownership = require(script.Parent.OwnershipProvider)
local Store = require(script.Parent.AppearanceStore)

type Appearance = Schema.Appearance
type State = {
	appearance: Appearance,
	onboarded: boolean,
	loaded: boolean,
	loadOk: boolean,
	dirty: boolean,
	saveQueued: boolean,
	lastSubmit: number,
	lastState: number,
	untrack: (() -> ())?,
}

local AppearanceService = {}
local changedEvent = Instance.new("BindableEvent")
AppearanceService.Changed = changedEvent.Event

local states: { [Player]: State } = {}

local SUBMIT_COOLDOWN = 1.0
local STATE_COOLDOWN = 0.2
local SAVE_DEBOUNCE = 8

local function waitForState(player: Player, timeout: number): State?
	local t0 = os.clock()
	while player.Parent and os.clock() - t0 < timeout do
		local s = states[player]
		if s and s.loaded then
			return s
		end
		task.wait(0.1)
	end
	return states[player]
end

local function save(player: Player)
	local s = states[player]
	if not s or not s.loadOk or not s.dirty then
		return
	end
	s.dirty = false
	Store.save(player, { appearance = Schema.serialize(s.appearance), onboarded = s.onboarded })
end

local function queueSave(player: Player)
	local s = states[player]
	if not s then
		return
	end
	s.dirty = true
	if s.saveQueued then
		return
	end
	s.saveQueued = true
	task.delay(SAVE_DEBOUNCE, function()
		local cur = states[player]
		if cur then
			cur.saveQueued = false
			save(player)
		end
	end)
end

local function dress(player: Player, character: Model)
	local s = waitForState(player, 20)
	if not s or character.Parent == nil then
		return
	end
	if not player:HasAppearanceLoaded() then
		local done = false
		local conn = player.CharacterAppearanceLoaded:Connect(function()
			done = true
		end)
		local t0 = os.clock()
		while not done and os.clock() - t0 < 10 do
			task.wait(0.1)
		end
		conn:Disconnect()
	end
	if character.Parent then
		character:SetAttribute("TV_VisorOpen", false)
		SuitAssembler.apply(character, s.appearance)
	end
end

function AppearanceService.get(player: Player): Appearance
	local s = states[player]
	return if s then Schema.clone(s.appearance) else Schema.default()
end

function AppearanceService.isOnboarded(player: Player): boolean
	local s = states[player]
	return s ~= nil and s.onboarded
end

function AppearanceService.setHelmet(player: Player, on: boolean)
	local s = states[player]
	if not s then
		return
	end
	s.appearance.helmetOn = on
	local c = player.Character
	if c then
		SuitAssembler.setHelmet(c, on)
		if not on then
			c:SetAttribute("TV_VisorOpen", false)
		end
	end
	queueSave(player)
	changedEvent:Fire(player, Schema.clone(s.appearance))
end

local function setLamp(character: Model, on: boolean)
	character:SetAttribute("TV_LampOn", on)
	local torso = character:FindFirstChild("UpperTorso")
	local att = torso and torso:FindFirstChild("TV_ShoulderLight")
	local lamp = att and att:FindFirstChild("TV_Lamp")
	if lamp and lamp:IsA("SpotLight") then
		lamp.Enabled = on
	end
end

local function onPlayerAdded(player: Player)
	local s: State = {
		appearance = Schema.default(),
		onboarded = false,
		loaded = false,
		loadOk = false,
		dirty = false,
		saveQueued = false,
		lastSubmit = 0,
		lastState = 0,
		untrack = nil,
	}
	states[player] = s
	local ok, data = Store.load(player)
	if states[player] ~= s then
		return -- left while loading
	end
	s.loadOk = ok
	if ok and type(data) == "table" then
		s.appearance = Schema.sanitize(Schema.deserialize(data.appearance), Ownership.forPlayer(player))
		s.onboarded = data.onboarded == true
	elseif not ok then
		warn("[TinyverseSuit] appearance load failed for " .. player.Name .. "; using defaults without saving")
	end
	s.loaded = true
	s.untrack = EquipmentMounts.track(player)
	if player.Character then
		task.spawn(dress, player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	local s = states[player]
	if s and s.untrack then
		s.untrack()
	end
	save(player)
	states[player] = nil
end

function AppearanceService.start()
	local remotes = Remotes.server()
	local GetState = remotes.GetState :: RemoteFunction
	local Submit = remotes.Submit :: RemoteFunction
	local SetSuitState = remotes.SetSuitState :: RemoteEvent
	local StateChanged = remotes.StateChanged :: RemoteEvent

	GetState.OnServerInvoke = function(player: Player): any
		local s = waitForState(player, 15)
		if not s then
			return nil
		end
		return {
			appearance = Schema.serialize(s.appearance),
			owned = Ownership.snapshot(player),
			firstTime = not s.onboarded,
		}
	end

	Submit.OnServerInvoke = function(player: Player, raw: any, completeOnboarding: any): (boolean, any)
		local s = states[player]
		if not s or not s.loaded then
			return false, nil
		end
		local now = os.clock()
		if now - s.lastSubmit < SUBMIT_COOLDOWN then
			return false, Schema.serialize(s.appearance)
		end
		s.lastSubmit = now
		if type(raw) ~= "table" then
			return false, Schema.serialize(s.appearance)
		end
		local parsed = Schema.deserialize(raw)
		local clean = Schema.sanitize(parsed, Ownership.forPlayer(player))
		local changed = not Schema.equal(clean, s.appearance)
		s.appearance = clean
		if completeOnboarding == true and not s.onboarded then
			s.onboarded = true
			changed = true
		end
		if changed then
			local c = player.Character
			if c then
				SuitAssembler.apply(c, clean)
			end
			queueSave(player)
			changedEvent:Fire(player, Schema.clone(clean))
		end
		return true, Schema.serialize(clean)
	end

	SetSuitState.OnServerEvent:Connect(function(player: Player, key: any, value: any)
		local s = states[player]
		local c = player.Character
		if not s or not c or type(key) ~= "string" or type(value) ~= "boolean" then
			return
		end
		local now = os.clock()
		if now - s.lastState < STATE_COOLDOWN then
			return
		end
		s.lastState = now
		if key == "helmet" then
			AppearanceService.setHelmet(player, value)
		elseif key == "visor" then
			if c:GetAttribute("TV_HelmetOn") == true then
				c:SetAttribute("TV_VisorOpen", value)
			end
		elseif key == "lamp" then
			if s.appearance.accessories.Acc_ShoulderLight then
				setLamp(c, value)
			end
		end
	end)

	Ownership.Changed:Connect(function(player: Player)
		if player.Parent then
			StateChanged:FireClient(player, Ownership.snapshot(player))
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			dress(player, character)
		end)
		onPlayerAdded(player)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character)
			dress(player, character)
		end)
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	game:BindToClose(function()
		local threads = {}
		for player in states do
			table.insert(threads, task.spawn(save, player))
		end
		task.wait(2)
	end)
end

return AppearanceService
