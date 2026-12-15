--!strict
-- Client entry point for the Explorer Suit.
--  * First visit: opens the outfitting bay (always skippable with "Use default suit").
--  * Suit Station: any ProximityPrompt with attribute TV_SuitStation = true reopens it.
--  * Keys: H helmet, V visor, L shoulder lamp, J wrist check (touch buttons on mobile).
--
-- Client signals for other systems (ReplicatedStorage.TinyverseSuitClient, created here):
--   OpenOutfitting  (BindableEvent)  :Fire("station") to open from anywhere
--   ExpeditionBegin (BindableEvent)  fired once after onboarding is confirmed or skipped;
--                                    the opening cinematic / Lost Signal intro listens to this.
--   OutfittingOpen  (BoolValue)      true while the bay is open (pause HUD, hide prompts, ...)

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("TinyverseSuit")
local Schema = require(Shared.AppearanceSchema)
local Remotes = require(Shared.Remotes)
local PreviewStage = require(script.Parent.PreviewStage)
local CustomizationUI = require(script.Parent.CustomizationUI)
require(script.Parent.SuitEffectsClient).start()
require(script.Parent.SuitAnimations).start()

type Appearance = Schema.Appearance

local player = Players.LocalPlayer
local remotes = Remotes.client()
local GetState = remotes.GetState :: RemoteFunction
local Submit = remotes.Submit :: RemoteFunction
local SetSuitState = remotes.SetSuitState :: RemoteEvent
local StateChanged = remotes.StateChanged :: RemoteEvent

-- client signals
local signals = Instance.new("Folder")
signals.Name = "TinyverseSuitClient"
local OpenOutfitting = Instance.new("BindableEvent")
OpenOutfitting.Name = "OpenOutfitting"
OpenOutfitting.Parent = signals
local ExpeditionBegin = Instance.new("BindableEvent")
ExpeditionBegin.Name = "ExpeditionBegin"
ExpeditionBegin.Parent = signals
local OutfittingOpen = Instance.new("BoolValue")
OutfittingOpen.Name = "OutfittingOpen"
OutfittingOpen.Parent = signals
signals.Parent = ReplicatedStorage

local owned: { [string]: boolean } = {}
local saved: Appearance = Schema.default()
local working: Appearance = Schema.default()

local function owns(kind: string, id: string): boolean
	if kind == "color" or kind == "finish" then
		return true
	end
	return owned[kind .. ":" .. id] == true
end

local function fetchState(): any
	for attempt = 1, 5 do
		local ok, result = pcall(function()
			return GetState:InvokeServer()
		end)
		if ok and result then
			return result
		end
		task.wait(attempt)
	end
	return nil
end

-- ---------------------------------------------------------------------------------------
-- open / close
-- ---------------------------------------------------------------------------------------

local stage = PreviewStage.new()
local ui: any = nil
local openMode: string? = nil

local function controls(enabled: boolean)
	local ok, pm = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule") :: ModuleScript) :: any
	end)
	if ok and pm then
		local c = pm:GetControls()
		if enabled then c:Enable() else c:Disable() end
	end
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, enabled)
	end)
end

local function close(beginExpedition: boolean)
	if not openMode then
		return
	end
	if ui then
		ui:destroy()
		ui = nil
	end
	stage:hide()
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	controls(true)
	openMode = nil
	OutfittingOpen.Value = false
	if beginExpedition then
		ExpeditionBegin:Fire()
	end
end

local function submit(a: Appearance, completeOnboarding: boolean): boolean
	local ok, accepted, clean = pcall(function()
		return Submit:InvokeServer(Schema.serialize(a), completeOnboarding)
	end)
	if ok and accepted and clean then
		saved = Schema.sanitize(Schema.deserialize(clean), owns)
		working = Schema.clone(saved)
		return true
	end
	return false
end

local function refreshUI()
	if ui then
		ui:setState(working, owned, not Schema.equal(working, saved))
	end
end

