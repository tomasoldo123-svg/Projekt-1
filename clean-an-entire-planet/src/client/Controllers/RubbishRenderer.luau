--!strict
-- Client-side rubbish rendering for a 1,000,000-item planet. The server never replicates rubbish instances:
-- each client regenerates the planet deterministically and draws it in two levels of detail:
--   * NEAR  (radius ~28-55 studs, always >= tool reach + 12): every item as its own pooled part (~1-2k parts)
--   * FAR   (radius ~110-220 studs): one flat "litter carpet" tile per chunk whose look tracks how much rubbish
--           is left in that chunk — the planet reads as densely covered without drawing ~50k parts.
-- A chunk with nothing left gets a grass-and-flowers patch instead: cleaning is visible immediately.
--
-- Art hook: ReplicatedStorage.Assets.Rubbish.<TypeId> (MeshPart, pivot at base, Y up) replaces the
-- placeholder primitive; ReplicatedStorage.Assets.LitterCarpet (Part with a litter texture/decal) replaces
-- the far tile. Contract: docs/ASSET_CONTRACTS.md.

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

local QUALITY = {
	Low = { near = 28, far = 110 },
	Medium = { near = 40, far = 160 },
	High = { near = 55, far = 220 },
	Auto = { near = 40, far = 160 },
}

local planet: any
local field: any
local bits: Bitset.Bitset? = nil
local folder: Folder
local pools: { [number]: { BasePart } } = {}
local active: { [number]: { [number]: BasePart } } = {} -- NEAR chunks: chunk -> itemId -> part
local carpets: { [number]: BasePart } = {} -- FAR chunks: chunk -> tile
local carpetPool: { BasePart } = {}
local remaining: { [number]: number } = {} -- chunk -> uncollected count (lazily computed)
local patches: { [number]: Model } = {}
local hidden: { [number]: boolean } = {} -- pending collection (awaiting server)
local quality = QUALITY.Auto
local minNear = 0
local ready = false
local incoming: { [number]: string } = {}

local function c3(t: { r: number, g: number, b: number }): Color3
	return Color3.fromRGB(t.r, t.g, t.b)
end

local function surfaceFrame(d: { x: number, y: number, z: number }, lift: number): CFrame
	local up = Vector3.new(d.x, d.y, d.z)
	local ref = if math.abs(up.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local right = ref:Cross(up).Unit
	local back = right:Cross(up).Unit
	local center = Vector3.new(planet.center.x, planet.center.y, planet.center.z)
	return CFrame.fromMatrix(center + up * (planet.radius + lift), right, up, back)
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
	local base = surfaceFrame(item.dir, 0) - surfaceFrame(item.dir, 0).Position
		+ Vector3.new(item.pos.x, item.pos.y, item.pos.z)
	base = base * CFrame.Angles(0, item.yaw, 0)
	local lift = t.size.y * 0.5
	if t.shape == "Cylinder" then
		return base * CFrame.new(0, lift, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
	return base * CFrame.new(0, lift, 0)
end

local function chunkRemaining(chunk: number): number
	local r = remaining[chunk]
	if r == nil then
		local from, to = field.chunkStart[chunk + 1], field.chunkStart[chunk + 2]
		r = (to - from) - Bitset.countRange(bits :: Bitset.Bitset, from, to)
		remaining[chunk] = r
	end
	return r :: number
end

local function cellSize(): number
	return (math.pi / 2) * planet.radius / field.g
end

-- Restored patch -------------------------------------------------------------------------------------
local FLOWER_COLORS = { Color3.fromRGB(255, 235, 59), Color3.fromRGB(240, 98, 146), Color3.fromRGB(255, 255, 255), Color3.fromRGB(129, 212, 250) }
local function spawnPatch(chunk: number)
	if patches[chunk] then
		return
	end
	local base = surfaceFrame(field.centerDir[chunk + 1], 0.05)
	local model = Instance.new("Model")
	model.Name = "Restored_" .. chunk
	local size = cellSize()
	local grass = Instance.new("Part")
	grass.Shape = Enum.PartType.Cylinder
	grass.Size = Vector3.new(0.2, size * 1.3, size * 1.3)
	grass.CFrame = base * CFrame.Angles(0, 0, math.rad(90))
	grass.Color = Color3.fromRGB(106, 190, 48)
	grass.Material = Enum.Material.Grass
	grass.Anchored, grass.CanCollide, grass.CanQuery, grass.CastShadow = true, false, false, false
	grass.Parent = model
	local rng = Random.new(chunk)
	for _ = 1, 6 do
		local f = Instance.new("Part")
		f.Shape = Enum.PartType.Ball
		f.Size = Vector3.one * rng:NextNumber(0.5, 0.9)
		f.Color = FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)]
		f.Material = Enum.Material.SmoothPlastic
		f.CFrame = base * CFrame.new(rng:NextNumber(-0.45, 0.45) * size, 0.4, rng:NextNumber(-0.45, 0.45) * size)
		f.Anchored, f.CanCollide, f.CanQuery, f.CastShadow = true, false, false, false
		f.Parent = model
	end
	model.Parent = folder
	patches[chunk] = model
