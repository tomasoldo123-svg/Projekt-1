--!strict
-- Physical Suit Station: equipment locker with helmet storage, suit display mannequin frame,
-- digital terminal, integrated lighting, animated mechanical doors and a preparation
-- platform. Interacting opens the same outfitting interface as onboarding.
--
-- Placement belongs to the base-building system:
--   local SuitStation = require(ServerScriptService.TinyverseSuit.SuitStation)
--   local model = SuitStation.build(cframe)   -- cframe = floor centre, facing the user
--   model.Parent = playerBase
-- Or tag any placeholder Model/BasePart with "TV_SuitStationSpot" and call SuitStation.autoPlace().
-- The model is built from Parts (no external assets) so it is safe to drop in today; swap the
-- visuals for a Blender-made model later without changing the prompt contract
-- (ProximityPrompt with attribute TV_SuitStation = true).

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local SuitStation = {}

local STEEL = Color3.fromHex("3B4148")
local DARK = Color3.fromHex("1A1E23")
local TRIM = Color3.fromHex("6A737D")
local AMBER = Color3.fromHex("F2A53A")
local CYAN = Color3.fromHex("4FD1E0")

local function p(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, extra: { [string]: any }?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material or Enum.Material.Metal
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in extra or {} do
		(part :: any)[k] = v
	end
	part.Parent = model
	return part
end

function SuitStation.build(origin: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "SuitStation"
	-- origin = floor centre; local -Z faces the user
	local o = origin

	-- preparation platform
	p(m, "Platform", Vector3.new(7, 0.4, 5), o * CFrame.new(0, 0.2, 0), DARK, Enum.Material.DiamondPlate)
	p(m, "PlatformTrim", Vector3.new(7.1, 0.08, 0.12), o * CFrame.new(0, 0.42, -2.45), AMBER, Enum.Material.Neon, { CanCollide = false })

	-- locker housing (back wall + sides + roof)
	p(m, "Back", Vector3.new(7, 9, 0.4), o * CFrame.new(0, 4.9, 2.3), STEEL)
	p(m, "SideL", Vector3.new(0.4, 9, 4.6), o * CFrame.new(-3.3, 4.9, 0.2), STEEL)
	p(m, "SideR", Vector3.new(0.4, 9, 4.6), o * CFrame.new(3.3, 4.9, 0.2), STEEL)
	p(m, "Roof", Vector3.new(7, 0.5, 4.8), o * CFrame.new(0, 9.6, 0.1), STEEL)
	local strip = p(m, "LightStrip", Vector3.new(5.6, 0.1, 0.3), o * CFrame.new(0, 9.32, -1.2), Color3.fromHex("E6F0FF"), Enum.Material.Neon,
		{ CanCollide = false })
	local sl = Instance.new("SurfaceLight")
	sl.Face = Enum.NormalId.Bottom
	sl.Brightness = 1.5
	sl.Range = 12
	sl.Angle = 110
	sl.Parent = strip

	-- suit display frame (mannequin rails) and helmet shelf
	p(m, "DisplayRail", Vector3.new(0.18, 6.4, 0.18), o * CFrame.new(-0.9, 4.0, 1.9), TRIM)
	p(m, "DisplayRail2", Vector3.new(0.18, 6.4, 0.18), o * CFrame.new(0.9, 4.0, 1.9), TRIM)
	p(m, "DisplayBar", Vector3.new(2.6, 0.18, 0.18), o * CFrame.new(0, 6.9, 1.9), TRIM)
	p(m, "HelmetShelf", Vector3.new(2.2, 0.15, 1.2), o * CFrame.new(-2.1, 7.6, 1.5), TRIM)
	p(m, "HelmetDome", Vector3.new(1.4, 1.4, 1.4), o * CFrame.new(-2.1, 8.4, 1.5), Color3.fromHex("C7D3DA"), Enum.Material.Glass,
		{ Shape = Enum.PartType.Ball, Transparency = 0.6, CanCollide = false })

	-- terminal on the right
	p(m, "TerminalPost", Vector3.new(0.5, 3.6, 0.5), o * CFrame.new(2.4, 2.2, -1.3), STEEL)
	local screen = p(m, "TerminalScreen", Vector3.new(1.6, 1.1, 0.12), o * CFrame.new(2.4, 4.2, -1.45) * CFrame.Angles(math.rad(-20), math.rad(-15), 0),
		Color3.fromHex("07141A"), Enum.Material.SmoothPlastic)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(320, 220)
	sg.LightInfluence = 0
	sg.Brightness = 1.4
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "SUIT STATION\n<font size=\"16\" color=\"#9FC7CE\">Equipment configuration</font>"
	t.RichText = true
	t.TextColor3 = CYAN
	t.TextSize = 30
	t.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	t.Parent = sg
	sg.Parent = screen

	-- animated mechanical doors
	local doorL = p(m, "DoorL", Vector3.new(3.2, 8.2, 0.25), o * CFrame.new(-1.6, 4.7, -2.15), Color3.fromHex("2C3238"))
	local doorR = p(m, "DoorR", Vector3.new(3.2, 8.2, 0.25), o * CFrame.new(1.6, 4.7, -2.15), Color3.fromHex("2C3238"))
	p(m, "DoorLedL", Vector3.new(0.08, 6, 0.05), doorL.CFrame * CFrame.new(1.5, 0, -0.14), AMBER, Enum.Material.Neon, { CanCollide = false })
	p(m, "DoorLedR", Vector3.new(0.08, 6, 0.05), doorR.CFrame * CFrame.new(-1.5, 0, -0.14), AMBER, Enum.Material.Neon, { CanCollide = false })
	for _, d in { doorL, doorR } do
		for k = 0, 3 do
			local led = m:FindFirstChild(d.Name == "DoorL" and "DoorLedL" or "DoorLedR")
			local panel = p(m, d.Name .. "Rib" .. k, Vector3.new(2.6, 0.08, 0.06), d.CFrame * CFrame.new(0, -2.5 + k * 1.7, -0.15), TRIM)
			local w = Instance.new("WeldConstraint")
			w.Part0 = d
			w.Part1 = panel
			w.Parent = panel
			panel.Anchored = false
			if led and led:IsA("BasePart") and k == 0 then
				local w2 = Instance.new("WeldConstraint")
				w2.Part0 = d
				w2.Part1 = led
				w2.Parent = led
				led.Anchored = false
			end
		end
	end

	-- interaction
	local promptPart = p(m, "PromptAnchor", Vector3.new(1, 1, 1), o * CFrame.new(0, 3, -2.6), DARK, nil,
		{ Transparency = 1, CanCollide = false, CanQuery = false })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Customize suit"
	prompt.ObjectText = "Suit Station"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("TV_SuitStation", true)
	prompt.Parent = promptPart

	local closedL, closedR = doorL.CFrame, doorR.CFrame
	local open = false
	local busy = 0
	local function setDoors(state: boolean)
		if open == state then
			return
		end
		open = state
		local info = TweenInfo.new(0.9, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
		local dx = if state then 2.9 else 0
		TweenService:Create(doorL, info, { CFrame = closedL * CFrame.new(-dx, 0, 0.0) }):Play()
		TweenService:Create(doorR, info, { CFrame = closedR * CFrame.new(dx, 0, 0.0) }):Play()
	end
	prompt.PromptShown:Connect(function()
		busy += 1
		setDoors(true)
	end)
	prompt.PromptHidden:Connect(function()
		busy = math.max(0, busy - 1)
		task.delay(1.5, function()
			if busy == 0 then
				setDoors(false)
			end
		end)
	end)
	prompt.Triggered:Connect(function(player: Player)
		-- clean the suit (environment build-up) when it is serviced
		local c = player.Character
		if c then
			c:SetAttribute("TV_Environment", nil)
		end
	end)
	m.PrimaryPart = m:FindFirstChild("Platform") :: BasePart
	CollectionService:AddTag(m, "TV_SuitStation")
	return m
end

-- Builds a station at every Model/BasePart tagged "TV_SuitStationSpot".
function SuitStation.autoPlace()
	local function place(spot: Instance)
		local cf: CFrame? = nil
		if spot:IsA("BasePart") then
			cf = spot.CFrame * CFrame.new(0, -spot.Size.Y / 2, 0)
		elseif spot:IsA("Model") then
			cf = spot:GetPivot()
		end
		if cf and not spot:FindFirstChild("SuitStation") then
			local m = SuitStation.build(cf)
			m.Parent = spot
		end
	end
	for _, s in CollectionService:GetTagged("TV_SuitStationSpot") do
		place(s)
	end
	CollectionService:GetInstanceAddedSignal("TV_SuitStationSpot"):Connect(place)
end

return SuitStation
