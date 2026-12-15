--!strict
-- Region-level restoration visuals: the atmosphere and colour grade follow the restoration stage of the
-- region the player stands in. Chunk-level visuals (grass and flowers appearing) live in RubbishRenderer.
--
-- Art hook for Astra: any instance under Planet_<ID>.Restoration tagged with attributes
--   Region = "<regionId>", MinStage = <0..5>
-- is shown (Transparency restored / Enabled) only once that region reaches MinStage. Use it for trees,
-- clear-water surfaces, wildlife spawners, waterfalls. Instances with MaxStage hide after that stage
-- (e.g. polluted water surface). Instances with attribute Milestone = <count> appear once the planet's
-- validated cleaned count reaches it (planet-wide changes: rivers, skies, wildlife, aurora).
-- See docs/ASSET_CONTRACTS.md, RESTORATION section.
--
-- Cleaning milestones (Config/Milestones `env`) also raise the whole planet's look: the region stage is
-- never shown dirtier than the planet-wide level allows, and ambient life (butterflies, birds) appears.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local SphereGrid = require(Shared.Logic.SphereGrid)
local RubbishField = require(Shared.Logic.RubbishField)

local Controllers = script.Parent
local State = require(Controllers.State)
local Renderer = require(Controllers.RubbishRenderer)

local Restoration = {}

-- stage -> look. Polluted = hazy, desaturated, brown; restored = clear, saturated, blue sky.
local LOOKS = {
	[0] = { density = 0.42, haze = 2.4, color = Color3.fromRGB(170, 150, 110), sat = -0.4, contrast = -0.05 },
	[1] = { density = 0.36, haze = 1.8, color = Color3.fromRGB(180, 170, 140), sat = -0.25, contrast = 0 },
	[2] = { density = 0.32, haze = 1.2, color = Color3.fromRGB(190, 195, 190), sat = -0.1, contrast = 0.02 },
	[3] = { density = 0.3, haze = 0.6, color = Color3.fromRGB(199, 215, 230), sat = 0.05, contrast = 0.05 },
	[4] = { density = 0.28, haze = 0.3, color = Color3.fromRGB(199, 225, 245), sat = 0.12, contrast = 0.06 },
	[5] = { density = 0.26, haze = 0, color = Color3.fromRGB(190, 225, 255), sat = 0.18, contrast = 0.08 },
}

local currentStage = -1
-- planet-wide env level (0..8, Milestones.EnvOrder) -> minimum stage look everywhere
local ENV_MIN_STAGE = { [0] = 0, 0, 1, 1, 2, 4, 4, 4, 5 }

local life: ParticleEmitter? = nil
local lifeAnchor: Part? = nil
local function ambientLife(level: number, reduced: boolean)
	if not lifeAnchor then
		local a = Instance.new("Part")
		a.Name = "AmbientLife"
		a.Anchored, a.CanCollide, a.CanQuery, a.Transparency = true, false, false, 1
		a.Size = Vector3.new(60, 1, 60)
		a.Parent = Workspace
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- placeholder until AUD/VFX art lands
		e.Lifetime = NumberRange.new(4, 7)
		e.Speed = NumberRange.new(1, 3)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Size = NumberSequence.new(0.5)
		e.Color = ColorSequence.new(Color3.fromRGB(255, 235, 59), Color3.fromRGB(240, 98, 146))
		e.LightEmission = 0.2
		e.Parent = a
		lifeAnchor, life = a, e
	end
	local rate = if reduced then 0 elseif level >= 6 then 14 elseif level >= 3 then 8 elseif level >= 1 then 4 else 0;
	(life :: ParticleEmitter).Rate = rate
end

local function applyLook(stage: number, reduced: boolean)
	if stage == currentStage then
		return
	end
	currentStage = stage
	local look = LOOKS[stage]
	local info = TweenInfo.new(if reduced then 0 else 2.5, Enum.EasingStyle.Sine)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		TweenService:Create(atmosphere, info, { Density = look.density, Haze = look.haze, Color = look.color }):Play()
	end
	local cc = Lighting:FindFirstChild("RestorationGrade") :: ColorCorrectionEffect?
	if cc then
		TweenService:Create(cc, info, { Saturation = look.sat, Contrast = look.contrast }):Play()
	end
end

local function applyArtHooks(view: any)
	local planetModel = Workspace:FindFirstChild("Planet_" .. view.planet)
	local folder = planetModel and planetModel:FindFirstChild("Restoration")
	if not folder then
		return
	end
	for _, inst in folder:GetDescendants() do
		local region = inst:GetAttribute("Region")
		if type(region) ~= "string" and type(inst:GetAttribute("Milestone")) == "number" then
			region = "*"
		end
		if region == "*" or (type(region) == "string" and view.regions[region]) then
			local stage = if region == "*" then 5 else view.regions[region].stage
			local minStage = (inst:GetAttribute("MinStage") or 0) :: number
			local maxStage = (inst:GetAttribute("MaxStage") or 5) :: number
			local visible = stage >= minStage and stage <= maxStage
			local needed = inst:GetAttribute("Milestone")
			if type(needed) == "number" then
				visible = visible and view.cleaned >= needed
			end
			if inst:IsA("BasePart") then
				local base = (inst:GetAttribute("BaseTransparency") or 0) :: number
				inst.Transparency = if visible then base else 1
			elseif inst:IsA("ParticleEmitter") or inst:IsA("Light") or inst:IsA("Beam") then
				inst.Enabled = visible
			end
		end
	end
end

function Restoration.start()
	State.Changed:Connect(function(view, previous)
		local changed = previous == nil or previous.envLevel ~= view.envLevel
		if previous and not changed then
			for id, r in view.regions do
				if not previous.regions[id] or previous.regions[id].stage ~= r.stage then
					changed = true
				end
			end
		end
		if changed then
			applyArtHooks(view)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local view = State.view
			local planet, field = Renderer.planet()
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if view and planet and field and root then
				local d = (root.Position - Vector3.new(planet.center.x, planet.center.y, planet.center.z)).Unit
				local rid = RubbishField.regionIdOfChunk(field, SphereGrid.dirToChunk(planet.gridSize, { x = d.X, y = d.Y, z = d.Z }))
				local r = view.regions[rid]
				if r then
					applyLook(math.max(r.stage, ENV_MIN_STAGE[view.envLevel] or 0), view.settings.reducedMotion)
				end
				ambientLife(view.envLevel, view.settings.reducedMotion)
				local anchor = lifeAnchor
				if anchor then
					anchor.CFrame = root.CFrame * CFrame.new(0, 6, 0)
				end
			end
		end
	end)
end

return Restoration