end

local function removePatch(chunk: number)
	local patch = patches[chunk]
	if patch then
		patch:Destroy()
		patches[chunk] = nil
	end
end

-- Far carpet -----------------------------------------------------------------------------------------
local DIRTY = Color3.fromRGB(120, 104, 78)
local CLEAN = Color3.fromRGB(106, 150, 60)

local function carpetLook(tile: BasePart, chunk: number)
	local total = field.countOfChunk[chunk + 1]
	local frac = if total > 0 then chunkRemaining(chunk) / total else 0
	tile.Color = CLEAN:Lerp(DIRTY, math.clamp(frac, 0, 1))
	tile.Transparency = 0.15 + 0.6 * (1 - frac)
end

local function showCarpet(chunk: number)
	if carpets[chunk] or chunkRemaining(chunk) == 0 then
		return
	end
	local tile: BasePart? = table.remove(carpetPool)
	if tile == nil then
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local custom = assets and assets:FindFirstChild("LitterCarpet")
		local t: BasePart = if custom and custom:IsA("BasePart") then custom:Clone() else Instance.new("Part")
		t.Anchored, t.CanCollide, t.CanQuery, t.CanTouch, t.CastShadow = true, false, false, false, false
		t.Material = Enum.Material.Pebble
		tile = t
	end
	assert(tile, "carpet tile")
	local size = cellSize()
	tile.Size = Vector3.new(size * 1.04, 0.3, size * 1.04)
	tile.CFrame = surfaceFrame(field.centerDir[chunk + 1], 0.12)
	carpetLook(tile :: BasePart, chunk)
	tile.Parent = folder
	carpets[chunk] = tile :: BasePart
end

local function hideCarpet(chunk: number)
	local tile = carpets[chunk]
	if tile then
		tile.Parent = nil
		table.insert(carpetPool, tile)
		carpets[chunk] = nil
	end
end

-- Near detail ----------------------------------------------------------------------------------------
local function showNear(chunk: number)
	if active[chunk] then
		return
	end
	hideCarpet(chunk)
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
end

local function hideNear(chunk: number)
	local parts = active[chunk]
	if not parts then
		return
	end
	for _, p in parts do
		RubbishRenderer.release(p)
	end
	active[chunk] = nil
end

local function focus(): (Vector3?, Vector3?)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pos = if root then root.Position else (Workspace.CurrentCamera and Workspace.CurrentCamera.Focus.Position)
	if not pos then
		return nil, nil
	end
	return pos, (pos - Vector3.new(planet.center.x, planet.center.y, planet.center.z)).Unit
end

