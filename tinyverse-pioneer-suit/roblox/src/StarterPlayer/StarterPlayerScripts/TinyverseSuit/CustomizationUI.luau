--!strict
-- Outfitting interface: dark translucent panels, amber/cyan accents, BuilderSans typography,
-- live 3D thumbnails of the actual suit meshes. Layout adapts to landscape (rail + side
-- panel) and portrait / small screens (category strip + bottom sheet).
--
-- The UI never mutates data itself; it reports intents through the callbacks table and
-- re-renders from setState(appearance, owned).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("TinyverseSuit")
local Catalog = require(Shared.SuitCatalog)
local Manifest = require(Shared.PioneerManifest)
local Schema = require(Shared.AppearanceSchema)

type Appearance = Schema.Appearance

export type Callbacks = {
	onChange: (Appearance) -> (),
	onCategory: (focus: string) -> (),
	onReset: () -> (),
	onRandomize: () -> (),
	onSave: () -> (),
	onConfirm: () -> (),
	onSkip: () -> (),
	onClose: () -> (),
	onRotate: (dx: number) -> (),
	onZoom: (factor: number) -> (),
	onHelmetPreview: (on: boolean) -> (),
}

local THEME = {
	panel = Color3.fromHex("0B0F14"),
	panelT = 0.18,
	panel2 = Color3.fromHex("121821"),
	stroke = Color3.fromHex("FFFFFF"),
	strokeT = 0.9,
	text = Color3.fromHex("E8EDF2"),
	muted = Color3.fromHex("8C98A5"),
	faint = Color3.fromHex("56616D"),
	amber = Color3.fromHex("F2A53A"),
	cyan = Color3.fromHex("4FD1E0"),
	danger = Color3.fromHex("E5675B"),
}
local FONT = "rbxasset://fonts/families/BuilderSans.json"
local function font(weight: Enum.FontWeight): Font
	return Font.new(FONT, weight)
end
local REG, MED, SEMI, BOLD = font(Enum.FontWeight.Regular), font(Enum.FontWeight.Medium), font(Enum.FontWeight.SemiBold), font(Enum.FontWeight.Bold)
local EASE = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

-- Rest-pose centres of R15 parts (HumanoidRootPart at y=3) used to compose thumbnails.
local REST = {
	Head = Vector3.new(0, 4.407, 0), UpperTorso = Vector3.new(0, 3.107, 0), LowerTorso = Vector3.new(0, 2.127, 0),
	RightUpperArm = Vector3.new(1.5, 3.276, 0), LeftUpperArm = Vector3.new(-1.5, 3.276, 0),
	RightLowerArm = Vector3.new(1.5, 2.686, 0), LeftLowerArm = Vector3.new(-1.5, 2.686, 0),
	RightHand = Vector3.new(1.5, 2.061, 0), LeftHand = Vector3.new(-1.5, 2.061, 0),
	RightUpperLeg = Vector3.new(0.5, 1.506, 0), LeftUpperLeg = Vector3.new(-0.5, 1.506, 0),
	RightLowerLeg = Vector3.new(0.5, 0.798, 0), LeftLowerLeg = Vector3.new(-0.5, 0.798, 0),
	RightFoot = Vector3.new(0.5, 0.15, 0), LeftFoot = Vector3.new(-0.5, 0.15, 0),
} :: { [string]: Vector3 }

local UI = {}
UI.__index = UI

-- ---------------------------------------------------------------------------------------
-- tiny helpers
-- ---------------------------------------------------------------------------------------

