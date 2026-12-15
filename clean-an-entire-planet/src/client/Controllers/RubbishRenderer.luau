--!strict
-- Client-side rubbish rendering. The server never replicates rubbish instances: each client regenerates
-- its planet deterministically and only draws chunks near the camera focus, from per-type object pools.
-- ~120k items exist on EDEN; ~1-2k are drawn at once (radius set by graphics quality).
--
-- Art hook: if ReplicatedStorage.Assets.Rubbish.<TypeId> exists (MeshPart or Model with PrimaryPart,
-- pivot at the base, Y up), it replaces the placeholder primitive. Contract: docs/ASSET_CONTRACTS.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Planets = require(Shared.Config.Planets)
local Rubbish = require(Shared.Config.Rubbish)
local RubbishField = require(Shared.Logic.RubbishField)
local Bitset = require(Shared.Logic.Bitset)
local Remotes = require(Shared.Net.Remotes)

local RubbishRenderer = {}

local VIEW_RADIUS = { Low = 70, Medium = 110, High = 150, Auto = 110 }

local planet: any
local field: any
local bits: Bitset.Bitset? = nil
local folder: Folder
local pools: { [number]: { BasePart } } = {}
local active: { [number]: { [number]: BasePart } } = {} -- chunk -> itemId -> part
local remaining: { [number]: number } = {} -- chunk -> uncollected count (lazily computed)
local restoredPatches: { [number]: Model } = {}
local hidden: { [number]: boolean } = {} -- pending collection (awaiting server)
local viewRadius = VIEW_RADIUS.Auto
local ready = false

local function c3(t: { r: number, g: number, b: number }): Color3
	return Color3.fromRGB(t.r, t.g, t.b)
end

local function makePart(typeIndex: number): BasePart
	local t = Rubbish.get(typeIndex)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local rubbishFolder = assets and assets:FindFirstChild("Rubbish")
	local custom = rubbishFolder and rubbishFolder:FindFirstChild(t.id)
	local p: BasePart
	if custom and custom:IsA("BasePart") then
		p = custom:Clone()
	else
		local part = Instance.new("Part")
		if t.shape == "Cylinder" then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(t.size.y, t.size.x, t.size.z) -- cylinder axis is X; we align X with the normal
		elseif t.shape == "Ball" then
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.one * t.size.x
		else
			part.Size = Vector3.new(t.size.x, t.size.y, t.size.z)
		end
		part.Color = c3(t.color)
		part.Material = if t.category == "Metal" then Enum.Material.Metal else Enum.Material.SmoothPlastic
		part:SetAttribute("Placeholder", true)
		p = part
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p:SetAttribute("TypeIndex", typeIndex)
	return p
end

local function acquire(typeIndex: number): BasePart
	local pool = pools[typeIndex]
	if pool and #pool > 0 then
		return table.remove(pool) :: BasePart
	end
	return makePart(typeIndex)
end

function RubbishRenderer.release(p: BasePart)
	p.Parent = nil
	p.Transparency = 0
	local ti = p:GetAttribute("TypeIndex") :: number
	pools[ti] = pools[ti] or {}
	table.insert(pools[ti], p)
end

