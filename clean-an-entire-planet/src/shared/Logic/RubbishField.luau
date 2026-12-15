--!strict
-- Deterministic rubbish field for one planet. No item is stored anywhere: every item's type, position and
-- region is recomputed from (planet seed, chunk index, slot). Server and client build identical fields.
--
-- Exactly `planet.totalItems` items exist (EDEN: 1,000,000). They are allocated across chunks by weight
-- (region density x per-chunk noise) with the largest-remainder method, so the total is exact.
-- Item ids are DENSE: chunk c owns ids [chunkStart[c], chunkStart[c+1]). Ids run 0 .. totalItems-1.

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
	chunkTotal: number,
	regionIds: { string },
	regionOfChunk: { number }, -- [chunk + 1] -> 1-based region index
	countOfChunk: { number }, -- [chunk + 1] -> items in chunk
	chunkStart: { number }, -- [chunk + 1] -> first id; [chunkTotal + 1] = total
	centerDir: { Vec },
	regionTotals: { [string]: number },
	total: number,
	_cache: { [number]: { Item } },
	_cacheSize: number,
	_weights: { { cumulative: { number }, types: { number }, sum: number } },
}

local RubbishField = {}

local CACHE_LIMIT = 260 -- chunks (~70 items each) kept generated; server + client only touch nearby chunks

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

	local regionOfChunk = table.create(n, 0) :: { number }
	local centerDir = table.create(n) :: { Vec }
	local chunkWeight = table.create(n, 0) :: { number }
	local weightSum = 0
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
		if #anchors > 0 then
			local u = Hash.unit(Hash.mix(planet.seed, c, 1, planet.layoutVersion))
			local w = planet.regions[best].density * (0.55 + 0.9 * u)
			chunkWeight[c + 1] = w
			weightSum += w
		end
	end

	-- Exact allocation of totalItems (largest remainder, ties broken by chunk index).
	local countOfChunk = table.create(n, 0) :: { number }
	local total = 0
	if weightSum > 0 then
		local target = planet.totalItems
		local remainders = table.create(n) :: { { number } }
		local assigned = 0
		for c = 1, n do
			local exact = target * chunkWeight[c] / weightSum
			local base = math.floor(exact)
			countOfChunk[c] = base
			assigned += base
			remainders[c] = { exact - base, c }
		end
		table.sort(remainders, function(a: { number }, b: { number })
			if a[1] ~= b[1] then
				return a[1] > b[1]
			end
			return a[2] < b[2]
		end)
		for k = 1, target - assigned do
			local c = remainders[k][2]
			countOfChunk[c] += 1
		end
		total = target
	end

	local chunkStart = table.create(n + 1, 0) :: { number }
	local regionTotals: { [string]: number } = {}
	for _, id in regionIds do
		regionTotals[id] = 0
	end
	local running = 0
	for c = 1, n do
		assert(countOfChunk[c] <= planet.maxPerChunk, "chunk over maxPerChunk; raise the cap or lower density spread")
		chunkStart[c] = running
		running += countOfChunk[c]
		if #anchors > 0 then
			local rid = regionIds[regionOfChunk[c]]
			regionTotals[rid] += countOfChunk[c]
		end
	end
	chunkStart[n + 1] = running

	return {
		planet = planet,
		g = g,
		chunkTotal = n,
		regionIds = regionIds,
		regionOfChunk = regionOfChunk,
		countOfChunk = countOfChunk,
		chunkStart = chunkStart,
		centerDir = centerDir,
		regionTotals = regionTotals,
		total = total,
		_cache = {},
		_cacheSize = 0,
		_weights = weights,
	}
end

function RubbishField.bitCount(f: Field): number
	return f.total
end

function RubbishField.regionIdOfChunk(f: Field, chunk: number): string
	return f.regionIds[f.regionOfChunk[chunk + 1]]
end

-- Chunk that owns id (binary search over chunkStart). Assumes 0 <= id < total.
function RubbishField.chunkOf(f: Field, id: number): number
	local lo, hi = 1, f.chunkTotal
	local starts = f.chunkStart
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if starts[mid] <= id then
			lo = mid
		else
			hi = mid - 1
		end
	end
	return lo - 1
end

function RubbishField.chunkItems(f: Field, chunk: number): { Item }
	local cached = f._cache[chunk]
	if cached then
		return cached
	end
	local planet = f.planet
	local count = f.countOfChunk[chunk + 1]
	local first = f.chunkStart[chunk + 1]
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
			id = first + k,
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

function RubbishField.item(f: Field, id: any): Item?
	if type(id) ~= "number" or id ~= id or id < 0 or id >= f.total or id % 1 ~= 0 then
		return nil
	end
	local chunk = RubbishField.chunkOf(f, id)
	return RubbishField.chunkItems(f, chunk)[id - f.chunkStart[chunk + 1] + 1]
end

-- 0-based chunk indices whose centers lie within `angle` radians of direction d (plus a cell of margin).
function RubbishField.chunksNear(f: Field, d: Vec, angle: number): { number }
	local cellAngle = (math.pi / 2) / f.g
	local minDot = math.cos(math.min(math.pi, angle + cellAngle * 0.75))
	local out = {}
	local dirs = f.centerDir
	local dx, dy, dz = d.x, d.y, d.z
	for c = 1, f.chunkTotal do
		local cd = dirs[c]
		if cd.x * dx + cd.y * dy + cd.z * dz >= minDot then
			table.insert(out, c - 1)
		end
	end
	return out
end

return RubbishField
