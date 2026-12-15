--!strict
-- The equipment-bay preview: a client-only 3D room, a live copy of the player's avatar wearing
-- the suit being configured, studio lighting, slow ambient motion and an orbit camera.
--
--   local stage = PreviewStage.new()
--   stage:show(appearance)        -- builds room + dummy, takes the camera
--   stage:setAppearance(a)        -- live update
--   stage:focus("Helmet")         -- Full | Helmet | Hands | Feet | Back | Chest | Wrist
--   stage:rotate(dx) / stage:zoom(d)
--   stage:hide()                  -- restores camera, lighting and removes everything
--
-- Nothing here replicates: every Instance is created on the client, far from the play area.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("TinyverseSuit")
local SuitAssembler = require(Shared.SuitAssembler)
local Catalog = require(Shared.SuitCatalog)
local Schema = require(Shared.AppearanceSchema)

type Appearance = Schema.Appearance

local ORIGIN = CFrame.new(0, 4000, 0) -- far above the world; nothing streams here
local DUMMY_YAW = math.rad(200)

-- focus point (relative to the platform), distance, pitch
local FOCUS = {
	Full = { Vector3.new(0, 2.7, 0), 10.5, math.rad(4) },
	Helmet = { Vector3.new(0, 4.35, 0), 4.2, math.rad(3) },
	Chest = { Vector3.new(0, 3.4, 0), 5.2, math.rad(2) },
	Hands = { Vector3.new(-0.9, 2.0, 0), 4.6, math.rad(8) },
	Feet = { Vector3.new(0, 0.6, 0), 4.8, math.rad(14) },
	Back = { Vector3.new(0, 3.2, 0), 6.5, math.rad(6) },
	Wrist = { Vector3.new(0.9, 2.6, 0), 3.4, math.rad(10) },
} :: { [string]: { any } }
-- how the dummy turns for a focus (so the camera never has to orbit behind walls)
local FOCUS_YAW = { Back = math.rad(180), Hands = math.rad(-25), Wrist = math.rad(35) } :: { [string]: number }

local PreviewStage = {}
PreviewStage.__index = PreviewStage

export type Stage = typeof(setmetatable({} :: {
	room: Model?,
	dummy: Model?,
	appearance: Appearance?,
	yaw: number,
	targetYaw: number,
	userYaw: number,
	zoomScale: number,
	focusName: string,
	camFocus: Vector3,
	camDist: number,
	camPitch: number,
	conns: { RBXScriptConnection },
	saved: { [string]: any },
	effects: { Instance },
	animated: { [Instance]: number },
	t: number,
}, PreviewStage))

function PreviewStage.new(): Stage
	local self = setmetatable({
		room = nil,
		dummy = nil,
		appearance = nil,
		yaw = DUMMY_YAW,
		targetYaw = DUMMY_YAW,
		userYaw = 0,
		zoomScale = 1,
		focusName = "Full",
		camFocus = FOCUS.Full[1],
		camDist = FOCUS.Full[2],
		camPitch = FOCUS.Full[3],
		conns = {},
		saved = {},
		effects = {},
		animated = {},
		t = 0,
	} :: any, PreviewStage)
	return (self :: any) :: Stage
end

-- ---------------------------------------------------------------------------------------
-- Room
-- ---------------------------------------------------------------------------------------

local function part(props: { [string]: any }): BasePart
	local shape = props.Shape
	local p: BasePart = if props.Wedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = props.CastShadow ~= false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape and p:IsA("Part") then
		p.Shape = shape
	end
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color or Color3.fromHex("2A2F35")
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Reflectance = props.Reflectance or 0
	p.Transparency = props.Transparency or 0
	p.Name = props.Name or "Piece"
	return p
end