local function new(class: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	if children then
		for _, c in children do
			c.Parent = inst
		end
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(r: number): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function stroke(t: number?, color: Color3?): UIStroke
	return new("UIStroke", { Color = color or THEME.stroke, Transparency = t or THEME.strokeT, Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function pad(px: number): UIPadding
	return new("UIPadding", { PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px), PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px) })
end

local function label(text: string, size: number, f: Font, color: Color3, props: { [string]: any }?): TextLabel
	local p = { BackgroundTransparency = 1, Text = text, TextSize = size, FontFace = f, TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, Size = UDim2.new(1, 0, 0, size + 6),
		TextWrapped = true, RichText = true }
	for k, v in props or {} do
		p[k] = v
	end
	return new("TextLabel", p)
end

local function panel(props: { [string]: any }): Frame
	local p = { BackgroundColor3 = THEME.panel, BackgroundTransparency = THEME.panelT, BorderSizePixel = 0 }
	for k, v in props do
		p[k] = v
	end
	return new("Frame", p, { corner(10), stroke() })
end

local function button(text: string, primary: boolean?, props: { [string]: any }?): TextButton
	local p = {
		AutoButtonColor = false, Text = string.upper(text), TextSize = 14, FontFace = SEMI,
		TextColor3 = if primary then Color3.fromHex("14110C") else THEME.text,
		BackgroundColor3 = if primary then THEME.amber else THEME.panel2,
		BackgroundTransparency = if primary then 0 else 0.1, Size = UDim2.fromOffset(132, 42), BorderSizePixel = 0,
	}
	for k, v in props or {} do
		p[k] = v
	end
	local b = new("TextButton", p, { corner(8), stroke(if primary then 1 else 0.86), new("UIScale", { Scale = 1 }) })
	local scale = b:FindFirstChildOfClass("UIScale") :: UIScale
	b.MouseEnter:Connect(function()
		TweenService:Create(b, EASE, { BackgroundTransparency = if primary then 0 else 0 }):Play()
		TweenService:Create(scale, EASE, { Scale = 1.03 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(b, EASE, { BackgroundTransparency = if primary then 0 else 0.1 }):Play()
		TweenService:Create(scale, EASE, { Scale = 1 }):Play()
	end)
	return b
end

local function chip(text: string, color: Color3): Frame
	local f = new("Frame", { BackgroundColor3 = color, BackgroundTransparency = 0.82, AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 18), BorderSizePixel = 0 }, { corner(4), new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }) })
	label(text, 11, BOLD, color, { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false, Parent = f })
	return f
end

-- Live 3D thumbnail of an item's meshes.
local function itemViewport(itemId: string, a: Appearance): ViewportFrame?
	local entry = Manifest.items[itemId]
	local root = ReplicatedStorage:FindFirstChild("TinyverseAssets")
	local folder = root and root:FindFirstChild("PioneerSuit")
	if not entry or not folder then
		return nil
	end
	local vp = new("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromHex("8A93A0"),
		LightColor = Color3.fromHex("FFF3E6"), LightDirection = Vector3.new(-0.6, -0.7, -0.4) })
	local model = Instance.new("Model")
	local minV, maxV = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, mesh in entry.meshes do
		local t = folder:FindFirstChild(mesh.name, true)
		local base = REST[mesh.part]
		if t and t:IsA("MeshPart") and base then
			local p = t:Clone()
			p.Anchored = true
			p.Size = mesh.size
			local pos = base + mesh.offset
			p.CFrame = CFrame.new(pos)
			if mesh.tint == "primary" or mesh.tint == "secondary" or mesh.tint == "accent" then
				local id = (a :: any)[mesh.tint]
				local c = Catalog.findColor(id)
				local sa = p:FindFirstChildOfClass("SurfaceAppearance")
				if c then
					if sa then
						sa.Color = c.color
					else
						p.Color = c.color
					end
				end
			elseif mesh.material == "Emblem" or mesh.material == "Markings" then
				p.Transparency = 1
			end
			p.Parent = model
			minV = minV:Min(pos - mesh.size / 2)
			maxV = maxV:Max(pos + mesh.size / 2)
		end
	end
	if #model:GetChildren() == 0 then
		return nil
	end
	model.Parent = vp
	local center = (minV + maxV) / 2
	local extent = (maxV - minV).Magnitude
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local yaw = if entry.category == "Backpack" then math.rad(160) else math.rad(-28)
	local dir = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-12), 0, 0)
	cam.CFrame = CFrame.lookAt(center + dir:VectorToWorldSpace(Vector3.new(0, 0, -extent * 1.9)), center)
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp
end

-- ---------------------------------------------------------------------------------------
-- construction
-- ---------------------------------------------------------------------------------------

