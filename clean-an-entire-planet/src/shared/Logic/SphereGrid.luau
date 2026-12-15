--!strict
-- Cube-sphere grid: 6 faces x G x G chunks covering a sphere with near-uniform cell areas
-- (tangent warp, area ratio ~1.4 between largest and smallest cell). Pure math, plain {x,y,z} tables.

local SphereGrid = {}

export type Vec = { x: number, y: number, z: number }

local QUARTER_PI = math.pi / 4

function SphereGrid.normalize(v: Vec): Vec
	local m = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
	if m < 1e-9 then
		return { x = 0, y = 1, z = 0 }
	end
	return { x = v.x / m, y = v.y / m, z = v.z / m }
end

function SphereGrid.dot(a: Vec, b: Vec): number
	return a.x * b.x + a.y * b.y + a.z * b.z
end

function SphereGrid.chunkCount(g: number): number
	return 6 * g * g
end

function SphereGrid.encode(g: number, face: number, i: number, j: number): number
	return face * g * g + j * g + i
end

function SphereGrid.decode(g: number, index: number): (number, number, number)
	local face = index // (g * g)
	local rem = index % (g * g)
	return face, rem % g, rem // g
end

-- (face, u, v) on the unit cube -> unnormalised cube point
local function facePoint(face: number, u: number, v: number): Vec
	if face == 0 then
		return { x = 1, y = v, z = -u }
	elseif face == 1 then
		return { x = -1, y = v, z = u }
	elseif face == 2 then
		return { x = u, y = 1, z = -v }
	elseif face == 3 then
		return { x = u, y = -1, z = v }
	elseif face == 4 then
		return { x = u, y = v, z = 1 }
	else
		return { x = -u, y = v, z = -1 }
	end
end

-- Warped face coords a,b in [-1,1] -> unit direction
function SphereGrid.faceToDir(face: number, a: number, b: number): Vec
	return SphereGrid.normalize(facePoint(face, math.tan(a * QUARTER_PI), math.tan(b * QUARTER_PI)))
end

-- Unit direction -> face, warped a, b
function SphereGrid.dirToFace(d: Vec): (number, number, number)
	local ax, ay, az = math.abs(d.x), math.abs(d.y), math.abs(d.z)
	local face, u, v
	if ax >= ay and ax >= az then
		if d.x > 0 then
			face, u, v = 0, -d.z / ax, d.y / ax
		else
			face, u, v = 1, d.z / ax, d.y / ax
		end
	elseif ay >= az then
		if d.y > 0 then
			face, u, v = 2, d.x / ay, -d.z / ay
		else
			face, u, v = 3, d.x / ay, d.z / ay
		end
	else
		if d.z > 0 then
			face, u, v = 4, d.x / az, d.y / az
		else
			face, u, v = 5, -d.x / az, d.y / az
		end
	end
	return face, math.atan(u) / QUARTER_PI, math.atan(v) / QUARTER_PI
end

function SphereGrid.dirToChunk(g: number, d: Vec): number
	local face, a, b = SphereGrid.dirToFace(d)
	local i = math.clamp(math.floor((a + 1) * 0.5 * g), 0, g - 1)
	local j = math.clamp(math.floor((b + 1) * 0.5 * g), 0, g - 1)
	return SphereGrid.encode(g, face, i, j)
end

-- Cell bounds in warped coords
function SphereGrid.cellBounds(g: number, i: number, j: number): (number, number, number, number)
	local step = 2 / g
	return -1 + i * step, -1 + (i + 1) * step, -1 + j * step, -1 + (j + 1) * step
end

function SphereGrid.chunkCenterDir(g: number, index: number): Vec
	local face, i, j = SphereGrid.decode(g, index)
	local a0, a1, b0, b1 = SphereGrid.cellBounds(g, i, j)
	return SphereGrid.faceToDir(face, (a0 + a1) * 0.5, (b0 + b1) * 0.5)
end

return SphereGrid