local function buildRoom(): (Model, { [Instance]: number })
	local room = Instance.new("Model")
	room.Name = "TV_EquipmentBay"
	local animated: { [Instance]: number } = {}
	local function add(p: Instance)
		p.Parent = room
		return p
	end
	local steel = Color3.fromHex("3B4148")
	local dark = Color3.fromHex("15181C")
	local trim = Color3.fromHex("5A626B")

	-- floor + preparation platform
	add(part({ Name = "Floor", Size = Vector3.new(60, 1, 60), CFrame = ORIGIN * CFrame.new(0, -0.5, 0),
		Color = Color3.fromHex("1B1F24"), Material = Enum.Material.DiamondPlate, Reflectance = 0.02 }))
	add(part({ Name = "Platform", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 6.4, 6.4),
		CFrame = ORIGIN * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromHex("23282E"),
		Material = Enum.Material.Metal }))
	local ring = add(part({ Name = "PlatformRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.05, 6.0, 6.0),
		CFrame = ORIGIN * CFrame.new(0, 0.31, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromHex("F2A53A"),
		Material = Enum.Material.Neon, CastShadow = false })) :: BasePart
	add(part({ Name = "PlatformInset", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.06, 5.7, 5.7),
		CFrame = ORIGIN * CFrame.new(0, 0.32, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromHex("1D2126"),
		Material = Enum.Material.Metal }))
	ring.Transparency = 0.35
	animated[ring] = 1

	-- curved back wall of lockers (an arc of panels behind the explorer)
	for i = -6, 6 do
		local a = math.rad(i * 13)
		local r = 13
		local cf = ORIGIN * CFrame.Angles(0, a, 0) * CFrame.new(0, 5, -r) -- behind the explorer; local +Z faces the platform
		add(part({ Name = "Panel", Size = Vector3.new(2.85, 10, 0.4), CFrame = cf, Color = steel, Material = Enum.Material.Metal }))
		add(part({ Name = "Seam", Size = Vector3.new(0.12, 10, 0.5), CFrame = cf * CFrame.new(1.47, 0, 0), Color = dark }))
		if i % 2 == 0 then
			-- equipment locker: door, helmet shelf, status light
			add(part({ Name = "LockerDoor", Size = Vector3.new(2.2, 6.4, 0.2), CFrame = cf * CFrame.new(0, -0.6, 0.3),
				Color = Color3.fromHex("2C3238"), Material = Enum.Material.Metal }))
			add(part({ Name = "LockerWindow", Size = Vector3.new(1.6, 2.2, 0.05), CFrame = cf * CFrame.new(0, 1.0, 0.42),
				Color = Color3.fromHex("0E1216"), Material = Enum.Material.Glass, Transparency = 0.2, Reflectance = 0.2 }))
			local led = add(part({ Name = "LockerLed", Size = Vector3.new(0.5, 0.08, 0.05), CFrame = cf * CFrame.new(0, 3.2, 0.42),
				Color = if i % 4 == 0 then Color3.fromHex("4FD1E0") else Color3.fromHex("F2A53A"), Material = Enum.Material.Neon,
				CastShadow = false })) :: BasePart
			animated[led] = 2 + (i + 6) * 0.37
		else
			for k = 0, 4 do
				add(part({ Name = "Vent", Size = Vector3.new(2.2, 0.1, 0.1), CFrame = cf * CFrame.new(0, -3 + k * 0.35, 0.25), Color = dark }))
			end
		end
	end
	-- ceiling lighting rig
	add(part({ Name = "Truss", Size = Vector3.new(16, 0.5, 0.5), CFrame = ORIGIN * CFrame.new(0, 11, -3), Color = trim, Material = Enum.Material.Metal }))
	add(part({ Name = "Truss2", Size = Vector3.new(16, 0.5, 0.5), CFrame = ORIGIN * CFrame.new(0, 11, 6), Color = trim, Material = Enum.Material.Metal }))
	local strip = add(part({ Name = "LightStrip", Size = Vector3.new(12, 0.12, 0.6), CFrame = ORIGIN * CFrame.new(0, 10.7, -3),
		Color = Color3.fromHex("DDEBFF"), Material = Enum.Material.Neon, CastShadow = false }))
	-- slowly orbiting service arm (gives the room life)
	local arm = add(part({ Name = "ServiceArm", Size = Vector3.new(0.35, 0.35, 5), CFrame = ORIGIN * CFrame.new(0, 9.5, 0),
		Color = trim, Material = Enum.Material.Metal })) :: BasePart
	animated[arm] = -1

	-- lights
	local function light(name: string, cf: CFrame, color: Color3, brightness: number, range: number, angle: number)
		local anchor = add(part({ Name = name, Size = Vector3.new(0.2, 0.2, 0.2), CFrame = cf, Transparency = 1, CastShadow = false }))
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Front
		s.Color = color
		s.Brightness = brightness
		s.Range = range
		s.Angle = angle
		s.Shadows = true
		s.Parent = anchor
	end
	local target = ORIGIN.Position + Vector3.new(0, 2.8, 0)
	light("Key", CFrame.lookAt(ORIGIN.Position + Vector3.new(-6, 9, 7), target), Color3.fromHex("FFF1E2"), 3.2, 24, 50)
	light("Fill", CFrame.lookAt(ORIGIN.Position + Vector3.new(7, 4, 6), target), Color3.fromHex("CFE3FF"), 0.9, 22, 70)
	light("RimCyan", CFrame.lookAt(ORIGIN.Position + Vector3.new(-5, 7, -6), target), Color3.fromHex("7FD8F0"), 2.4, 20, 45)
	light("RimAmber", CFrame.lookAt(ORIGIN.Position + Vector3.new(5, 6, -6), target), Color3.fromHex("FFB25C"), 2.0, 20, 45)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromHex("F2A53A")
	glow.Brightness = 0.6
	glow.Range = 7
	glow.Parent = ring
	local stripLight = Instance.new("SurfaceLight")
	stripLight.Face = Enum.NormalId.Bottom
	stripLight.Brightness = 0.8
	stripLight.Range = 14
	stripLight.Angle = 100
	stripLight.Color = Color3.fromHex("DDEBFF")
	stripLight.Parent = strip

	-- drifting dust in the light beams
	local dustAnchor = add(part({ Name = "Dust", Size = Vector3.new(10, 8, 10), CFrame = ORIGIN * CFrame.new(0, 4, 0),
		Transparency = 1, CastShadow = false }))
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dust.Rate = 6
	dust.Lifetime = NumberRange.new(8, 12)
	dust.Speed = NumberRange.new(0.05, 0.2)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Size = NumberSequence.new(0.04)
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1),
	})
	dust.LightEmission = 0.4
	dust.Color = ColorSequence.new(Color3.fromHex("FFE9CF"))
	dust.Parent = dustAnchor
	return room, animated