function UI.new(parent: Instance, mode: string, cb: Callbacks)
	local self = setmetatable({}, UI) :: any
	self.cb = cb
	self.mode = mode -- "onboarding" | "station"
	self.category = Catalog.Categories[1].id
	self.appearance = Schema.default()
	self.owned = {} :: { [string]: boolean }
	self.dirty = false

	local gui = new("ScreenGui", { Name = "TV_Outfitting", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 50,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = parent })
	self.gui = gui

	-- cinematic vignette
	new("Frame", { Name = "Vignette", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0,
		BorderSizePixel = 0, Parent = gui }, {
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.22, 1), NumberSequenceKeypoint.new(0.78, 1),
			NumberSequenceKeypoint.new(1, 0.25) }) }),
	})

	-- drag/zoom catcher behind the panels
	local catcher = new("TextButton", { Name = "Catcher", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		AutoButtonColor = false, Parent = gui })
	self:_bindInput(catcher)

	local root = new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui }, { pad(24) })
	self.root = root

	-- header
	local header = new("Frame", { Name = "Header", BackgroundTransparency = 1, Size = UDim2.new(0, 520, 0, 70), Parent = root })
	label(if mode == "onboarding" then "PIONEER CORPS  \u{00B7}  EQUIPMENT BAY 01" else "SUIT STATION  \u{00B7}  BASE LOCKER",
		12, BOLD, THEME.amber, { Size = UDim2.new(1, 0, 0, 16), Parent = header })
	label(if mode == "onboarding" then "Prepare your explorer" else "Suit customization", 30, SEMI, THEME.text,
		{ Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 34), Parent = header })
	self.subtitle = label("Choose your equipment. You can change it later at any Suit Station.", 14, REG, THEME.muted,
		{ Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 18), Parent = header })

	-- category rail
	local rail = panel({ Name = "Rail", Size = UDim2.new(0, 230, 1, -190), Position = UDim2.fromOffset(0, 92), Parent = root })
	local railScroll = new("ScrollingFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 2, ScrollBarImageColor3 = THEME.faint, BorderSizePixel = 0,
		Parent = rail }, { pad(10), new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }) })
	self.rail, self.railScroll = rail, railScroll
	self.railButtons = {}
	for i, cat in Catalog.Categories do
		local b = new("TextButton", { Name = cat.id, LayoutOrder = i, AutoButtonColor = false, Text = "", BackgroundColor3 = THEME.panel2,
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38), BorderSizePixel = 0, Parent = railScroll }, { corner(7) })
		local bar = new("Frame", { Name = "Bar", BackgroundColor3 = THEME.amber, BorderSizePixel = 0, Size = UDim2.new(0, 3, 0.56, 0),
			Position = UDim2.new(0, 0, 0.22, 0), BackgroundTransparency = 1, Parent = b }, { corner(2) })
		label(string.format("%02d", i), 11, BOLD, THEME.faint, { Name = "Index", Size = UDim2.new(0, 26, 1, 0), Position = UDim2.fromOffset(12, 0),
			Parent = b })
		label(cat.name, 15, MED, THEME.muted, { Name = "Label", Size = UDim2.new(1, -46, 1, 0), Position = UDim2.fromOffset(40, 0), Parent = b })
		b.MouseButton1Click:Connect(function()
			self:selectCategory(cat.id)
		end)
		self.railButtons[cat.id] = { button = b, bar = bar }
	end

	-- option panel
	local side = panel({ Name = "Panel", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 92), Size = UDim2.new(0, 400, 1, -190),
		Parent = root })
	self.side = side
	local sideHeader = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 64), Parent = side }, { pad(16) })
	self.catTitle = label("", 20, SEMI, THEME.text, { Size = UDim2.new(1, 0, 0, 24), Parent = sideHeader })
	self.catHint = label("", 13, REG, THEME.muted, { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 16), Parent = sideHeader })
	new("Frame", { BackgroundColor3 = THEME.stroke, BackgroundTransparency = 0.92, BorderSizePixel = 0, Size = UDim2.new(1, -32, 0, 1),
		Position = UDim2.fromOffset(16, 64), Parent = side })
	local content = new("ScrollingFrame", { Name = "Content", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 66),
		Size = UDim2.new(1, 0, 1, -66 - 96), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
		ScrollBarImageColor3 = THEME.faint, BorderSizePixel = 0, Parent = side }, { pad(14) })
	self.content = content
	-- detail strip
	local detail = new("Frame", { Name = "Detail", BackgroundColor3 = THEME.panel2, BackgroundTransparency = 0.25, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.new(1, -20, 0, 82), Parent = side },
		{ corner(8), pad(12) })
	self.detailTitle = label("", 15, SEMI, THEME.text, { Size = UDim2.new(1, 0, 0, 18), Parent = detail })
	self.detailText = label("", 12, REG, THEME.muted, { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 34),
		TextYAlignment = Enum.TextYAlignment.Top, Parent = detail })

	-- action bar
	local bar = new("Frame", { Name = "Actions", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 52), Parent = root })
	self.actions = bar
	local left = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.5, 0, 1, 0), Parent = bar },
		{ new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), VerticalAlignment = Enum.VerticalAlignment.Center }) })
	local right = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.5, 0, 1, 0), Parent = bar },
		{ new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center }) })
	local skip = button(if mode == "onboarding" then "Use default suit" else "Close", false, { Parent = left, Size = UDim2.fromOffset(170, 42) })
	skip.MouseButton1Click:Connect(function()
		if mode == "onboarding" then cb.onSkip() else cb.onClose() end
	end)
	local reset = button("Reset", false, { Parent = left, Size = UDim2.fromOffset(100, 42) })
	reset.MouseButton1Click:Connect(cb.onReset)
	local rnd = button("Randomize", false, { Parent = left, Size = UDim2.fromOffset(124, 42) })
	rnd.MouseButton1Click:Connect(cb.onRandomize)
	local helmetToggle = button("Helmet: on", false, { Parent = right, Size = UDim2.fromOffset(130, 42), LayoutOrder = 0 })
	self.helmetPreview = true
	helmetToggle.MouseButton1Click:Connect(function()
		self.helmetPreview = not self.helmetPreview
		helmetToggle.Text = if self.helmetPreview then "HELMET: ON" else "HELMET: OFF"
		cb.onHelmetPreview(self.helmetPreview)
	end)
	local save = button("Save", false, { Parent = right, Size = UDim2.fromOffset(100, 42), LayoutOrder = 1 })
	save.MouseButton1Click:Connect(cb.onSave)
	self.saveButton = save
	local confirm = button(if mode == "onboarding" then "Begin expedition" else "Apply", true,
		{ Parent = right, Size = UDim2.fromOffset(if mode == "onboarding" then 200 else 120, 46), LayoutOrder = 2 })
	confirm.MouseButton1Click:Connect(cb.onConfirm)
	self.confirmButton = confirm

	self.hint = label("Drag to rotate  \u{00B7}  Scroll or pinch to zoom", 12, MED, THEME.muted,
		{ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -64), Size = UDim2.fromOffset(320, 16),
			TextXAlignment = Enum.TextXAlignment.Center, Parent = root })

	self.toastLabel = new("TextLabel", { BackgroundColor3 = THEME.panel, BackgroundTransparency = 0.1, Text = "", TextSize = 14, FontFace = MED,
		TextColor3 = THEME.text, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60), Size = UDim2.fromOffset(360, 40),
		Parent = gui }, { corner(8), stroke(0.8, THEME.amber) })

	-- responsive layout
	local camera = workspace.CurrentCamera
	self._layoutConn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		self:_layout()
	end)
	self:_layout()

	-- entrance
	side.Position += UDim2.fromOffset(40, 0)
	TweenService:Create(side, TweenInfo.new(0.5, Enum.EasingStyle.Quint), { Position = side.Position - UDim2.fromOffset(40, 0) }):Play()
	return self
