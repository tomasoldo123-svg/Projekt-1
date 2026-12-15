--!strict
-- Functional HUD built in code so the loop is playable before the art pass. Layout and tokens follow the
-- Claude Design concept (docs/VISUAL_DESIGN_BIBLE.md); Astra replaces visuals while keeping element names.
-- Element names are an API: docs/API_CONTRACTS.md (HUD section).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Equipment = require(Shared.Config.Equipment)
local Planets = require(Shared.Config.Planets)
local Missions = require(Shared.Config.Missions)
local Economy = require(Shared.Config.Economy)
local SphereGrid = require(Shared.Logic.SphereGrid)
local RubbishField = require(Shared.Logic.RubbishField)
local Remotes = require(Shared.Net.Remotes)

local Controllers = script.Parent
local State = require(Controllers.State)
local Renderer = require(Controllers.RubbishRenderer)
local Collector = require(Controllers.CollectorController)

local HUD = {}

-- Design tokens (mirror of docs/VISUAL_DESIGN_BIBLE.md)
local T = {
	ink = Color3.fromRGB(14, 32, 38),
	panel = Color3.fromRGB(16, 38, 46),
	panelLine = Color3.fromRGB(64, 120, 120),
	text = Color3.fromRGB(240, 250, 245),
	muted = Color3.fromRGB(160, 190, 185),
	eco = Color3.fromRGB(46, 204, 113),
	ecoDark = Color3.fromRGB(28, 140, 80),
	sun = Color3.fromRGB(255, 202, 40),
	warn = Color3.fromRGB(255, 112, 67),
	sky = Color3.fromRGB(79, 195, 247),
	fontBold = Enum.Font.BuilderSansExtraBold,
	font = Enum.Font.BuilderSansMedium,
}

local function make(class: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = inst
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(r: number)
	return make("UICorner", { CornerRadius = UDim.new(0, r) })
end
local function stroke(c: Color3, th: number)
	return make("UIStroke", { Color = c, Thickness = th, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
local function label(props: { [string]: any })
	props.BackgroundTransparency = 1
	props.TextColor3 = props.TextColor3 or T.text
	props.Font = props.Font or T.fontBold
	props.TextScaled = props.TextScaled ~= false
	local max = props.MaxSize or 28
	props.MaxSize = nil
	return make("TextLabel", props, { make("UITextSizeConstraint", { MaxTextSize = max, MinTextSize = 10 }) })
end
local function bar(name: string, parent: Instance, pos: UDim2, size: UDim2, color: Color3)
	local back = make("Frame", { Name = name, Position = pos, Size = size, BackgroundColor3 = T.ink, Parent = parent },
		{ corner(8), stroke(T.panelLine, 1) })
	make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, Parent = back }, { corner(8) })
	return back
end
local function setBar(b: Frame, frac: number)
	local fill = b:FindFirstChild("Fill") :: Frame
	TweenService:Create(fill, TweenInfo.new(0.25), { Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1) }):Play()
