--!strict
-- Deterministic rubbish field for one planet. No item is stored anywhere: every item's type, position and
-- region is recomputed from (planet seed, chunk index, slot). Server and client build identical fields.
--
-- Item id = chunkIndex * maxPerChunk + slot. Ids are stable as long as the planet layout config is unchanged.

local Hash = require(script.Parent.Hash)
local SphereGrid = require(script.Parent.SphereGrid)
local RubbishConfig = require(script.Parent.Parent.Config.Rubbish)

type Vec = SphereGrid.Vec

export type Item = {
	id: number,
	chunk: number,
	typeIndex: number,
	dir: Vec, -- unit direction from planet center (surface normal on a smooth sphere)
	pos: Vec, -- world position on the smooth sphere surface
	yaw: number, -- radians, for visual variety
}

export type Field = {
	planet: any,
	g: number,
	maxPerChunk: number,
	chunkTotal: number,
	regionIds: { string },
	regionOfChunk: { number }, -- 0-based chunk -> 1-based region index (stored at [chunk + 1])
	countOfChunk: { number },
	centerDir: { Vec },
	regionTotals: { [string]: number },
	total: number,
	_cache: { [number]: { Item } },
	_cacheSize: number,
	_weights: { { cumulative: { number }, types: { number }, sum: number } },
}

local RubbishField = {}

local CACHE_LIMIT = 600

function RubbishField.new(planet: any): Field
	local g = planet.gridSize
	local n = SphereGrid.chunkCount(g)
	local anchors = {}
	local regionIds = {}
	local weights = {}
	for r, region in planet.regions do
		anchors[r] = SphereGrid.normalize(region.anchor)
		regionIds[r] = region.id
		local cumulative, types, sum = {}, {}, 0
		-- deterministic order: Rubbish.Types order, not pairs() order
		for ti, t in RubbishConfig.Types do
			local w = region.weights[t.id]
			if w and w > 0 then
				sum += w
				table.insert(cumulative, sum)
				table.insert(types, ti)
			end
		end
		weights[r] = { cumulative = cumulative, types = types, sum = sum }
	end

	local regionOfChunk, countOfChunk, centerDir = table.create(n, 0), table.create(n, 0), table.create(n) :: { Vec }
	local regionTotals: { [string]: number } = {}
	for _, id in regionIds do
		regionTotals[id] = 0
	end
	local total = 0
	for c = 0, n - 1 do
		local d = SphereGrid.chunkCenterDir(g, c)
		centerDir[c + 1] = d
		local best, bestDot = 1, -math.huge
		for r, a in anchors do
			local dd = SphereGrid.dot(d, a)
			if dd > bestDot then
				best, bestDot = r, dd
			end
		end
		regionOfChunk[c + 1] = best
		local count = 0
		if #anchors > 0 then
			local density = planet.regions[best].density
			local u = Hash.unit(Hash.mix(planet.seed, c, 1, planet.layoutVersion))
			count = math.clamp(math.floor(density * (0.55 + 0.9 * u) + 0.5), 0, planet.maxPerChunk)
		end
		countOfChunk[c + 1] = count
		total += count
		if #anchors > 0 then
			local rid = regionIds[best]
			regionTotals[rid] += count
		end
	end

	return {
		planet = planet,
		g = g,
		maxPerChunk = planet.maxPerChunk,
		chunkTotal = n,
		regionIds = regionIds,
		regionOfChunk = regionOfChunk,
		countOfChunk = countOfChunk,
		centerDir = centerDir,
		regionTotals = regionTotals,
		total = total,
		_cache = {},
		_cacheSize = 0,
		_weights = weights,
	}
end

function RubbishField.bitCount(f: Field): number
	return f.chunkTotal * f.maxPerChunk
end

function RubbishField.regionIdOfChunk(f: Field, chunk: number): string
	return f.regionIds[f.regionOfChunk[chunk + 1]]
end

function RubbishField.chunkItems(f: Field, chunk: number): { Item }
	local cached = f._cache[chunk]
	if cached then
		return cached
	end
	local planet = f.planet
	local count = f.countOfChunk[chunk + 1]
	local face, i, j = SphereGrid.decode(f.g, chunk)
	local a0, a1, b0, b1 = SphereGrid.cellBounds(f.g, i, j)
	local w = f._weights[f.regionOfChunk[chunk + 1]]
	local rng = Hash.rng(Hash.mix(planet.seed, chunk, 2, planet.layoutVersion))
	local items = table.create(count) :: { Item }
	local cx, cy, cz, radius = planet.center.x, planet.center.y, planet.center.z, planet.radius
	for k = 0, count - 1 do
		local a = a0 + (a1 - a0) * Hash.next(rng)
		local b = b0 + (b1 - b0) * Hash.next(rng)
		local d = SphereGrid.faceToDir(face, a, b)
		local pick = Hash.next(rng) * w.sum
		local typeIndex = w.types[#w.types]
		for idx, cum in w.cumulative do
			if pick < cum then
				typeIndex = w.types[idx]
				break
			end
		end
		local yaw = Hash.next(rng) * math.pi * 2
		items[k + 1] = {
			id = chunk * f.maxPerChunk + k,
			chunk = chunk,
			typeIndex = typeIndex,
			dir = d,
			pos = { x = cx + d.x * radius, y = cy + d.y * radius, z = cz + d.z * radius },
			yaw = yaw,
		}
	end
	if f._cacheSize >= CACHE_LIMIT then
		f._cache = {}
		f._cacheSize = 0
	end
	f._cache[chunk] = items
	f._cacheSize += 1
	return items
end

function RubbishField.item(f: Field, id: number): Item?
	if type(id) ~= "number" or id ~= id or id < 0 or id % 1 ~= 0 then
		return nil
	end
	local chunk = id // f.maxPerChunk
	local slot = id % f.maxPerChunk
	if chunk >= f.chunkTotal or slot >= f.countOfChunk[chunk + 1] then
		return nil
	end
	return RubbishField.chunkItems(f, chunk)[slot + 1]
end

-- 0-based chunk indices whose centers lie within `angle` radians of direction d (plus one cell of margin).
function RubbishField.chunksNear(f: Field, d: Vec, angle: number): { number }
	local cellAngle = (math.pi / 2) / f.g
	local minDot = math.cos(math.min(math.pi, angle + cellAngle * 0.75))
	local out = {}
	for c = 0, f.chunkTotal - 1 do
		if SphereGrid.dot(f.centerDir[c + 1], d) >= minDot then
			table.insert(out, c)
		end
	end
	return out
end

return RubbishField
