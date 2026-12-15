--!strict
-- Builds (or adopts) the planet, recycling stations and upgrade station.
-- If an art pass has placed a model named "Planet_EDEN" in Workspace (TINYVERSE port / Astra), it is used
-- as-is and only missing gameplay anchors are created. Otherwise a clearly-placeholder greybox is built so
-- the gameplay loop is testable before art lands. Contract: docs/ASSET_CONTRACTS.md.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Planets = require(Shared.Config.Planets)

local WorldService = {}

export type Station = { id: string, region: string, position: Vector3 }
WorldService.Stations = {} :: { Station }

local function v3(t: { x: number, y: number, z: number }): Vector3
	return Vector3.new(t.x, t.y, t.z)
end

-- CFrame on the sphere surface at direction d, with Y axis = surface normal
function WorldService.surfaceCFrame(planet: any, d: Vector3, lift: number): CFrame
	local up = d.Unit
	local ref = if math.abs(up.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local right = ref:Cross(up).Unit
	local back = right:Cross(up).Unit
	local pos = v3(planet.center) + up * (planet.radius + lift)
	return CFrame.fromMatrix(pos, right, up, back)
end

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function buildRecycler(planet: any, def: any, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "RecycleStation_" .. def.id
	local base = WorldService.surfaceCFrame(planet, v3(def.dir), 0)
	local pad = part({
		Name = "Pad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 22, 22),
		CFrame = base * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(46, 204, 113),
		Material = Enum.Material.SmoothPlastic, Parent = model,
	})
	pad:SetAttribute("StationId", def.id)
	part({ Name = "Hopper", Size = Vector3.new(8, 9, 8), CFrame = base * CFrame.new(0, 4.8, -6),
		Color = Color3.fromRGB(38, 70, 83), Material = Enum.Material.Metal, Parent = model })
	part({ Name = "Conveyor", Size = Vector3.new(4, 1, 14), CFrame = base * CFrame.new(0, 1, 4),
		Color = Color3.fromRGB(40, 40, 40), Material = Enum.Material.DiamondPlate, Parent = model })
	local sign = part({ Name = "Sign", Size = Vector3.new(10, 3, 0.5), CFrame = base * CFrame.new(0, 11, -6),
		Color = Color3.fromRGB(46, 204, 113), Material = Enum.Material.Neon, Parent = model })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "RECYCLE"
	label.TextScaled = true
	label.Font = Enum.Font.BuilderSansExtraBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = gui
	model.PrimaryPart = pad
	model:SetAttribute("Placeholder", true)
	model.Parent = parent
	return model
end

local function buildUpgradeStation(planet: any, parent: Instance)
	local base = WorldService.surfaceCFrame(planet, Vector3.new(-0.06, 1, 0.04), 0)
	local model = Instance.new("Model")
	model.Name = "UpgradeStation"
	local kiosk = part({ Name = "Kiosk", Size = Vector3.new(10, 7, 4), CFrame = base * CFrame.new(0, 3.5, 0),
		Color = Color3.fromRGB(33, 150, 243), Material = Enum.Material.SmoothPlastic, Parent = model })
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenShop"
	prompt.ActionText = "Upgrade Equipment"
	prompt.ObjectText = "Upgrade Station"
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = kiosk
	model.PrimaryPart = kiosk
	model:SetAttribute("Placeholder", true)
	model.Parent = parent
end

local function setupLighting()
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local a = Instance.new("Atmosphere")
		a.Density = 0.38
		a.Haze = 2.2
		a.Color = Color3.fromRGB(170, 160, 130)
		a.Decay = Color3.fromRGB(110, 100, 80)
		a.Parent = Lighting
	end
	if not Lighting:FindFirstChild("RestorationGrade") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "RestorationGrade"
		cc.Saturation = -0.35
		cc.Parent = Lighting
	end
	Lighting.ClockTime = 14
end

function WorldService.start()
	local planet = Planets.ById[Planets.Default]
	local root = Workspace:FindFirstChild("Planet_" .. planet.id)
	if not root then
		local model = Instance.new("Model")
		model.Name = "Planet_" .. planet.id
		model:SetAttribute("Placeholder", true)
		part({
			Name = "Surface", Shape = Enum.PartType.Ball, Size = Vector3.one * planet.radius * 2,
			Position = v3(planet.center), Color = Color3.fromRGB(110, 98, 72), Material = Enum.Material.Ground,
			Parent = model,
		})
		model.Parent = Workspace
		root = model
	end
	local gameplay = (root :: Instance):FindFirstChild("Gameplay") or Instance.new("Folder")
	gameplay.Name = "Gameplay"
	gameplay.Parent = root

	for _, def in planet.recycleStations do
		local existing = gameplay:FindFirstChild("RecycleStation_" .. def.id) :: Model?
		local model = existing or buildRecycler(planet, def, gameplay)
		local pad = (model :: Model).PrimaryPart or (model :: Model):FindFirstChildWhichIsA("BasePart")
		assert(pad, "RecycleStation needs a PrimaryPart: " .. def.id)
		table.insert(WorldService.Stations, { id = def.id, region = def.region, position = (pad :: BasePart).Position })
	end
	if not gameplay:FindFirstChild("UpgradeStation") then
		buildUpgradeStation(planet, gameplay)
	end
	if not Workspace:FindFirstChildOfClass("SpawnLocation") then
		local spawnCf = WorldService.surfaceCFrame(planet, v3(planet.spawnDir), 0.5)
		local spawn = Instance.new("SpawnLocation")
		spawn.Size = Vector3.new(12, 1, 12)
		spawn.CFrame = spawnCf * CFrame.new(0, 0, 14)
		spawn.Anchored = true
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Transparency = 0.4
		spawn.Color = Color3.fromRGB(255, 213, 79)
		spawn.Parent = Workspace
	end
	setupLighting()
end

function WorldService.nearestStation(pos: Vector3): (Station?, number)
	local best, bestD = nil, math.huge
	for _, s in WorldService.Stations do
		local d = (s.position - pos).Magnitude
		if d < bestD then
			best, bestD = s, d
		end
	end
	return best, bestD
end

return WorldService