local function refresh()
	local _, d = focus()
	if not d then
		return
	end
	local dv = { x = d.X, y = d.Y, z = d.Z }
	local nearR = math.max(quality.near, minNear)
	local wantNear, wantFar, wantPatch = {}, {}, {}
	for _, chunk in RubbishField.chunksNear(field, dv, nearR / planet.radius) do
		wantNear[chunk] = true
		wantPatch[chunk] = true
		showNear(chunk)
	end
	for _, chunk in RubbishField.chunksNear(field, dv, quality.far / planet.radius) do
		wantPatch[chunk] = true
		if not wantNear[chunk] then
			wantFar[chunk] = true
			showCarpet(chunk)
		end
	end
	for chunk in active do
		if not wantNear[chunk] then
			hideNear(chunk)
		end
	end
	for chunk in carpets do
		if not wantFar[chunk] then
			hideCarpet(chunk)
		end
	end
	for chunk in wantPatch do
		if chunkRemaining(chunk) == 0 then
			spawnPatch(chunk)
		end
	end
	for chunk in patches do
		if not wantPatch[chunk] then
			removePatch(chunk)
		end
	end
end

-- Items currently drawn within `radius` of `pos` (for the collector). Returns { {item, part, dist} }.
function RubbishRenderer.itemsNear(pos: Vector3, radius: number): { any }
	local out = {}
	if not ready then
		return out
	end
	local r2 = radius * radius
	local margin = cellSize() + radius
	for chunk, parts in active do
		local cd = field.centerDir[chunk + 1]
		local cpos = Vector3.new(planet.center.x + cd.x * planet.radius, planet.center.y + cd.y * planet.radius, planet.center.z + cd.z * planet.radius)
		if (cpos - pos).Magnitude <= margin then
			for _, item in RubbishField.chunkItems(field, chunk) do
				local p = parts[item.id]
				if p then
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
	local chunk = RubbishField.chunkOf(field, id)
	local parts = active[chunk]
	local p = parts and parts[id]
	if parts then
		parts[id] = nil
	end
	return p
end

function RubbishRenderer.confirm(id: number)
	hidden[id] = nil
	if bits and id >= 0 and id < field.total and not Bitset.get(bits, id) then
		Bitset.set(bits, id)
		local chunk = RubbishField.chunkOf(field, id)
		if remaining[chunk] then
			remaining[chunk] -= 1
		end
		local parts = active[chunk]
		if parts and parts[id] then -- late confirm after a timeout restore
			RubbishRenderer.release(parts[id])
			parts[id] = nil
		end
		if chunkRemaining(chunk) == 0 then
			spawnPatch(chunk)
			hideCarpet(chunk)
		elseif carpets[chunk] then
			carpetLook(carpets[chunk], chunk)
		end
	end
end

-- Server said no: show the item again.
function RubbishRenderer.restore(id: number)
	hidden[id] = nil
	local item = RubbishField.item(field, id)
	if not item then
		return
	end
	local parts = active[item.chunk]
	if parts and not parts[id] and not Bitset.get(bits :: Bitset.Bitset, id) then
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
	quality = QUALITY[q] or QUALITY.Auto
end

-- Near radius must always cover the equipped tool's reach.
function RubbishRenderer.setMinNear(toolRadius: number)
	minNear = toolRadius + 12
end

function RubbishRenderer.start()
	folder = Instance.new("Folder")
	folder.Name = "ClientRubbish"
	folder.Parent = Workspace
	Remotes.get("PlanetBits").OnClientEvent:Connect(function(planetId: string, part: number, partCount: number, data: string)
		incoming[part] = data
		for i = 1, partCount do
			if not incoming[i] then
				return
			end
		end
		local encoded = table.concat(incoming, "", 1, partCount)
		incoming = {}
		for chunk in active do
			hideNear(chunk)
		end
		for chunk in carpets do
			hideCarpet(chunk)
		end
		for chunk in patches do
			removePatch(chunk)
		end
		planet = Planets.ById[planetId]
		field = RubbishField.new(planet)
		bits = Bitset.decode(encoded, RubbishField.bitCount(field))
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