end

function UI._layout(self: any)
	local vs = workspace.CurrentCamera.ViewportSize
	local compact = vs.X < 900 or vs.X / math.max(vs.Y, 1) < 1.15
	self.compact = compact
	local root, rail, side, bar = self.root, self.rail, self.side, self.actions
	local padding = root:FindFirstChildOfClass("UIPadding")
	if compact then
		padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
		padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 12), UDim.new(0, 12)
		self.subtitle.Visible = false
		-- category strip above the bottom sheet
		rail.Size = UDim2.new(1, 0, 0, 46)
		rail.AnchorPoint = Vector2.new(0, 1)
		rail.Position = UDim2.new(0, 0, 1, -math.floor(vs.Y * 0.40) - 70)
		local list = self.railScroll:FindFirstChildOfClass("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		self.railScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
		self.railScroll.ScrollingDirection = Enum.ScrollingDirection.X
		for _, rb in self.railButtons do
			rb.button.Size = UDim2.new(0, 132, 1, 0)
			local idx = rb.button:FindFirstChild("Index") :: TextLabel
			local lbl = rb.button:FindFirstChild("Label") :: TextLabel
			idx.Visible = false
			lbl.Position = UDim2.fromOffset(10, 0)
		end
		side.AnchorPoint = Vector2.new(0, 1)
		side.Position = UDim2.new(0, 0, 1, -62)
		side.Size = UDim2.new(1, 0, 0, math.floor(vs.Y * 0.40))
		self.hint.Visible = false
		for _, b in { self.saveButton } do
			b.Visible = false -- confirm saves as well on small screens
		end
	else
		padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 24), UDim.new(0, 24)
		padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 24), UDim.new(0, 24)
		self.subtitle.Visible = true
		rail.AnchorPoint = Vector2.new(0, 0)
		rail.Position = UDim2.fromOffset(0, 92)
		rail.Size = UDim2.new(0, 230, 1, -190)
		local list = self.railScroll:FindFirstChildOfClass("UIListLayout")
		list.FillDirection = Enum.FillDirection.Vertical
		self.railScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		self.railScroll.ScrollingDirection = Enum.ScrollingDirection.Y
		for _, rb in self.railButtons do
			rb.button.Size = UDim2.new(1, 0, 0, 38)
			local idx = rb.button:FindFirstChild("Index") :: TextLabel
			local lbl = rb.button:FindFirstChild("Label") :: TextLabel
			idx.Visible = true
			lbl.Position = UDim2.fromOffset(40, 0)
		end
		side.AnchorPoint = Vector2.new(1, 0)
		side.Position = UDim2.new(1, 0, 0, 92)
		side.Size = UDim2.new(0, math.clamp(math.floor(vs.X * 0.3), 340, 440), 1, -190)
		self.hint.Visible = true
		self.saveButton.Visible = self.mode == "station"
	end
	bar.Size = UDim2.new(1, 0, 0, if compact then 46 else 52)
	self:_renderContent()