local function open(mode: string)
	if openMode then
		return
	end
	openMode = mode
	OutfittingOpen.Value = true
	working = Schema.clone(saved)
	controls(false)
	stage:show(working)
	local playerGui = player:WaitForChild("PlayerGui")
	ui = CustomizationUI.new(playerGui, mode, {
		onChange = function(a: Appearance)
			working = Schema.sanitize(a, owns)
			stage:setAppearance(working)
			refreshUI()
		end,
		onCategory = function(focus: string)
			stage:focus(focus)
		end,
		onReset = function()
			working = Schema.sanitize(Schema.default(), owns)
			stage:setAppearance(working)
			refreshUI()
			ui:toast("Reset to the standard Pioneer configuration")
		end,
		onRandomize = function()
			working = Schema.randomize(working, owns)
			stage:setAppearance(working)
			refreshUI()
		end,
		onSave = function()
			if submit(working, false) then
				ui:toast("Appearance saved")
			else
				ui:toast("Could not save right now. Try again in a moment.", true)
			end
			refreshUI()
		end,
		onConfirm = function()
			if submit(working, mode == "onboarding") then
				close(mode == "onboarding")
			else
				ui:toast("Could not reach the server. Try again.", true)
			end
		end,
		onSkip = function()
			-- default suit, onboarding complete, straight into the game
			submit(Schema.sanitize(Schema.default(), owns), true)
			close(true)
		end,
		onClose = function()
			close(false)
		end,
		onRotate = function(dx: number)
			stage:rotate(dx)
		end,
		onZoom = function(f: number)
			stage:zoom(f)
		end,
		onHelmetPreview = function(on: boolean)
			stage:setHelmetPreview(on)
		end,
	})
	ui:selectCategory("Helmet")
	refreshUI()
end

-- ---------------------------------------------------------------------------------------
-- gameplay keybinds
-- ---------------------------------------------------------------------------------------

local function bindToggles()
	local function toggle(key: string, attr: string)
		return function(_: string, state: Enum.UserInputState)
			if state ~= Enum.UserInputState.Begin or openMode then
				return Enum.ContextActionResult.Pass
			end
			local c = player.Character
			if not c then
				return Enum.ContextActionResult.Pass
			end
			SetSuitState:FireServer(key, not (c:GetAttribute(attr) == true))
			return Enum.ContextActionResult.Sink
		end
	end
	ContextActionService:BindAction("TV_Helmet", toggle("helmet", "TV_HelmetOn"), true, Enum.KeyCode.H, Enum.KeyCode.ButtonL3)
	ContextActionService:BindAction("TV_Visor", toggle("visor", "TV_VisorOpen"), true, Enum.KeyCode.V)
	ContextActionService:BindAction("TV_Lamp", toggle("lamp", "TV_LampOn"), true, Enum.KeyCode.L, Enum.KeyCode.ButtonR3)
	ContextActionService:SetTitle("TV_Helmet", "Helmet")
	ContextActionService:SetTitle("TV_Visor", "Visor")
	ContextActionService:SetTitle("TV_Lamp", "Lamp")
	ContextActionService:SetPosition("TV_Lamp", UDim2.new(1, -170, 1, -150))
	ContextActionService:SetPosition("TV_Helmet", UDim2.new(1, -230, 1, -100))
	ContextActionService:SetPosition("TV_Visor", UDim2.new(1, -230, 1, -160))
end

-- ---------------------------------------------------------------------------------------
-- boot
-- ---------------------------------------------------------------------------------------

OpenOutfitting.Event:Connect(function(mode: string?)
	open(mode or "station")
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
	if who == player and prompt:GetAttribute("TV_SuitStation") == true then
		open("station")
	end
end)

StateChanged.OnClientEvent:Connect(function(newOwned: any)
	if type(newOwned) == "table" then
		owned = newOwned
		refreshUI()
	end
end)

local state = fetchState()
if state then
	owned = state.owned or {}
	saved = Schema.sanitize(Schema.deserialize(state.appearance), owns)
	working = Schema.clone(saved)
end
bindToggles()

if state and state.firstTime then
	if not player.Character then
		player.CharacterAdded:Wait()
	end
	local c = player.Character
	if c and not c:GetAttribute("TV_SuitApplied") then
		-- give the server a moment to dress the character the preview is cloned from
		local t0 = os.clock()
		while c.Parent and not c:GetAttribute("TV_SuitApplied") and os.clock() - t0 < 8 do
			task.wait(0.1)
		end
	end
	open("onboarding")
end
