--!strict
-- The 1,000,000 moment. When the server confirms the last piece of a planet (Notify "PlanetComplete"):
--   1. HUD hides, letterbox bars slide in, the camera lifts off the player and pulls back into orbit.
--   2. "BEFORE": the planet is shown grey and hazy; "AFTER": colour floods back as the camera circles.
--   3. Stats card: pieces cleaned, time played, best speed, regions restored, players cleaning with you,
--      rewards, and the next planet that is now unlocked.
-- Skippable at any time (Skip button / Space / ButtonB). Replayable from the "EDEN RESTORED" badge.
-- Reduced motion: no camera flight, just the stats card.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Planets = require(Shared.Config.Planets)

local Controllers = script.Parent
local State = require(Controllers.State)

local Cinematic = {}

local playing = false
local skipRequested = false
local lastData: any = nil

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function duration(seconds: number): string
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	return string.format("%dh %02dm", h, m)
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextColor3 = Color3.fromRGB(240, 250, 245)
	l.Font = Enum.Font.BuilderSansExtraBold
	l.TextScaled = true
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function wait(seconds: number)
	local t = 0
	while t < seconds and not skipRequested do
		t += task.wait()
	end
end

local function statsCard(gui: ScreenGui, data: any)
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(620, 420)
	card.BackgroundColor3 = Color3.fromRGB(16, 38, 46)
	card.Parent = gui
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 26)
	local st = Instance.new("UIStroke", card)
	st.Color = Color3.fromRGB(255, 202, 40)
	st.Thickness = 3
	text(card, { Text = data.planet .. " FULLY RESTORED", TextColor3 = Color3.fromRGB(255, 202, 40),
		Size = UDim2.new(1, -40, 0, 44), Position = UDim2.fromOffset(20, 20) })
	text(card, { Text = fmt(data.cleaned) .. " pieces cleaned", Size = UDim2.new(1, -40, 0, 56), Position = UDim2.fromOffset(20, 70) })
	local rows = {
		{ "Time played", duration(data.playSeconds or 0) },
		{ "Best speed", string.format("%.1f pieces / second", data.bestRate or 0) },
		{ "Regions restored", tostring(data.regions or 0) },
		{ "Lifetime cleaned", fmt(data.lifetime or 0) },
		{ "Cleaned in this server, together", fmt(data.together or 0) },
		{ "Rewards", "EDEN Ranger Suit • Galactic Guardian title • 1,500,000 Eco Credits" },
	}
	for i, row in rows do
		text(card, { Text = row[1], Font = Enum.Font.BuilderSansMedium, TextColor3 = Color3.fromRGB(160, 190, 185),
			TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0.42, -20, 0, 24), Position = UDim2.fromOffset(28, 138 + (i - 1) * 32) })
		text(card, { Text = row[2], TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(0.58, -28, 0, 24), Position = UDim2.new(0.42, 0, 0, 138 + (i - 1) * 32) })
	end
	local nextLine = if data.nextPlanet
		then (if data.nextReleased then "Next: travel to " .. data.nextPlanet .. "!" else data.nextPlanet .. " unlocked for you — arriving in a future update")
		else "You have restored every planet so far!"
	text(card, { Text = nextLine, TextColor3 = Color3.fromRGB(46, 204, 113), Size = UDim2.new(1, -40, 0, 30),
		Position = UDim2.new(0, 20, 1, -70) })
	local close = Instance.new("TextButton")
	close.Text = "CONTINUE"
	close.Font = Enum.Font.BuilderSansExtraBold
	close.TextSize = 22
	close.TextColor3 = Color3.fromRGB(14, 32, 38)
	close.BackgroundColor3 = Color3.fromRGB(255, 202, 40)
	close.AnchorPoint = Vector2.new(0.5, 0)
	close.Position = UDim2.new(0.5, 0, 1, 14)
	close.Size = UDim2.fromOffset(220, 52)
	close.Parent = card
	Instance.new("UICorner", close).CornerRadius = UDim.new(0, 16)
	return close
end