end

function UI._bindInput(self: any, catcher: GuiButton)
	local dragging = false
	local last = Vector2.zero
	catcher.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			last = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	self._inputConns = {
		UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local p = Vector2.new(input.Position.X, input.Position.Y)
				self.cb.onRotate((p.X - last.X) * 0.012)
				last = p
			elseif input.UserInputType == Enum.UserInputType.MouseWheel then
				self.cb.onZoom(if input.Position.Z > 0 then 0.9 else 1.1)
			end
		end),
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end),
		UserInputService.TouchPinch:Connect(function(_, scale, _, state)
			if state == Enum.UserInputState.Change then
				self.cb.onZoom(1 / math.clamp(scale, 0.9, 1.1))
			end
		end),
	}
end

-- ---------------------------------------------------------------------------------------
-- state + rendering
-- ---------------------------------------------------------------------------------------

function UI.setState(self: any, a: Appearance, owned: { [string]: boolean }, dirty: boolean?)
	self.appearance = Schema.clone(a)
	self.owned = owned
	self.dirty = dirty == true
	self.saveButton.Text = if self.dirty then "SAVE \u{2022}" else "SAVED"
	self:_renderContent()
end

function UI.selectCategory(self: any, id: string)
	self.category = id
	for cid, rb in self.railButtons do
		local on = cid == id
		TweenService:Create(rb.button, EASE, { BackgroundTransparency = if on then 0.2 else 1 }):Play()
		TweenService:Create(rb.bar, EASE, { BackgroundTransparency = if on then 0 else 1 }):Play()
		local lbl = rb.button:FindFirstChild("Label") :: TextLabel
		local idx = rb.button:FindFirstChild("Index") :: TextLabel
		lbl.TextColor3 = if on then THEME.text else THEME.muted
		idx.TextColor3 = if on then THEME.amber else THEME.faint
	end
	for _, cat in Catalog.Categories do
		if cat.id == id then
			self.cb.onCategory(cat.focus)
		end
	end
	self.content.CanvasPosition = Vector2.zero
	self:_renderContent()
