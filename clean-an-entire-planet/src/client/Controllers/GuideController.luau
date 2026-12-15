--!strict
-- "Always know where to go": one world-space waypoint chosen from the current mission and storage state,
-- plus a highlight on the nearest rubbish during the first mission.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Missions = require(Shared.Config.Missions)

local Controllers = script.Parent
local State = require(Controllers.State)
local Renderer = require(Controllers.RubbishRenderer)

local Guide = {}

local marker: BillboardGui
local markerText: TextLabel
local anchor: Part
local highlight: Highlight

local function gameplayFolder(): Instance?
	local view = State.view
	local planetModel = if view then Workspace:FindFirstChild("Planet_" .. view.planet) else nil
	return planetModel and planetModel:FindFirstChild("Gameplay")
end

local function nearestRecycler(from: Vector3): BasePart?
	local folder = gameplayFolder()
	if not folder then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, m in folder:GetChildren() do
		local pp = if m:IsA("Model") then m.PrimaryPart else nil
		if pp and string.sub(m.Name, 1, 15) == "RecycleStation_" then
			local d = (pp.Position - from).Magnitude
			if d < bestD then
				best, bestD = pp, d
			end
		end
	end
	return best
end

local function target(root: BasePart): (Vector3?, string)
	local view = State.view
	if not view then
		return nil, ""
	end
	if view.inventoryCount >= view.capacity then
		local r = nearestRecycler(root.Position)
		return r and r.Position, "RECYCLE"
	end
	local m = Missions.Story[view.mission.index]
	if not m then
		return nil, ""
	end
	if m.hint == "recycler" and view.inventoryCount > 0 then
		local r = nearestRecycler(root.Position)
		return r and r.Position, "RECYCLE"
	elseif m.hint == "shop" then
		local folder = gameplayFolder()
		local shop = folder and folder:FindFirstChild("UpgradeStation") :: Model?
		return shop and shop.PrimaryPart and shop.PrimaryPart.Position, "UPGRADE"
	end
	return nil, ""
end

function Guide.start()
	anchor = Instance.new("Part")
	anchor.Name = "GuideAnchor"
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.Transparency = true, false, false, 1
	anchor.Size = Vector3.one
	anchor.Parent = Workspace
	marker = Instance.new("BillboardGui")
	marker.AlwaysOnTop = true
	marker.Size = UDim2.fromOffset(140, 44)
	marker.StudsOffset = Vector3.new(0, 14, 0)
	marker.Adornee = anchor
	marker.Enabled = false
	marker.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	markerText = Instance.new("TextLabel")
	markerText.Size = UDim2.fromScale(1, 1)
	markerText.BackgroundColor3 = Color3.fromRGB(255, 202, 40)
	markerText.TextColor3 = Color3.fromRGB(14, 32, 38)
	markerText.Font = Enum.Font.BuilderSansExtraBold
	markerText.TextScaled = true
	markerText.Parent = marker
	Instance.new("UICorner", markerText).CornerRadius = UDim.new(0, 12)
	highlight = Instance.new("Highlight")
	highlight.FillColor = Color3.fromRGB(255, 202, 40)
	highlight.FillTransparency = 0.4
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.Parent = Workspace

	task.spawn(function()
		while true do
			task.wait(0.3)
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and State.view then
				local pos, text = target(root)
				if pos then
					anchor.Position = pos
					markerText.Text = string.format("%s  %dm", text, math.floor((pos - root.Position).Magnitude / 3.5))
					marker.Enabled = true
				else
					marker.Enabled = false
				end
				-- first mission: glow the nearest piece of rubbish
				local m = Missions.Story[State.view.mission.index]
				local adornee = nil
				if m and m.id == "M01" and Renderer.isReady() then
					local near = Renderer.itemsNear(root.Position, 40)
					table.sort(near, function(a: any, b: any)
						return a.dist < b.dist
					end)
					adornee = near[1] and near[1].part
				end
				highlight.Adornee = adornee
			end
		end
	end)
end

return Guide