end

-- ---------------------------------------------------------------------------------------
-- Dummy (a local copy of the player's avatar)
-- ---------------------------------------------------------------------------------------

local function makeDummy(): Model?
	local player = Players.LocalPlayer
	local character = player.Character
	local dummy: Model? = nil
	if character then
		local was = character.Archivable
		character.Archivable = true
		local ok, c = pcall(function()
			return character:Clone()
		end)
		character.Archivable = was
		if ok and c then
			dummy = c
		end
	end
	if not dummy then
		local ok, m = pcall(function()
			local desc = Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
			return Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
		end)
		if ok then
			dummy = m
		end
	end
	if not dummy then
		return nil
	end
	assert(dummy)
	for _, d in dummy:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("Tool") or d:IsA("ForceField") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local old = dummy:FindFirstChild("TV_Suit")
	if old then
		old:Destroy()
	end
	dummy.Name = "TV_PreviewExplorer"
	local hum = dummy:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.PlatformStand = true
		hum.BreakJointsOnDeath = false
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	end
	local root = dummy:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
	end
	return dummy
end

-- Breathing / weight shift when no idle animation asset is configured.
local function proceduralIdle(dummy: Model, t: number)
	local function joint(partName: string, jointName: string): Motor6D?
		local p = dummy:FindFirstChild(partName)
		local m = p and p:FindFirstChild(jointName)
		return if m and m:IsA("Motor6D") then m else nil
	end
	local breath = math.sin(t * 1.6)
	local sway = math.sin(t * 0.45)
	local waist = joint("UpperTorso", "Waist")
	if waist then
		waist.Transform = CFrame.Angles(math.rad(1.2 * breath), math.rad(2.5 * sway), 0)
	end
	local neck = joint("Head", "Neck")
	if neck then
		neck.Transform = CFrame.Angles(math.rad(-1 + 1.5 * math.sin(t * 0.7)), math.rad(-6 * math.sin(t * 0.3)), 0)
	end
	local rs = joint("RightUpperArm", "RightShoulder")
	if rs then
		rs.Transform = CFrame.Angles(math.rad(1.5 * breath), 0, math.rad(4 + 0.8 * breath))
	end
	local ls = joint("LeftUpperArm", "LeftShoulder")
	if ls then
		ls.Transform = CFrame.Angles(math.rad(1.5 * breath), 0, math.rad(-4 - 0.8 * breath))
	end
	for _, side in { "Right", "Left" } do
		local e = joint(side .. "LowerArm", side .. "Elbow")
		if e then
			e.Transform = CFrame.Angles(math.rad(9 + 1.2 * breath), 0, 0)
		end
	end
	local root = joint("LowerTorso", "Root")
	if root then
		root.Transform = CFrame.new(0, 0.015 * breath, 0) * CFrame.Angles(0, 0, math.rad(1.2 * sway))
	end
end

-- ---------------------------------------------------------------------------------------
-- Stage
-- ---------------------------------------------------------------------------------------

function PreviewStage.show(self: Stage, appearance: Appearance)
	self:hide()
	local room, animated = buildRoom()
	room.Parent = workspace
	self.room = room
	self.animated = animated

	local dummy = makeDummy()
	if dummy then
		dummy.Parent = room
		self.dummy = dummy
		self:_placeDummy()
		self:setAppearance(appearance)
		local anim = Catalog.Animations.PreviewIdle
		local hum = dummy:FindFirstChildOfClass("Humanoid")
		if anim ~= "" and hum then
			local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
			animator.Parent = hum
			local a = Instance.new("Animation")
			a.AnimationId = anim
			local track = (animator :: Animator):LoadAnimation(a)
			track.Looped = true
			track:Play(0.3)
			dummy:SetAttribute("TV_HasIdleTrack", true)
		end
	end

	-- lighting: save, then grade for the bay (restored in hide)
	self.saved = {
		Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness,
		ClockTime = Lighting.ClockTime, ExposureCompensation = Lighting.ExposureCompensation,
		EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale, EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
		FogEnd = Lighting.FogEnd,
	}
	Lighting.Ambient = Color3.fromHex("1A1E24")
	Lighting.OutdoorAmbient = Color3.fromHex("20252C")
	Lighting.Brightness = 0
	Lighting.ClockTime = 0
	Lighting.ExposureCompensation = 0.25
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 1
	Lighting.FogEnd = 100000
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "TV_BayGrade"
	cc.Contrast = 0.08
	cc.Saturation = -0.05
	cc.TintColor = Color3.fromHex("F4F7FF")
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "TV_BayBloom"
	bloom.Intensity = 0.6
	bloom.Size = 22
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "TV_BayDOF"
	dof.FarIntensity = 0.35
	dof.FocusDistance = 10
	dof.InFocusRadius = 6
	dof.NearIntensity = 0
	dof.Parent = Lighting
	self.effects = { cc, bloom, dof }

	local cam = workspace.CurrentCamera
	self.saved.CameraType = cam.CameraType
	self.saved.FieldOfView = cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 40
	self:focus("Full", true)

	table.insert(self.conns, RunService.RenderStepped:Connect(function(dt)
		self:_step(dt)
	end))
end

function PreviewStage._placeDummy(self: Stage)
	local dummy = self.dummy
	if not dummy then
		return
	end
	local root = dummy:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = dummy:FindFirstChildOfClass("Humanoid")
	local hip = if hum then hum.HipHeight else 2
	local rootH = if root then root.Size.Y / 2 else 1
	dummy:PivotTo(ORIGIN * CFrame.new(0, 0.32 + hip + rootH, 0) * CFrame.Angles(0, self.yaw, 0))
end

function PreviewStage.setAppearance(self: Stage, a: Appearance)
	self.appearance = Schema.clone(a)
	if self.dummy then
		SuitAssembler.apply(self.dummy, a)
	end
end

function PreviewStage.setHelmetPreview(self: Stage, on: boolean)
	if self.dummy then
		SuitAssembler.setHelmet(self.dummy, on)
	end
end

function PreviewStage.focus(self: Stage, name: string, instant: boolean?)
	local f = FOCUS[name] or FOCUS.Full
	self.focusName = name
	self.targetYaw = DUMMY_YAW + (FOCUS_YAW[name] or 0)
	self.userYaw = 0
	self.zoomScale = 1
	if instant then
		self.camFocus, self.camDist, self.camPitch = f[1], f[2], f[3]
		self.yaw = self.targetYaw
	end
end

function PreviewStage.rotate(self: Stage, deltaRadians: number)
	self.userYaw += deltaRadians
end

function PreviewStage.zoom(self: Stage, factor: number)
	self.zoomScale = math.clamp(self.zoomScale * factor, 0.45, 1.6)
end

function PreviewStage._step(self: Stage, dt: number)
	self.t += dt
	local f = FOCUS[self.focusName] or FOCUS.Full
	local k = 1 - math.exp(-dt * 6)
	self.camFocus = self.camFocus:Lerp(f[1], k)
	self.camDist += (f[2] * self.zoomScale - self.camDist) * k
	self.camPitch += (f[3] - self.camPitch) * k
	local goalYaw = self.targetYaw + self.userYaw
	self.yaw += (goalYaw - self.yaw) * (1 - math.exp(-dt * 8))
	self:_placeDummy()
	if self.dummy and not self.dummy:GetAttribute("TV_HasIdleTrack") then
		proceduralIdle(self.dummy, self.t)
	end
	-- camera: subtle handheld drift keeps the shot alive
	local drift = Vector3.new(math.sin(self.t * 0.31) * 0.05, math.sin(self.t * 0.23) * 0.04, 0)
	local focusWorld = ORIGIN.Position + self.camFocus
	-- the explorer faces +Z (yaw ~200deg), so the camera sits on the +Z side, slightly above
	local dir = CFrame.Angles(-self.camPitch, 0, 0)
	local camPos = focusWorld + dir:VectorToWorldSpace(Vector3.new(0, 0, self.camDist)) + drift
	local cam = workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(camPos, focusWorld)
	local dof = self.effects[3]
	if dof and dof:IsA("DepthOfFieldEffect") then
		dof.FocusDistance = self.camDist
	end
	-- ambient motion
	for inst, phase in self.animated do
		if inst:IsA("BasePart") then
			if inst.Name == "ServiceArm" then
				inst.CFrame = ORIGIN * CFrame.new(0, 9.5, 0) * CFrame.Angles(0, self.t * 0.12, 0) * CFrame.new(0, 0, 2.5)
			elseif inst.Name == "PlatformRing" then
				inst.Transparency = 0.3 + 0.15 * (0.5 + 0.5 * math.sin(self.t * 1.3))
			else
				inst.Transparency = if math.sin(self.t * 0.9 + phase * 3.1) > 0.85 then 0.7 else 0
			end
		end
	end
end

function PreviewStage.dummyModel(self: Stage): Model?
	return self.dummy
end

function PreviewStage.hide(self: Stage)
	for _, c in self.conns do
		c:Disconnect()
	end
	self.conns = {}
	for _, e in self.effects do
		e:Destroy()
	end
	self.effects = {}
	if self.room then
		self.room:Destroy()
		self.room = nil
	end
	self.dummy = nil
	if next(self.saved) then
		for k, v in self.saved do
			if k == "CameraType" then
				workspace.CurrentCamera.CameraType = v
			elseif k == "FieldOfView" then
				workspace.CurrentCamera.FieldOfView = v
			else
				(Lighting :: any)[k] = v
			end
		end
		self.saved = {}
	end
end

return PreviewStage