end

function UI.toast(self: any, text: string, isError: boolean?)
	local t = self.toastLabel
	t.Text = text
	t.TextColor3 = if isError then THEME.danger else THEME.text
	TweenService:Create(t, EASE, { Position = UDim2.new(0.5, 0, 0, 20) }):Play()
	task.delay(2.4, function()
		if t.Parent and t.Text == text then
			TweenService:Create(t, EASE, { Position = UDim2.new(0.5, 0, 0, -60) }):Play()
		end
	end)
end

function UI._setDetail(self: any, title: string, text: string)
	self.detailTitle.Text = title
	self.detailText.Text = text
end

function UI._change(self: any, mutate: (Appearance) -> ())
	local a = Schema.clone(self.appearance)
	mutate(a)
	self.cb.onChange(a)
end

local function clear(container: Instance)
	for _, c in container:GetChildren() do
		if not (c:IsA("UIPadding") or c:IsA("UIListLayout") or c:IsA("UIGridLayout")) then
			c:Destroy()
		end
	end
	for _, c in container:GetChildren() do
		if c:IsA("UIListLayout") or c:IsA("UIGridLayout") then
			c:Destroy()
		end
	end
end

local function sectionLabel(text: string, order: number, parent: Instance)
	label(string.upper(text), 11, BOLD, THEME.faint, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 18), Parent = parent })
end

function UI._renderContent(self: any)
	local content = self.content
	if not content then
		return
	end
	clear(content)
	local cat
	for _, c in Catalog.Categories do
		if c.id == self.category then
			cat = c
		end
	end
	if not cat then
		return
	end
	self.catTitle.Text = cat.name
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = content })
	local a = self.appearance
	if cat.kind == "item" then
		self:_renderItems(cat.id)
	elseif cat.kind == "color" then
		self:_renderColors(cat.id)
	elseif cat.kind == "visor" then
		self.catHint.Text = "Visor coating and tint"
		self:_renderList(Catalog.Visors, function(v: any) return a.visor == v.id end, function(v: any)
			return self.owned["visor:" .. v.id] == true
		end, function(v: any)
			self:_change(function(x) x.visor = v.id end)
		end, function(v: any) return v.color end)
	elseif cat.kind == "finish" then
		self.catHint.Text = "Surface finish of the hard-shell panels"
		self:_renderList(Catalog.Finishes, function(f: any) return a.finish == f.id end, function() return true end, function(f: any)
			self:_change(function(x) x.finish = f.id end)
		end, nil)
	elseif cat.kind == "emblem" then
		self.catHint.Text = "Chest and sleeve insignia"
		self:_renderList(Catalog.Emblems, function(e: any) return a.emblem == e.id end, function(e: any)
			return self.owned["emblem:" .. e.id] == true
		end, function(e: any)
			self:_change(function(x) x.emblem = e.id end)
		end, nil)
	elseif cat.kind == "accessory" then
		self.catHint.Text = "Optional equipment. Toggle on or off."
		local list = {}
		for _, id in Catalog.Accessories do
			table.insert(list, Catalog.Items[id])
		end
		self:_renderList(list, function(it: any) return a.accessories[it.id] == true end, function(it: any)
			return self.owned["item:" .. it.id] == true
		end, function(it: any)
			self:_change(function(x) x.accessories[it.id] = not x.accessories[it.id] end)
		end, nil, true)
	end
end

