--!strict
-- The collection feel. Hold (mouse / touch button / R2 / E) or enable auto-collect: every tick the tool grabs
-- the nearest liftable items in reach, they fly into the nozzle with a shrink + pop, and ids are batched to
-- the server. The client predicts optimistically; anything the server rejects pops back into the world.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Equipment = require(Shared.Config.Equipment)
local Rubbish = require(Shared.Config.Rubbish)
local Remotes = require(Shared.Net.Remotes)

local Controllers = script.Parent
local State = require(Controllers.State)
local Renderer = require(Controllers.RubbishRenderer)

local CollectorController = {}

local holding = false
local pending: { [number]: number } = {} -- id -> time sent
local pendingCount = 0
local outbox: { number } = {}
local lastSend = 0
local accumulator = 0
local comboChanged = Instance.new("BindableEvent")
CollectorController.Collected = comboChanged.Event -- (countThisBurst, typeIndex)

-- Placeholder sounds from the Roblox client content folder. Replace via docs/ASSET_CONTRACTS.md (AUD-01..03).
local popSound = Instance.new("Sound")
popSound.SoundId = "rbxasset://sounds/electronicpingshort.wav"
popSound.Volume = 0.35
popSound.Parent = SoundService

local function sfxVolume(): number
	local v = State.view
	return if v then v.settings.sfx else 0.8
end

local function playPop(typeIndex: number)
	local s = popSound:Clone()
	-- heavier rubbish = lower pitch; small random spread keeps repeats pleasant
	local weight = Rubbish.get(typeIndex).weightClass
	s.PlaybackSpeed = (1.25 - weight * 0.12) * (0.94 + math.random() * 0.12)
	s.Volume = 0.3 * sfxVolume()
	s.Parent = SoundService
	s:Play()
	task.delay(1, function()
		s:Destroy()
	end)
end

local function nozzle(): BasePart?
	local character = Players.LocalPlayer.Character
	if not character then
		return nil
	end
	local tool = character:FindFirstChildWhichIsA("Tool")
	local handle = tool and tool:FindFirstChild("Nozzle") or (tool and tool:FindFirstChild("Handle"))
	return (handle or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
end

local function animateInto(part: BasePart, target: BasePart, reduced: boolean)
	if reduced then
		Renderer.release(part)
		return
	end
	local info = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local goal = { CFrame = target.CFrame, Size = part.Size * 0.25, Transparency = 0.3 }
	local originalSize = part.Size
	local tween = TweenService:Create(part, info, goal)
	tween.Completed:Once(function()
		part.Size = originalSize
		Renderer.release(part)
	end)
	tween:Play()
end

local function tick(tool: any, view: any)
	local root = nozzle()
	local character = Players.LocalPlayer.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not hrp then
		return
	end
	local free = view.capacity - view.inventoryCount - pendingCount
	if free <= 0 then
		return
	end
	local candidates = Renderer.itemsNear(hrp.Position, tool.radius - 0.5)
	table.sort(candidates, function(a: any, b: any)
		return a.dist < b.dist
	end)
	local grabbed = 0
	for _, c in candidates do
		if grabbed >= tool.perTick or free <= 0 then
			break
		end
		local t = Rubbish.get(c.item.typeIndex)
		if t.weightClass <= tool.maxWeightClass and not pending[c.item.id] then
			local part = Renderer.take(c.item.id)
			if part then
				animateInto(part, root, view.settings.reducedMotion)
			end
			pending[c.item.id] = os.clock()
			pendingCount += 1
			table.insert(outbox, c.item.id)
			grabbed += 1
			free -= 1
			playPop(c.item.typeIndex)
			comboChanged:Fire(1, c.item.typeIndex)
		end
	end
end

local function flush()
	if #outbox == 0 then
		return
	end
	local planetId = State.view and State.view.planet
	local batch = outbox
	outbox = {}
	Remotes.get("Collect"):FireServer(planetId, batch)
	lastSend = os.clock()
end

function CollectorController.setHolding(on: boolean)
	holding = on
end

function CollectorController.isHolding(): boolean
	return holding
end

-- Validated pieces per second over the last 5 s (only server-accepted ids count).
local confirmed: { { t: number, n: number } } = {}
function CollectorController.confirmedRate(): number
	local now = os.clock()
	while #confirmed > 0 and confirmed[1].t < now - 5 do
		table.remove(confirmed, 1)
	end
	local sum = 0
	for _, c in confirmed do
		sum += c.n
	end
	return sum / 5
end

function CollectorController.pendingCount(): number
	return pendingCount
end

function CollectorController.start()
	Remotes.get("CollectResult").OnClientEvent:Connect(function(accepted: { number }, rejected: { number })
		if #accepted > 0 then
			table.insert(confirmed, { t = os.clock(), n = #accepted })
		end
		for _, id in accepted do
			if pending[id] then
				pending[id] = nil
				pendingCount -= 1
			end
			Renderer.confirm(id)
		end
		for _, id in rejected do
			if pending[id] then
				pending[id] = nil
				pendingCount -= 1
			end
			Renderer.restore(id)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.E
			or input.KeyCode == Enum.KeyCode.ButtonR2 then
			holding = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.E
			or input.KeyCode == Enum.KeyCode.ButtonR2 then
			holding = false
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		local view = State.view
		if not view or not Renderer.isReady() then
			return
		end
		local tool = Equipment.ToolById[view.equippedTool]
		if tool then
			Renderer.setMinNear(tool.radius)
		end
		local active = holding or view.settings.autoCollect
		if active and tool then
			accumulator += dt
			local interval = tool.perTick / tool.rate
			if accumulator >= interval then
				accumulator = math.min(accumulator - interval, interval)
				tick(tool, view)
			end
		else
			accumulator = math.min(accumulator + dt, 0.3) -- first grab on press feels instant
		end
		if os.clock() - lastSend >= 0.12 then
			flush()
		end
		-- lost packets / server silence: give items back after 3 s
		local now = os.clock()
		for id, t in pending do
			if now - t > 3 then
				pending[id] = nil
				pendingCount -= 1
				Renderer.restore(id)
			end
		end
	end)
end

return CollectorController
