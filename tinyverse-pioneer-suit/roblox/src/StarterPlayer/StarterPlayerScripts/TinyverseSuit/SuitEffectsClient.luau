--!strict
-- Per-client suit presentation for every character in the server:
--   * visor raise/lower (animates the TV_VisorHinge Motor6D from the TV_VisorOpen attribute)
--   * distance LOD: small detail meshes of OTHER players hide beyond LOD_DISTANCE
--   * wrist computer screen (local player): SurfaceGui fed by player attributes
--   * environment reactions from the character attribute TV_Environment:
--       "Desert"  dust builds up on fabric, dust kicked up while moving
--       "Snow"    frost builds up, light snow settles on shoulders
--       "Rain"    droplets run on the visor
--       "Cold"    brief visor condensation when entering, then clears
--       "Cave"    grime builds up on fabric
--     anything else slowly cleans the suit again. Visiting a Suit Station resets it.
--   Effects scale with the player's graphics quality and never cover the visor fully.
--
-- Contract for gameplay (set on the server so all clients agree):
--   character:SetAttribute("TV_Environment", "Desert")
-- Wrist computer data (set on the Player, server or client):
--   TV_Mission, TV_Planet, TV_Objective (string), TV_Temperature (number, C),
--   TV_Oxygen (0..1), TV_Battery (0..1), TV_Hazard (string)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserGameSettings = UserSettings():GetService("UserGameSettings")

local SuitEffects = {}

local LOD_DISTANCE = 140
local VISOR_OPEN_ANGLE = math.rad(72)
local DIRT = {
	Desert = Color3.fromHex("B89A73"),
	Cave = Color3.fromHex("6B5A4A"),
	Snow = Color3.fromHex("F4F8FF"),
}

local function quality(): number
	local q = UserGameSettings.SavedQualityLevel.Value
	return if q == 0 then 6 else q -- 0 = automatic: assume medium
end

type CharState = {
	character: Model,
	conns: { RBXScriptConnection },
	dirt: number, -- 0..1 build-up
	dirtColor: Color3,
	baseColors: { [Instance]: Color3 },
	visor: number,
	emitters: { ParticleEmitter },
	fog: number,
}

local states: { [Model]: CharState } = {}

local function suitParts(character: Model, role: string?): { BasePart }
	local out = {}
	local folder = character:FindFirstChild("TV_Suit")
	if folder then
		for _, d in folder:GetDescendants() do
			if d:IsA("BasePart") and (role == nil or d:GetAttribute("Role") == role) then
				table.insert(out, d)
			end
		end
	end
	return out
end

local function visorPart(character: Model): BasePart?
	for _, p in suitParts(character, "Visor") do
		return p
	end
	return nil
end

-- Record the clean tint of every tintable surface so dirt can blend from it.
local function captureBase(s: CharState)
	s.baseColors = {}
	for _, p in suitParts(s.character) do
		local sa = p:FindFirstChildOfClass("SurfaceAppearance")
		local role = p:GetAttribute("Role")
		if role == "Suit" or role == "Plates" or role == "Upper" or role == "Glove" or role == "Pouch" then
			if sa then
				s.baseColors[sa] = sa.Color
			else
				s.baseColors[p] = p.Color
			end
		end
	end
end

local function applyDirt(s: CharState)
	local k = s.dirt * 0.38
	for inst, base in s.baseColors do
		if inst.Parent then
			local c = base:Lerp(s.dirtColor, k)
			if inst:IsA("SurfaceAppearance") then
				inst.Color = c
			elseif inst:IsA("BasePart") then
				inst.Color = c
			end
		end
	end
end

local function makeEmitters(s: CharState)
	for _, e in s.emitters do
		e:Destroy()
	end
	s.emitters = {}
	local c = s.character
	local lower = c:FindFirstChild("LowerTorso")
	local dustAtt = lower and lower:FindFirstChild("TV_DustEmitter")
	if dustAtt then
		local e = Instance.new("ParticleEmitter")
		e.Name = "TV_Dust"
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Rate = 0
		e.Lifetime = NumberRange.new(0.8, 1.4)
		e.Speed = NumberRange.new(0.5, 1.5)
		e.SpreadAngle = Vector2.new(70, 70)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.2) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(1, 1) })
		e.Color = ColorSequence.new(DIRT.Desert)
		e.Acceleration = Vector3.new(0, -1, 0)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Parent = dustAtt
		table.insert(s.emitters, e)
	end
	local torso = c:FindFirstChild("UpperTorso") :: BasePart?
	if torso then
		local snowAtt = torso:FindFirstChild("TV_SnowSettle") :: Attachment?
		if not snowAtt then
			local a = Instance.new("Attachment")
			a.Name = "TV_SnowSettle"
			a.Position = Vector3.new(0, torso.Size.Y * 0.62, 0)
			a.Parent = torso
			snowAtt = a
		end
		local e = Instance.new("ParticleEmitter")
		e.Name = "TV_Snow"
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Rate = 0
		e.Lifetime = NumberRange.new(1.5, 2.5)
		e.Speed = NumberRange.new(0, 0.2)
		e.Size = NumberSequence.new(0.08)
		e.Color = ColorSequence.new(Color3.new(1, 1, 1))
		e.LockedToPart = true
		e.Parent = snowAtt
		table.insert(s.emitters, e)
	end
	local visor = visorPart(c)
	if visor then
		local e = Instance.new("ParticleEmitter")
		e.Name = "TV_Droplets"
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Rate = 0
		e.Lifetime = NumberRange.new(0.6, 1.2)
		e.Speed = NumberRange.new(0.2, 0.5)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Size = NumberSequence.new(0.035)
		e.Transparency = NumberSequence.new(0.35)
		e.Color = ColorSequence.new(Color3.fromHex("D8EEFF"))
		e.LockedToPart = true
		e.Acceleration = Vector3.new(0, -2, 0)
		e.Parent = visor
		table.insert(s.emitters, e)
	end