function UI._renderItems(self: any, category: string)
	local a = self.appearance
	local field = Catalog.SlotField[category]
	local equippedId = (a :: any)[field]
	local items = Catalog.itemsInCategory(category)
	self.catHint.Text = string.format("%d of %d unlocked", (function()
		local n = 0
		for _, it in items do
			if it.available and self.owned["item:" .. it.id] then n += 1 end
		end
		return n
	end)(), #items)
	local grid = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1, Parent = self.content }, {
		new("UIGridLayout", { CellSize = UDim2.new(0.5, -6, 0, 170), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, it in items do
		local owned = it.available and self.owned["item:" .. it.id] == true
		local selected = equippedId == it.id
		local tile = new("TextButton", { LayoutOrder = i, AutoButtonColor = false, Text = "", BackgroundColor3 = THEME.panel2,
			BackgroundTransparency = if selected then 0.05 else 0.35, BorderSizePixel = 0, Parent = grid },
			{ corner(8), stroke(if selected then 0.1 else 0.88, if selected then THEME.amber else THEME.stroke) })
		local thumb = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -48), Parent = tile })
		local vp = if it.available then itemViewport(it.id, a) else nil
		if vp then
			vp.Parent = thumb
			if not owned then
				vp.ImageTransparency = 0.55
			end
		else
			label(if it.available then "\u{25C7}" else "\u{2B21}", 46, REG, THEME.faint,
				{ Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = thumb })
			label("TIER " .. it.tier, 11, BOLD, THEME.faint, { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 1, -20),
				TextXAlignment = Enum.TextXAlignment.Center, Parent = thumb })
		end
		label(it.name, 13, SEMI, if owned then THEME.text else THEME.muted, { Position = UDim2.new(0, 10, 1, -46), Size = UDim2.new(1, -20, 0, 18),
			TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Parent = tile })
		local chips = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, 10, 1, -24), Size = UDim2.new(1, -20, 0, 18), Parent = tile },
			{ new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) }) })
		if selected then
			chip("EQUIPPED", THEME.amber).Parent = chips
		elseif owned then
			chip("OWNED", THEME.cyan).Parent = chips
		elseif not it.available then
			chip("IN DEVELOPMENT", THEME.muted).Parent = chips
		else
			chip("LOCKED", THEME.muted).Parent = chips
		end
		tile.MouseButton1Click:Connect(function()
			local status = if owned then "Tier " .. it.tier .. "  \u{00B7}  Owned"
				elseif not it.available then "Tier " .. it.tier .. "  \u{00B7}  In development  \u{00B7}  " .. it.unlock.text
				else "Locked  \u{00B7}  Unlock: " .. it.unlock.text
			self:_setDetail(it.name, it.description .. "\n<font color=\"#8C98A5\">" .. status .. "</font>")
			if owned and not selected then
				self:_change(function(x) (x :: any)[field] = it.id end)
			end
		end)
		if selected then
			self:_setDetail(it.name, it.description)
		end
	end
end