function Cinematic.play(data: any)
	if playing then
		return
	end
	playing = true
	skipRequested = false
	lastData = data
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local hud = playerGui:FindFirstChild("HUD") :: ScreenGui?
	if hud then
		hud.Enabled = false
	end
	local reduced = State.view and State.view.settings.reducedMotion
	local gui = Instance.new("ScreenGui")
	gui.Name = "RestorationCinematic"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.Parent = playerGui

	local skip = Instance.new("TextButton")
	skip.Text = "Skip ›"
	skip.Font = Enum.Font.BuilderSansExtraBold
	skip.TextSize = 20
	skip.TextColor3 = Color3.new(1, 1, 1)
	skip.BackgroundTransparency = 0.4
	skip.BackgroundColor3 = Color3.new(0, 0, 0)
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -24, 1, -24)
	skip.Size = UDim2.fromOffset(110, 44)
	skip.ZIndex = 5
	skip.Parent = gui
	Instance.new("UICorner", skip).CornerRadius = UDim.new(0, 12)
	skip.Activated:Connect(function()
		skipRequested = true
	end)
	local keyConn = UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonB) then
			skipRequested = true
		end
	end)

	local camera = Workspace.CurrentCamera
	local planet = Planets.ById[data.planet] or Planets.ById[Planets.Default]
	local center = Vector3.new(planet.center.x, planet.center.y, planet.center.z)
	local cc = Lighting:FindFirstChild("RestorationGrade") :: ColorCorrectionEffect?
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local savedCc = cc and { Saturation = cc.Saturation, Contrast = cc.Contrast }
	local savedAtm = atmosphere and { Density = atmosphere.Density, Haze = atmosphere.Haze, Color = atmosphere.Color }

	if camera and not reduced then
		-- letterbox
		for _, top in { true, false } do
			local barFrame = Instance.new("Frame")
			barFrame.BackgroundColor3 = Color3.new(0, 0, 0)
			barFrame.BorderSizePixel = 0
			barFrame.AnchorPoint = Vector2.new(0, if top then 1 else 0)
			barFrame.Position = UDim2.fromScale(0, if top then 0 else 1)
			barFrame.Size = UDim2.new(1, 0, 0.11, 0)
			barFrame.Parent = gui
			TweenService:Create(barFrame, TweenInfo.new(0.8), { Position = UDim2.fromScale(0, if top then 0.11 else 0.89) }):Play()
		end
		local caption = text(gui, { Text = "BEFORE", Size = UDim2.new(1, 0, 0, 60), Position = UDim2.new(0, 0, 0.13, 0), ZIndex = 4 })
		camera.CameraType = Enum.CameraType.Scriptable
		-- BEFORE: grey, hazy
		if cc then
			cc.Saturation = -0.75
			cc.Contrast = -0.1
		end
		if atmosphere then
			atmosphere.Density, atmosphere.Haze = 0.45, 2.6
			atmosphere.Color = Color3.fromRGB(160, 140, 105)
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local start = if root then root.Position else center + Vector3.new(0, planet.radius, 0)
		local up = (start - center).Unit
		camera.CFrame = CFrame.lookAt(start + up * 12 + Vector3.new(0, 0, 18), start)
		-- lift off into orbit
		local orbitDist = planet.radius * 2.6
		local orbitStart = center + (up * 0.6 + Vector3.new(0.8, 0, 0)).Unit * orbitDist
		TweenService:Create(camera, TweenInfo.new(4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ CFrame = CFrame.lookAt(orbitStart, center) }):Play()
		wait(4.2)
		-- AFTER: colour floods back while the camera circles the planet
		caption.Text = "AFTER"
		local restoreInfo = TweenInfo.new(5, Enum.EasingStyle.Sine)
		if cc then
			TweenService:Create(cc, restoreInfo, { Saturation = 0.22, Contrast = 0.08 }):Play()
		end
		if atmosphere then
			TweenService:Create(atmosphere, restoreInfo, { Density = 0.26, Haze = 0, Color = Color3.fromRGB(190, 225, 255) }):Play()
		end
		local t = 0
		local orbitOffset = orbitStart - center
		while t < 8 and not skipRequested do
			t += task.wait()
			local cf = CFrame.fromAxisAngle(Vector3.yAxis, t * 0.35)
			camera.CFrame = CFrame.lookAt(center + cf:VectorToWorldSpace(orbitOffset), center)
		end
		caption:Destroy()
	end

	-- Stats card (always shown, also after skip)
	skip.Visible = false
	if cc then
		cc.Saturation, cc.Contrast = 0.18, 0.08
	end
	if atmosphere then
		atmosphere.Density, atmosphere.Haze, atmosphere.Color = 0.26, 0, Color3.fromRGB(190, 225, 255)
	end
	local close = statsCard(gui, data)
	close.Activated:Wait()

	keyConn:Disconnect()
	gui:Destroy()
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
	if hud then
		hud.Enabled = true
	end
	local _ = savedCc and savedAtm -- RestorationController re-applies the correct look on its next tick
	playing = false
end

function Cinematic.replay()
	local view = State.view
	local data = lastData
	if not data and view and view.completed then
		data = {
			planet = view.planet, cleaned = view.cleaned, lifetime = view.lifetime, bestRate = view.bestRate,
			playSeconds = view.stats.playSeconds, regions = #Planets.ById[view.planet].regions, together = view.together,
		}
		local idx = table.find(Planets.Order, view.planet)
		data.nextPlanet = idx and Planets.Order[idx + 1]
		data.nextReleased = data.nextPlanet ~= nil and Planets.ById[data.nextPlanet].released
	end
	if data then
		task.spawn(Cinematic.play, data)
	end
end

function Cinematic.start()
	State.Notified:Connect(function(kind, data)
		if kind == "PlanetComplete" then
			task.delay(1.5, Cinematic.play, data) -- let the 1,000,000 milestone banner land first
		end
	end)
end

return Cinematic