end

local function emitter(s: CharState, name: string): ParticleEmitter?
	for _, e in s.emitters do
		if e.Name == name then
			return e
		end
	end
	return nil
end

local function onSuitApplied(s: CharState)
	captureBase(s)
	makeEmitters(s)
	applyDirt(s)
	s.visor = if s.character:GetAttribute("TV_VisorOpen") == true then 1 else 0
end

local function track(character: Model)
	if states[character] then
		return
	end
	local s: CharState = {
		character = character, conns = {}, dirt = 0, dirtColor = DIRT.Desert, baseColors = {}, visor = 0, emitters = {}, fog = 0,
	}
	states[character] = s
	table.insert(s.conns, character.ChildAdded:Connect(function(ch)
		if ch.Name == "TV_Suit" then
			task.defer(onSuitApplied, s)
		end
	end))
	table.insert(s.conns, character:GetAttributeChangedSignal("TV_Environment"):Connect(function()
		local env = character:GetAttribute("TV_Environment")
		if env == "Cold" or env == "Snow" then
			s.fog = 1 -- condensation pulse when entering the cold
		end
		if typeof(env) == "string" and DIRT[env] then
			s.dirtColor = DIRT[env]
		end
	end))
	table.insert(s.conns, character.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			for _, c in s.conns do
				c:Disconnect()
			end
			states[character] = nil
		end
	end))
	if character:FindFirstChild("TV_Suit") then
		onSuitApplied(s)
	end
end

-- Resets the build-up (called when the player uses a Suit Station).
function SuitEffects.clean(character: Model)
	local s = states[character]
	if s then
		s.dirt = 0
		applyDirt(s)
	end
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	local camPos = cam.CFrame.Position
	local q = quality()
	local localChar = Players.LocalPlayer.Character
	for character, s in states do
		-- visor
		local goal = if character:GetAttribute("TV_VisorOpen") == true then 1 else 0
		if math.abs(goal - s.visor) > 1e-3 then
			s.visor += math.clamp(goal - s.visor, -dt * 2.4, dt * 2.4)
			local v = visorPart(character)
			local hinge = v and v:FindFirstChild("TV_VisorHinge")
			if hinge and hinge:IsA("Motor6D") then
				-- drive C0 locally (not Transform, which an Animator may overwrite every frame)
				local base = hinge:GetAttribute("TV_BaseC0")
				if typeof(base) ~= "CFrame" then
					base = hinge.C0
					hinge:SetAttribute("TV_BaseC0", base)
				end
				local e = s.visor * s.visor * (3 - 2 * s.visor) -- smoothstep
				hinge.C0 = (base :: CFrame) * CFrame.Angles(VISOR_OPEN_ANGLE * e, 0, 0)
			end
		end
		-- LOD for other players
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and character ~= localChar then
			local far = (root.Position - camPos).Magnitude > LOD_DISTANCE or q <= 2
			if far ~= (character:GetAttribute("TV_LodFar") == true) then
				character:SetAttribute("TV_LodFar", far)
				for _, p in suitParts(character) do
					if p:GetAttribute("TV_Detail") then
						p.LocalTransparencyModifier = if far then 1 else 0
					end
				end
			end
		end
		-- environment
		local env = character:GetAttribute("TV_Environment")
		local dirty = env == "Desert" or env == "Cave" or env == "Snow"
		local rate = if dirty then dt / 240 else -dt / 120 -- ~4 min to fully dusty, 2 min to clean
		local before = s.dirt
		s.dirt = math.clamp(s.dirt + rate, 0, 1)
		if math.abs(s.dirt - before) > 0 and (math.floor(s.dirt * 40) ~= math.floor(before * 40)) then
			applyDirt(s)
		end
		local hum = character:FindFirstChildOfClass("Humanoid")
		local moving = hum ~= nil and hum.MoveDirection.Magnitude > 0.1 and hum.FloorMaterial ~= Enum.Material.Air
		local allowFx = q >= 4
		local dust = emitter(s, "TV_Dust")
		if dust then
			dust.Rate = if allowFx and env == "Desert" and moving then 14 else 0
		end
		local snow = emitter(s, "TV_Snow")
		if snow then
			snow.Rate = if allowFx and env == "Snow" then 3 else 0
		end
		local drops = emitter(s, "TV_Droplets")
		local helmetOn = character:GetAttribute("TV_HelmetOn") == true
		if drops then
			drops.Rate = if allowFx and env == "Rain" and helmetOn and s.visor < 0.5 then 10 else 0
		end
		-- condensation: visor briefly mists up (only ever partially)
		if s.fog > 0 then
			s.fog = math.max(0, s.fog - dt / 6)
			local v = visorPart(character)
			if v and helmetOn then
				v.LocalTransparencyModifier = 0
				v.Reflectance = 0.15 + 0.25 * s.fog
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------
-- Wrist computer screen (local player)
-- ---------------------------------------------------------------------------------------