function UI._renderColors(self: any, slot: string)
	local a = self.appearance
	self.catHint.Text = if slot == "primary" then "Suit fabric and helmet shell"
		elseif slot == "secondary" then "Armour plates, gloves and boots" else "Stripes, bands and safety markings"
	sectionLabel("Curated combinations", 1, self.content)
	local presets = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2, Parent = self.content }, {
		new("UIGridLayout", { CellSize = UDim2.new(0.5, -5, 0, 40), CellPadding = UDim2.fromOffset(10, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, p in Catalog.Presets do
		local active = a.primary == p.primary and a.secondary == p.secondary and a.accent == p.accent
		local b = new("TextButton", { LayoutOrder = i, AutoButtonColor = false, Text = "", BackgroundColor3 = THEME.panel2,
			BackgroundTransparency = if active then 0.05 else 0.35, BorderSizePixel = 0, Parent = presets },
			{ corner(8), stroke(if active then 0.1 else 0.88, if active then THEME.amber else THEME.stroke) })
		for k, key in { p.primary, p.secondary, p.accent } do
			local c = Catalog.findColor(key)
			new("Frame", { BackgroundColor3 = if c then c.color else Color3.new(), Size = UDim2.fromOffset(14, 14),
				Position = UDim2.new(0, 10 + (k - 1) * 11, 0.5, -7), BorderSizePixel = 0, ZIndex = 3 - k, Parent = b },
				{ corner(7), stroke(0.6, Color3.new(0, 0, 0)) })
		end
		label(p.name, 13, MED, THEME.text, { Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -58, 1, 0), TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = b })
		b.MouseButton1Click:Connect(function()
			self:_setDetail(p.name, "Primary, secondary, accent and visor set together.")
			self:_change(function(x)
				x.primary, x.secondary, x.accent, x.visor = p.primary, p.secondary, p.accent, p.visor
			end)
		end)
	end
	sectionLabel("Palette", 3, self.content)
	local grid = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 4, Parent = self.content }, {
		new("UIGridLayout", { CellSize = UDim2.fromOffset(44, 44), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local current = (a :: any)[slot]
	for i, c in Catalog.Colors do
		local sel = current == c.id
		local sw = new("TextButton", { LayoutOrder = i, Text = "", AutoButtonColor = false, BackgroundColor3 = c.color, BorderSizePixel = 0,
			Parent = grid }, { corner(22), stroke(if sel then 0 else 0.75, if sel then THEME.amber else Color3.new(0, 0, 0)) })
		local swStroke = sw:FindFirstChildOfClass("UIStroke") :: UIStroke
		if sel then
			swStroke.Thickness = 3
		end
		sw.MouseButton1Click:Connect(function()
			self:_setDetail(c.name, "Applied to the " .. string.lower(self.catTitle.Text) .. ".")
			self:_change(function(x) (x :: any)[slot] = c.id end)
		end)
		if sel then
			self:_setDetail(c.name, self.catHint.Text)
		end
	end
end

function UI._renderList(self: any, list: { any }, isSelected: (any) -> boolean, isOwned: (any) -> boolean, onPick: (any) -> (),
	swatch: ((any) -> Color3)?, toggle: boolean?)
	for i, entry in list do
		local sel = isSelected(entry)
		local owned = isOwned(entry)
		local row = new("TextButton", { LayoutOrder = i, AutoButtonColor = false, Text = "", BackgroundColor3 = THEME.panel2,
			BackgroundTransparency = if sel then 0.05 else 0.35, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 56), Parent = self.content },
			{ corner(8), stroke(if sel then 0.1 else 0.88, if sel then THEME.amber else THEME.stroke) })
		local x = 14
		if swatch then
			new("Frame", { BackgroundColor3 = swatch(entry), Size = UDim2.fromOffset(28, 28), Position = UDim2.new(0, 14, 0.5, -14),
				BorderSizePixel = 0, Parent = row }, { corner(14), new("UIGradient", { Rotation = 45, Transparency = NumberSequence.new(0, 0.35) }) })
			x = 54
		end
		local name = entry.name
		label(name, 15, MED, if owned then THEME.text else THEME.muted, { Position = UDim2.fromOffset(x, 8), Size = UDim2.new(1, -x - 110, 0, 20),
			TextWrapped = false, Parent = row })
		local sub = if not owned and entry.unlock then "Unlock: " .. entry.unlock.text elseif entry.note then entry.note
			elseif entry.description then entry.description else ""
		label(sub, 12, REG, THEME.muted, { Position = UDim2.fromOffset(x, 29), Size = UDim2.new(1, -x - 110, 0, 16), TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		local status = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(100, 18), Parent = row },
			{ new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
		if not owned then
			chip("LOCKED", THEME.muted).Parent = status
		elseif toggle then
			chip(if sel then "ON" else "OFF", if sel then THEME.amber else THEME.muted).Parent = status
		elseif sel then
			chip("EQUIPPED", THEME.amber).Parent = status
		end
		row.MouseButton1Click:Connect(function()
			self:_setDetail(name, sub)
			if owned then
				onPick(entry)
			end
		end)
	end
end

function UI.destroy(self: any)
	if self._layoutConn then
		self._layoutConn:Disconnect()
	end
	for _, c in self._inputConns or {} do
		c:Disconnect()
	end
	self.gui:Destroy()
end

return UI