end
local function fmt(n: number): string
	if n >= 1e6 then
		return string.format("%.2fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local gui: ScreenGui
local counterTarget: any
local refs: { [string]: any } = {}
local shopOpen = false

local function regionAtPlayer(): any
	local planet, field = Renderer.planet()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not planet or not field or not root then
		return nil
	end
	local d = (root.Position - Vector3.new(planet.center.x, planet.center.y, planet.center.z)).Unit
	local chunk = SphereGrid.dirToChunk(planet.gridSize, { x = d.X, y = d.Y, z = d.Z })
	local rid = RubbishField.regionIdOfChunk(field, chunk)
	for _, r in planet.regions do
		if r.id == rid then
			return r
		end
	end
	return nil
end

-- Toasts ------------------------------------------------------------------------------------------
local function toast(text: string, color: Color3?)
	local holder = refs.Toasts
	local t = make("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = T.panel, BackgroundTransparency = 0.05,
		Parent = holder }, { corner(12), stroke(color or T.eco, 2) })
	label({ Text = text, Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(10, 5), Parent = t, MaxSize = 22 })
	task.delay(3.2, function()
		TweenService:Create(t, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		task.wait(0.3)
		t:Destroy()
	end)
end
HUD.toast = toast

-- Shop ----------------------------------------------------------------------------------------------
local function shopRow(parent: Instance, kind: string, item: any, view: any, order: number)
	local owned = if kind == "Tool" then view.tools[item.id] else view.storage[item.id]
	local equipped = (kind == "Tool" and view.equippedTool == item.id) or (kind == "Storage" and view.equippedStorage == item.id)
	local row = make("Frame", { Name = item.id, LayoutOrder = order, Size = UDim2.new(1, -8, 0, 74), BackgroundColor3 = T.ink,
		Parent = parent }, { corner(12), stroke(if equipped then T.eco else T.panelLine, if equipped then 2 else 1) })
	label({ Text = item.name, Size = UDim2.new(0.62, -12, 0, 26), Position = UDim2.fromOffset(12, 8),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = row, MaxSize = 22 })
	local stats = if kind == "Tool"
		then string.format("Reach %d  •  %s/s  •  %s", item.radius, tostring(item.rate), if item.maxWeightClass >= 3 then "Heavy items" elseif item.maxWeightClass == 2 then "Medium items" else "Light items")
		else string.format("Holds %d items", item.capacity)
	label({ Text = stats, Font = T.font, TextColor3 = T.muted, Size = UDim2.new(0.62, -12, 0, 22),
		Position = UDim2.fromOffset(12, 40), TextXAlignment = Enum.TextXAlignment.Left, Parent = row, MaxSize = 18 })
	local text, color, enabled = "", T.eco, true
	if equipped then
		text, color, enabled = "EQUIPPED", T.ecoDark, false
	elseif owned then
		text, color = "EQUIP", T.sky
	elseif view.credits >= item.cost then
		text = "BUY  " .. fmt(item.cost)
	else
		text, color, enabled = fmt(item.cost), T.panelLine, false
	end
	local btn = make("TextButton", { Name = "Action", Text = "", AutoButtonColor = enabled, BackgroundColor3 = color,
		Size = UDim2.new(0.34, 0, 0, 48), Position = UDim2.new(0.64, 0, 0.5, -24), Parent = row }, { corner(12) })
	label({ Text = text, Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6), Parent = btn, MaxSize = 22 })
	btn.Activated:Connect(function()
		if equipped then
			return
		elseif owned then
			Remotes.get("Equip"):FireServer(kind, item.id)
		elseif view.credits >= item.cost then
			Remotes.get("Buy"):FireServer(kind, item.id)
		end
	end)
end

local function renderShop()
	local list = refs.ShopList
	for _, c in list:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local view = State.view
	if not view then
		return
	end
	local order = 0
	-- show owned + the next locked tier, so the goal is visible without a wall of items
	for _, pair in { { "Tool", Equipment.Tools, view.tools }, { "Storage", Equipment.Storage, view.storage } } do
		local kind, items, owned = pair[1], pair[2], pair[3]
		order += 1
		label({ Text = if kind == "Tool" then "CLEANING TOOLS" else "STORAGE", LayoutOrder = order, TextColor3 = T.sun,
			Size = UDim2.new(1, -8, 0, 26), TextXAlignment = Enum.TextXAlignment.Left, Parent = list, MaxSize = 20 })
		local shownLocked = false
		for _, item in items do
			if item.released and (owned[item.id] or not shownLocked) then
				if not owned[item.id] then
					shownLocked = true
				end
				order += 1
				shopRow(list, kind, item, view, order)
			end
		end
	end
end

local function setShop(open: boolean)
	shopOpen = open
	refs.Shop.Visible = open
	if open then
		renderShop()
	end
end
HUD.setShop = setShop