local function wristScreen(character: Model)
	local folder = character:WaitForChild("TV_Suit", 15)
	if not folder then
		return
	end
	local wc = folder:FindFirstChild("Pioneer_WristComputer")
	local screen: BasePart? = nil
	if wc then
		for _, p in wc:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("Role") == "Screen" then
				screen = p
			end
		end
	end
	if not screen then
		return
	end
	local player = Players.LocalPlayer
	local gui = Instance.new("SurfaceGui")
	gui.Name = "TV_WristUI"
	gui.Face = Enum.NormalId.Left -- the screen faces -X on the left forearm
	gui.CanvasSize = Vector2.new(330, 210)
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.ResetOnSpawn = false
	gui.Adornee = screen
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromHex("07141A")
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local function text(y: number, size: number, color: string, weight: Enum.FontWeight): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromOffset(14, y)
		t.Size = UDim2.new(1, -28, 0, size + 4)
		t.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", weight)
		t.TextSize = size
		t.TextColor3 = Color3.fromHex(color)
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.Text = ""
		t.Parent = bg
		return t
	end
	local header = text(8, 13, "4FD1E0", Enum.FontWeight.Bold)
	local mission = text(30, 20, "E8F6F8", Enum.FontWeight.SemiBold)
	local objective = text(56, 14, "9FC7CE", Enum.FontWeight.Regular)
	local env = text(92, 14, "E8F6F8", Enum.FontWeight.Medium)
	local hazard = text(114, 14, "F2A53A", Enum.FontWeight.SemiBold)
	local function barRow(y: number, name: string): (Frame, TextLabel)
		local l = text(y, 12, "9FC7CE", Enum.FontWeight.Medium)
		l.Text = name
		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(70, y + 5)
		track.Size = UDim2.new(1, -90, 0, 7)
		track.BackgroundColor3 = Color3.fromHex("123039")
		track.BorderSizePixel = 0
		track.Parent = bg
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = Color3.fromHex("4FD1E0")
		fill.BorderSizePixel = 0
		fill.Parent = track
		return fill, l
	end
	local o2, _ = barRow(150, "O\u{2082}")
	local bat, _ = barRow(172, "POWER")
	gui.Parent = player:WaitForChild("PlayerGui")

	local function refresh()
		header.Text = "PNR-01  \u{00B7}  " .. tostring(player:GetAttribute("TV_Planet") or "HOME WORLD")
		mission.Text = tostring(player:GetAttribute("TV_Mission") or "Lost Signal")
		objective.Text = tostring(player:GetAttribute("TV_Objective") or "Await transmission")
		local temp = player:GetAttribute("TV_Temperature")
		env.Text = if typeof(temp) == "number" then string.format("TEMP %d\u{00B0}C", math.floor(temp + 0.5)) else "TEMP --"
		local h = player:GetAttribute("TV_Hazard")
		hazard.Text = if typeof(h) == "string" and h ~= "" then "\u{26A0} " .. h else ""
		local ox = player:GetAttribute("TV_Oxygen")
		local bt = player:GetAttribute("TV_Battery")
		local oxv = if typeof(ox) == "number" then math.clamp(ox, 0, 1) else 1
		local btv = if typeof(bt) == "number" then math.clamp(bt, 0, 1) else 1
		TweenService:Create(o2, TweenInfo.new(0.3), { Size = UDim2.fromScale(oxv, 1) }):Play()
		TweenService:Create(bat, TweenInfo.new(0.3), { Size = UDim2.fromScale(btv, 1) }):Play()
		o2.BackgroundColor3 = if oxv < 0.25 then Color3.fromHex("E5675B") else Color3.fromHex("4FD1E0")
	end
	refresh()
	local conn = player.AttributeChanged:Connect(refresh)
	character.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			conn:Disconnect()
			gui:Destroy()
		end
	end)
	folder.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			conn:Disconnect()
			gui:Destroy()
			if character.Parent then
				task.spawn(wristScreen, character) -- suit was rebuilt
			end
		end
	end)
end

function SuitEffects.start()
	local function hookPlayer(p: Player)
		local function onChar(c: Model)
			track(c)
			if p == Players.LocalPlayer then
				task.spawn(wristScreen, c)
			end
		end
		if p.Character then
			onChar(p.Character)
		end
		p.CharacterAdded:Connect(onChar)
	end
	for _, p in Players:GetPlayers() do
		hookPlayer(p)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	RunService.RenderStepped:Connect(step)
end

return SuitEffects