function RubbishRenderer.itemCFrame(item: any): CFrame
	local t = Rubbish.get(item.typeIndex)
	local up = Vector3.new(item.dir.x, item.dir.y, item.dir.z)
	local ref = if math.abs(up.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local right = ref:Cross(up).Unit
	local back = right:Cross(up).Unit
	local base = CFrame.fromMatrix(Vector3.new(item.pos.x, item.pos.y, item.pos.z), right, up, back)
		* CFrame.Angles(0, item.yaw, 0)
	local lift = t.size.y * 0.5
	if t.shape == "Cylinder" then
		return base * CFrame.new(0, lift, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
	return base * CFrame.new(0, lift, 0)
end

local function chunkRemaining(chunk: number): number
	local r = remaining[chunk]
	if r == nil then
		r = 0
		local base = chunk * field.maxPerChunk
		for slot = 0, field.countOfChunk[chunk + 1] - 1 do
			if not Bitset.get(bits :: Bitset.Bitset, base + slot) then
				r += 1
			end
		end
		remaining[chunk] = r
	end
	return r :: number
end

-- Localised restoration: a cleaned chunk sprouts grass and flowers right away.
local FLOWER_COLORS = { Color3.fromRGB(255, 235, 59), Color3.fromRGB(240, 98, 146), Color3.fromRGB(255, 255, 255), Color3.fromRGB(129, 212, 250) }
local function spawnPatch(chunk: number)
	if restoredPatches[chunk] then
		return
	end
	local d = field.centerDir[chunk + 1]
	local up = Vector3.new(d.x, d.y, d.z)
	local center = Vector3.new(planet.center.x, planet.center.y, planet.center.z)
	local ref = if math.abs(up.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local right = ref:Cross(up).Unit
	local back = right:Cross(up).Unit
	local base = CFrame.fromMatrix(center + up * (planet.radius + 0.05), right, up, back)
	local model = Instance.new("Model")
	model.Name = "Restored_" .. chunk
	local cellSize = (math.pi / 2) * planet.radius / field.g
	local grass = Instance.new("Part")
	grass.Shape = Enum.PartType.Cylinder
	grass.Size = Vector3.new(0.2, cellSize * 1.25, cellSize * 1.25)
	grass.CFrame = base * CFrame.Angles(0, 0, math.rad(90))
	grass.Color = Color3.fromRGB(106, 190, 48)
	grass.Material = Enum.Material.Grass
	grass.Anchored, grass.CanCollide, grass.CanQuery, grass.CastShadow = true, false, false, false
	grass.Parent = model
	local rng = Random.new(chunk)
	for _ = 1, 8 do
		local f = Instance.new("Part")
		f.Shape = Enum.PartType.Ball
		f.Size = Vector3.one * rng:NextNumber(0.5, 0.9)
		f.Color = FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)]
		f.Material = Enum.Material.SmoothPlastic
		f.CFrame = base * CFrame.new(rng:NextNumber(-0.45, 0.45) * cellSize, 0.4, rng:NextNumber(-0.45, 0.45) * cellSize)
		f.Anchored, f.CanCollide, f.CanQuery, f.CastShadow = true, false, false, false
		f.Parent = model
	end
	model.Parent = folder
	restoredPatches[chunk] = model
end

local function showChunk(chunk: number)
	if active[chunk] then
		return
	end
	local parts = {}
	active[chunk] = parts
	for _, item in RubbishField.chunkItems(field, chunk) do
		if not Bitset.get(bits :: Bitset.Bitset, item.id) and not hidden[item.id] then
			local p = acquire(item.typeIndex)
			p.CFrame = RubbishRenderer.itemCFrame(item)
			p.Parent = folder
			parts[item.id] = p
		end
	end
	if chunkRemaining(chunk) == 0 then
		spawnPatch(chunk)
	end
end

local function hideChunk(chunk: number)
	local parts = active[chunk]
	if not parts then
		return
	end
	for _, p in parts do
		RubbishRenderer.release(p)
	end
	active[chunk] = nil
	local patch = restoredPatches[chunk]
	if patch then
		patch:Destroy()
		restoredPatches[chunk] = nil
	end
end

local function focusDir(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pos = if root then root.Position else (Workspace.CurrentCamera and Workspace.CurrentCamera.Focus.Position)
	if not pos then
		return nil
	end
	return (pos - Vector3.new(planet.center.x, planet.center.y, planet.center.z)).Unit
end

local function refresh()
	local d = focusDir()
	if not d then
		return
	end
	local want = {}
	for _, chunk in RubbishField.chunksNear(field, { x = d.X, y = d.Y, z = d.Z }, viewRadius / planet.radius) do
		want[chunk] = true
		showChunk(chunk)
	end
	for chunk in active do
		if not want[chunk] then
			hideChunk(chunk)
		end
	end
end

-- Items currently drawn within `radius` of `pos` (for the collector). Returns { {item, part, dist} }.
function RubbishRenderer.itemsNear(pos: Vector3, radius: number): { any }
	local out = {}
	local r2 = radius * radius
	local margin = (math.pi / 2) * planet.radius / field.g + radius
	for chunk, parts in active do
		local cd = field.centerDir[chunk + 1]
		local cpos = Vector3.new(planet.center.x + cd.x * planet.radius, planet.center.y + cd.y * planet.radius, planet.center.z + cd.z * planet.radius)
		if (cpos - pos).Magnitude <= margin then
			for id, p in parts do
				local item = RubbishField.item(field, id)
				if item then
					local dx, dy, dz = item.pos.x - pos.X, item.pos.y - pos.Y, item.pos.z - pos.Z
					local dist2 = dx * dx + dy * dy + dz * dz
					if dist2 <= r2 then
						table.insert(out, { item = item, part = p, dist = math.sqrt(dist2) })
					end
				end
			end
		end
	end
	return out
end

-- Detach an item's part for the attraction animation; the caller releases it afterwards.
function RubbishRenderer.take(id: number): BasePart?
	hidden[id] = true
	local chunk = id // field.maxPerChunk
	local parts = active[chunk]
	local p = parts and parts[id]
	if parts then
		parts[id] = nil
	end
	return p
end

function RubbishRenderer.confirm(id: number)
	hidden[id] = nil
	if bits and not Bitset.get(bits, id) then
		Bitset.set(bits, id)
		local chunk = id // field.maxPerChunk
		if remaining[chunk] then
			remaining[chunk] -= 1
		end
		local parts = active[chunk]
		if parts and parts[id] then -- late confirm after a timeout restore
			RubbishRenderer.release(parts[id])
			parts[id] = nil
		end
		if active[chunk] and chunkRemaining(chunk) == 0 then
			spawnPatch(chunk)
		end
	end
end

-- Server said no: show the item again.
function RubbishRenderer.restore(id: number)
	hidden[id] = nil
	local chunk = id // field.maxPerChunk
	local parts = active[chunk]
	local item = RubbishField.item(field, id)
	if parts and item and not parts[id] then
		local p = acquire(item.typeIndex)
		p.CFrame = RubbishRenderer.itemCFrame(item)
		p.Parent = folder
		parts[id] = p
	end
end

function RubbishRenderer.isReady(): boolean
	return ready
end

function RubbishRenderer.planet()
	return planet, field
end

function RubbishRenderer.setQuality(q: string)
	viewRadius = VIEW_RADIUS[q] or VIEW_RADIUS.Auto
end

function RubbishRenderer.start()
	folder = Instance.new("Folder")
	folder.Name = "ClientRubbish"
	folder.Parent = Workspace
	Remotes.get("PlanetBits").OnClientEvent:Connect(function(planetId: string, encoded: string)
		for chunk in active do
			hideChunk(chunk)
		end
		planet = Planets.ById[planetId]
		field = RubbishField.new(planet)
		bits = Bitset.fromBase64(encoded, RubbishField.bitCount(field))
		remaining = {}
		hidden = {}
		ready = true
		refresh()
	end)
	task.spawn(function()
		while true do
			task.wait(0.35)
			if ready then
				refresh()
			end
		end
	end)
end

return RubbishRenderer