-- Build -------------------------------------------------------------------------------------------------
local function build()
	gui = make("ScreenGui", { Name = "HUD", ResetOnSpawn = false, IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	local scale = make("UIScale", { Parent = gui })
	local function rescale()
		local cam = workspace.CurrentCamera
		local short = if cam then math.min(cam.ViewportSize.X, cam.ViewportSize.Y) else 720
		scale.Scale = math.clamp(short / 760, 0.62, 1.15)
	end
	rescale()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end

	-- Credits
	local credits = make("Frame", { Name = "Credits", Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(210, 52),
		BackgroundColor3 = T.panel, Parent = gui }, { corner(26), stroke(T.eco, 2) })
	make("Frame", { Name = "Coin", Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = T.eco,
		Parent = credits }, { corner(18) })
	refs.CreditsText = label({ Name = "Amount", Text = "0", Size = UDim2.new(1, -60, 1, -14), Position = UDim2.fromOffset(52, 7),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = credits })

	-- THE COUNTER: the game's identity. Always visible, top centre.
	local counter = make("Frame", { Name = "TrashCounter", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(540, 132), BackgroundColor3 = T.panel, BackgroundTransparency = 0.04, Parent = gui },
		{ corner(20), stroke(T.eco, 2.5) })
	label({ Name = "Caption", Text = "TRASH CLEANED", TextColor3 = T.eco, Size = UDim2.new(1, -24, 0, 18),
		Position = UDim2.fromOffset(12, 8), Parent = counter, MaxSize = 16 })
	refs.CounterText = label({ Name = "Count", Text = "0 / 1,000,000", RichText = true, Size = UDim2.new(1, -24, 0, 44),
		Position = UDim2.fromOffset(12, 26), Parent = counter, MaxSize = 42 })
	refs.CounterBar = bar("Progress", counter, UDim2.fromOffset(16, 74), UDim2.new(1, -110, 0, 16), T.eco)
	refs.PlanetPct = label({ Name = "PlanetPct", Text = "0.00%", TextColor3 = T.eco, Size = UDim2.fromOffset(84, 20),
		Position = UDim2.new(1, -92, 0, 72), TextXAlignment = Enum.TextXAlignment.Right, Parent = counter, MaxSize = 18 })
	refs.CounterStats = label({ Name = "Stats", Text = "", Font = T.font, TextColor3 = T.muted, RichText = true,
		Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 96), Parent = counter, MaxSize = 15, TextWrapped = true })
	refs.Counter = counter

	-- Cooperative / lifetime chips under the counter
	local chips = make("Frame", { Name = "CounterChips", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 148),
		Size = UDim2.fromOffset(540, 26), BackgroundTransparency = 1, Parent = gui }, {
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6),
			HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})
	local function chip(name: string, color: Color3)
		local c = make("Frame", { Name = name, Size = UDim2.fromOffset(176, 26), BackgroundColor3 = T.ink,
			BackgroundTransparency = 0.1, Parent = chips }, { corner(13), stroke(color, 1) })
		return label({ Name = "Text", Text = "", Font = T.font, Size = UDim2.new(1, -12, 1, -6), Position = UDim2.fromOffset(6, 3),
			Parent = c, MaxSize = 14 })
	end
	refs.LifetimeText = chip("Lifetime", T.sky)
	refs.TogetherText = chip("Together", T.sun)
	refs.CommunityText = chip("Community", T.eco)

	-- Region pill (smaller, under the chips)
	local planetCard = make("Frame", { Name = "Restoration", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 180),
		Size = UDim2.fromOffset(360, 44), BackgroundColor3 = T.panel, BackgroundTransparency = 0.15, Parent = gui },
		{ corner(14), stroke(T.panelLine, 1) })
	refs.RegionName = label({ Name = "Region", Text = "EDEN", Font = T.font, Size = UDim2.new(1, -100, 0, 18), Position = UDim2.fromOffset(12, 4),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = planetCard, MaxSize = 16 })
	refs.RegionPct = label({ Name = "RegionPct", Text = "0%", TextColor3 = T.eco, Size = UDim2.new(0, 80, 0, 18),
		Position = UDim2.new(1, -92, 0, 4), TextXAlignment = Enum.TextXAlignment.Right, Parent = planetCard, MaxSize = 16 })
	refs.RegionBar = bar("RegionBar", planetCard, UDim2.fromOffset(12, 26), UDim2.new(1, -24, 0, 8), T.eco)

	-- Mission
	local mission = make("Frame", { Name = "Mission", Position = UDim2.new(0, 16, 0, 86), Size = UDim2.fromOffset(270, 96),
		BackgroundColor3 = T.panel, BackgroundTransparency = 0.08, Parent = gui }, { corner(14), stroke(T.sun, 1.5) })
	label({ Text = "MISSION", TextColor3 = T.sun, Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(12, 8),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = mission, MaxSize = 14 })
	refs.MissionTitle = label({ Name = "Title", Text = "", Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(12, 26),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = mission, MaxSize = 22 })
	refs.MissionLine = label({ Name = "Line", Text = "", Font = T.font, TextColor3 = T.muted, TextWrapped = true,
		Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(12, 50), TextXAlignment = Enum.TextXAlignment.Left,
		Parent = mission, MaxSize = 15 })
	refs.MissionBar = bar("Progress", mission, UDim2.fromOffset(12, 76), UDim2.new(1, -24, 0, 10), T.sun)
	local skip = make("TextButton", { Name = "SkipTutorial", Text = "Skip tutorial", Font = T.font, TextSize = 13,
		TextColor3 = T.muted, BackgroundTransparency = 1, Position = UDim2.new(1, -96, 0, 6), Size = UDim2.fromOffset(88, 18),
		Parent = mission })
	skip.Activated:Connect(function()
		Remotes.get("SkipTutorial"):FireServer()
	end)
	refs.Skip = skip

	-- Storage
	local storage = make("Frame", { Name = "Storage", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(380, 58), BackgroundColor3 = T.panel, BackgroundTransparency = 0.05, Parent = gui },
		{ corner(16), stroke(T.panelLine, 1) })
	refs.StorageText = label({ Name = "Amount", Text = "0 / 25", Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 6),
		Parent = storage, MaxSize = 20 })
	refs.StorageBar = bar("Bar", storage, UDim2.fromOffset(12, 34), UDim2.new(1, -24, 0, 14), T.sky)
	refs.Burst = label({ Name = "Burst", Text = "", TextColor3 = T.eco, AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.fromOffset(160, 30), Parent = storage, MaxSize = 26 })
	refs.StorageFrame = storage

	-- Right column: upgrades, auto toggle
	local upgrades = make("TextButton", { Name = "UpgradesButton", Text = "", AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.5, -40), Size = UDim2.fromOffset(84, 84), BackgroundColor3 = T.eco, Parent = gui },
		{ corner(20), stroke(T.ecoDark, 3) })
	label({ Text = "UPGRADES", Size = UDim2.new(1, -10, 0, 24), Position = UDim2.new(0, 5, 1, -30), Parent = upgrades, MaxSize = 14 })
	label({ Text = "▲", Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 8), Parent = upgrades, MaxSize = 36 })
	upgrades.Activated:Connect(function()
		setShop(not shopOpen)
	end)
	local auto = make("TextButton", { Name = "AutoToggle", Text = "", AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.5, 56), Size = UDim2.fromOffset(84, 44), BackgroundColor3 = T.panel, Parent = gui },
		{ corner(14), stroke(T.panelLine, 1) })
	refs.AutoText = label({ Text = "AUTO OFF", Size = UDim2.new(1, -10, 1, -12), Position = UDim2.fromOffset(5, 6), Parent = auto, MaxSize = 16 })
	auto.Activated:Connect(function()
		local v = State.view
		if v then
			Remotes.get("SetSetting"):FireServer("autoCollect", not v.settings.autoCollect)
		end
	end)

	-- Touch collect button (hold)
	if UserInputService.TouchEnabled then
		local collect = make("TextButton", { Name = "CollectButton", Text = "", AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -28, 1, -150), Size = UDim2.fromOffset(112, 112), BackgroundColor3 = T.sun, Parent = gui },
			{ corner(56), stroke(Color3.new(1, 1, 1), 3) })
		label({ Text = "COLLECT", TextColor3 = T.ink, Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0, 10, 0.5, -15),
			Parent = collect, MaxSize = 20 })
		collect.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Touch then
				Collector.setHolding(true)
			end
		end)
		collect.InputEnded:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Touch then
				Collector.setHolding(false)
			end
		end)
	end

	-- Shop panel
	local shop = make("Frame", { Name = "Shop", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(520, 440), BackgroundColor3 = T.panel, Parent = gui }, { corner(20), stroke(T.eco, 2) })
	label({ Text = "UPGRADE STATION", Size = UDim2.new(1, -80, 0, 34), Position = UDim2.fromOffset(18, 12),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = shop, MaxSize = 28 })
	local close = make("TextButton", { Name = "Close", Text = "✕", Font = T.fontBold, TextSize = 24, TextColor3 = T.text,
		BackgroundColor3 = T.ink, Position = UDim2.new(1, -56, 0, 10), Size = UDim2.fromOffset(44, 44), Parent = shop }, { corner(22) })
	close.Activated:Connect(function()
		setShop(false)
	end)
	refs.ShopList = make("ScrollingFrame", { Name = "List", Position = UDim2.fromOffset(14, 60), Size = UDim2.new(1, -28, 1, -74),
		BackgroundTransparency = 1, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(), Parent = shop }, {
		make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	refs.Shop = shop

	-- Toast stack
	refs.Toasts = make("Frame", { Name = "Toasts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 232),
		Size = UDim2.fromOffset(420, 200), BackgroundTransparency = 1, Parent = gui }, {
		make("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})
end

-- Odometer: the counter rolls up to the validated value instead of jumping.
local shown = Instance.new("NumberValue")
local counterTotal = 1000000
local function renderCount()
	refs.CounterText.Text = string.format('<font color="#F0FAF5">%s</font> <font color="#A0BEB9" size="26">/ %s</font>',
		fmt(math.floor(shown.Value + 0.5)), fmt(counterTotal))
end
shown.Changed:Connect(function()
	if refs.CounterText then
		renderCount()
	end
end)
counterTarget = function(value: number, total: number)
	counterTotal = total
	if math.abs(value - shown.Value) < 0.5 then
		renderCount()
		return
	end
	local reduced = State.view and State.view.settings.reducedMotion
	TweenService:Create(shown, TweenInfo.new(if reduced then 0 else 0.45, Enum.EasingStyle.Quad), { Value = value }):Play()
	if not reduced and refs.Counter then
		local counter = refs.Counter :: Instance
		local s = (counter:FindFirstChild("Pulse") or make("UIScale", { Name = "Pulse", Parent = counter })) :: UIScale
		s.Scale = 1.03
		TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end

-- Milestone celebration: big banner, burst of confetti, reward lines. Respects reduced motion.
local CONFETTI = { Color3.fromRGB(46, 204, 113), Color3.fromRGB(255, 202, 40), Color3.fromRGB(79, 195, 247), Color3.fromRGB(240, 98, 146) }
local function celebrate(data: any)
	local reduced = State.view and State.view.settings.reducedMotion
	local banner = make("Frame", { Name = "MilestoneBanner", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(560, 210), BackgroundColor3 = T.panel, Parent = gui }, { corner(26), stroke(T.sun, 3) })
	local scale = make("UIScale", { Scale = if reduced then 1 else 0.4, Parent = banner })
	label({ Text = "MILESTONE", TextColor3 = T.sun, Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 14), Parent = banner, MaxSize = 20 })
	label({ Text = fmt(data.at) .. " CLEANED", Size = UDim2.new(1, -24, 0, 56), Position = UDim2.fromOffset(12, 38), Parent = banner, MaxSize = 54 })
	local lines = { "+" .. fmt(data.credits) .. " Eco Credits" }
	if data.tool then
		table.insert(lines, "New tool: " .. data.tool)
	end
	if data.storage then
		table.insert(lines, "New storage: " .. data.storage)
	end
	for _, c in data.cosmetics or {} do
		table.insert(lines, "Cosmetic: " .. c)
	end
	if data.envText then
		table.insert(lines, data.envText)
	end
	label({ Text = table.concat(lines, "   •   "), Font = T.font, TextColor3 = T.text, TextWrapped = true,
		Size = UDim2.new(1, -40, 0, 70), Position = UDim2.fromOffset(20, 100), Parent = banner, MaxSize = 20 })
	label({ Text = data.title, TextColor3 = T.eco, Size = UDim2.new(1, -24, 0, 26), Position = UDim2.new(0, 12, 1, -36), Parent = banner, MaxSize = 22 })
	if not reduced then
		TweenService:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		for k = 1, 36 do
			local piece = make("Frame", { Size = UDim2.fromOffset(10, 16), AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.42), BackgroundColor3 = CONFETTI[(k % #CONFETTI) + 1], Rotation = math.random(0, 360),
				Parent = gui }, { corner(3) })
			local angle = math.random() * math.pi * 2
			local dist = 180 + math.random() * 260
			TweenService:Create(piece, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.new(0.5, math.cos(angle) * dist, 0.42, math.sin(angle) * dist + 120),
				Rotation = piece.Rotation + 360, BackgroundTransparency = 1,
			}):Play()
			task.delay(1.5, function()
				piece:Destroy()
			end)
		end
	end
	task.delay(if data.at >= 100000 then 6 else 4, function()
		TweenService:Create(banner, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		task.wait(0.4)
		banner:Destroy()
	end)
end
HUD.celebrate = celebrate

local function update(view: any)
	refs.CreditsText.Text = fmt(view.credits)
	refs.StorageText.Text = string.format("%s / %s", fmt(view.inventoryCount), fmt(view.capacity))
	local full = view.inventoryCount >= view.capacity
	setBar(refs.StorageBar, view.inventoryCount / math.max(1, view.capacity));
	(refs.StorageBar.Fill :: Frame).BackgroundColor3 = if full then T.warn else T.sky
	if full then
		refs.StorageText.Text = "FULL — find a recycler!"
	end
	counterTarget(view.cleaned, view.total)
	refs.PlanetPct.Text = string.format("%.2f%%", view.cleaned / math.max(1, view.total) * 100)
	setBar(refs.CounterBar, view.cleaned / math.max(1, view.total))
	local nextText = if view.milestoneNext then "Next milestone " .. fmt(view.milestoneNext) else "Planet complete!"
	refs.CounterStats.Text = string.format("Remaining <b>%s</b>   •   <b>%s</b>/s  (best %s/s)   •   %s",
		fmt(view.remaining), string.format("%.1f", Collector.confirmedRate()), string.format("%.1f", view.bestRate), nextText)
	refs.LifetimeText.Text = "Lifetime " .. fmt(view.lifetime)
	refs.TogetherText.Text = "This server " .. fmt(view.together)
	refs.CommunityText.Text = "All players " .. fmt(view.community)
	refs.AutoText.Text = if view.settings.autoCollect then "AUTO ON" else "AUTO OFF"
	local m = Missions.Story[view.mission.index]
	if m then
		refs.MissionTitle.Text = m.title
		refs.MissionLine.Text = m.line
		local progress = view.mission.progress
		setBar(refs.MissionBar, progress / m.target)
	else
		refs.MissionTitle.Text = "All missions complete!"
		refs.MissionLine.Text = "More planets are on the way."
		setBar(refs.MissionBar, 1)
	end
	refs.Skip.Visible = not view.tutorialDone
	if shopOpen then
		renderShop()
	end
end

local function updateRegion()
	local view = State.view
	local region = regionAtPlayer()
	if not view or not region then
		return
	end
	local r = view.regions[region.id]
	if not r then
		return
	end
	refs.RegionName.Text = string.format("%s  —  %s", region.name, Economy.RestorationStages[r.stage + 1].name)
	refs.RegionPct.Text = string.format("%d%%", math.floor(r.pct))
	setBar(refs.RegionBar, r.pct / 100)
end

function HUD.start()
	build()
	State.Changed:Connect(function(view)
		update(view)
		updateRegion()
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			updateRegion()
		end
	end)
	-- burst counter: combine many pickups into one "+N" instead of floating numbers per item
	local burst, lastAt = 0, 0
	Collector.Collected:Connect(function(n)
		burst += n
		lastAt = os.clock()
		refs.Burst.Text = "+" .. burst
		refs.Burst.TextTransparency = 0
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			if burst > 0 and os.clock() - lastAt > 0.7 then
				burst = 0
				TweenService:Create(refs.Burst, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			end
		end
	end)
	State.Notified:Connect(function(kind, data)
		if kind == "Recycled" then
			toast(string.format("♻  Recycled %d items  +%s Eco Credits", data.items, fmt(data.credits)), T.eco)
		elseif kind == "MissionComplete" then
			toast(string.format("★  %s complete  +%s", data.title, fmt(data.reward)), T.sun)
		elseif kind == "RegionStage" then
			local planet = Planets.ById[State.view and State.view.planet or Planets.Default]
			local name = data.region
			for _, r in planet.regions do
				if r.id == data.region then
					name = r.name
				end
			end
			toast(string.format("🌱  %s: %s  +%s", name, Economy.RestorationStages[data.stage + 1].name, fmt(data.reward)), T.eco)
		elseif kind == "Bought" then
			toast("Equipped " .. data.name, T.sky)
		elseif kind == "BuyFailed" then
			toast(if data.reason == "NotEnough" then "Not enough Eco Credits yet" else "Can't buy that yet", T.warn)
		elseif kind == "Cosmetic" then
			toast("Unlocked cosmetic: " .. data.name, T.sun)
		elseif kind == "Milestone" then
			celebrate(data)
		elseif kind == "Info" then
			toast(data.text, T.sky)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "OpenShop" then
			setShop(true)
		end
	end)
end

return HUD
