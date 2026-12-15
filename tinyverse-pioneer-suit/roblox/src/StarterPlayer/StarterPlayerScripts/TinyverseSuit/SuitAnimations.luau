--!strict
-- Explorer gestures for the local character (client-owned, so they replicate to everyone):
--   * TV_WristCheck  — key J / gamepad DPadDown / touch button; also callable from gameplay
--   * TV_VisorToggle — plays whenever the local player's visor attribute flips
-- and, only when Catalog.ReplaceMovementAnimations is true, swaps the default Animate script's
-- idle / walk / run ids for the Explorer set. That flag is off by default so the game's own
-- movement animations stay in charge until the movement owner opts in.
--
-- Every id is read from Catalog.Animations; an empty id means "not uploaded yet" and the
-- matching feature silently does nothing.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage:WaitForChild("TinyverseSuit"):WaitForChild("SuitCatalog"))

local SuitAnimations = {}

local player = Players.LocalPlayer
local tracks: { [string]: AnimationTrack } = {}
local charConns: { RBXScriptConnection } = {}

local function idFor(key: string): string?
	local raw = Catalog.Animations[key]
	if type(raw) ~= "string" or raw == "" then
		return nil
	end
	return if string.find(raw, "rbxassetid://", 1, true) then raw else "rbxassetid://" .. raw
end

local function animatorOf(character: Model): Animator?
	local hum = character:FindFirstChildOfClass("Humanoid")
	return hum and hum:FindFirstChildOfClass("Animator")
end

local function track(character: Model, key: string, priority: Enum.AnimationPriority): AnimationTrack?
	local existing = tracks[key]
	if existing then
		return existing
	end
	local id = idFor(key)
	local animator = animatorOf(character)
	if not id or not animator then
		return nil
	end
	local a = Instance.new("Animation")
	a.AnimationId = id
	local ok, t = pcall(function()
		return (animator :: Animator):LoadAnimation(a)
	end)
	if not ok or not t then
		return nil
	end
	t.Priority = priority
	t.Looped = false
	tracks[key] = t
	return t
end

function SuitAnimations.play(key: string): boolean
	local c = player.Character
	if not c then
		return false
	end
	local hum = c:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum.Sit then
		return false -- seated in a rover / cockpit: the vehicle owns the pose
	end
	local t = track(c, key, Enum.AnimationPriority.Action)
	if not t then
		return false
	end
	t:Play(0.15)
	return true
end

-- Standard Animate script layout: Animate.<state>.<Animation child>.AnimationId
local MOVEMENT: { [string]: string } = { idle = "Idle", walk = "Walk", run = "Run" }

local function applyMovement(character: Model)
	if not Catalog.ReplaceMovementAnimations then
		return
	end
	local animate = character:WaitForChild("Animate", 5)
	if not animate then
		return
	end
	for state, key in MOVEMENT do
		local id = idFor(key)
		local folder = animate:FindFirstChild(state)
		if id and folder then
			for _, a in folder:GetChildren() do
				if a:IsA("Animation") then
					a.AnimationId = id
				end
			end
		end
	end
end

local function onCharacter(character: Model)
	for _, cn in charConns do
		cn:Disconnect()
	end
	table.clear(charConns)
	table.clear(tracks) -- tracks belong to the old Animator
	applyMovement(character)
	table.insert(charConns, character:GetAttributeChangedSignal("TV_VisorOpen"):Connect(function()
		SuitAnimations.play("VisorToggle")
	end))
end

function SuitAnimations.start()
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	if idFor("WristCheck") then
		ContextActionService:BindAction("TV_WristCheck", function(_, inputState)
			if inputState == Enum.UserInputState.Begin then
				SuitAnimations.play("WristCheck")
			end
			return Enum.ContextActionResult.Sink
		end, true, Enum.KeyCode.J, Enum.KeyCode.DPadDown)
		ContextActionService:SetTitle("TV_WristCheck", "Wrist")
		ContextActionService:SetPosition("TV_WristCheck", UDim2.new(1, -170, 1, -210))
	end
end

return SuitAnimations
