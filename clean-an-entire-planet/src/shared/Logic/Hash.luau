--!strict
-- Deterministic 32-bit hashing and a tiny PRNG. Identical results on server, client and the test runner
-- (Roblox's Random is not available outside Roblox, and we need cross-environment determinism).

local Hash = {}

local TWO32 = 4294967296

-- 32-bit multiply without losing precision in doubles.
local function mul32(a: number, b: number): number
	local alo, ahi = a % 65536, a // 65536
	local blo, bhi = b % 65536, b // 65536
	return (((ahi * blo + alo * bhi) % 65536) * 65536 + alo * blo) % TWO32
end
Hash.mul32 = mul32

-- murmur3 finaliser
local function fmix(h: number): number
	h = bit32.bxor(h, bit32.rshift(h, 16))
	h = mul32(h, 0x85EBCA6B)
	h = bit32.bxor(h, bit32.rshift(h, 13))
	h = mul32(h, 0xC2B2AE35)
	h = bit32.bxor(h, bit32.rshift(h, 16))
	return h
end

-- Combine up to four integers into one well-mixed u32.
function Hash.mix(a: number, b: number?, c: number?, d: number?): number
	local h = fmix(bit32.bxor(a % TWO32, 0x9E3779B9))
	h = fmix(bit32.bxor(h, mul32((b or 0) % TWO32 + 1, 0x27D4EB2F)))
	h = fmix(bit32.bxor(h, mul32((c or 0) % TWO32 + 1, 0x165667B1)))
	h = fmix(bit32.bxor(h, mul32((d or 0) % TWO32 + 1, 0x61C88647)))
	return h
end

-- Uniform float in [0, 1) from a hash.
function Hash.unit(h: number): number
	return h / TWO32
end

export type Rng = { state: number }

function Hash.rng(seed: number): Rng
	local s = fmix(seed % TWO32)
	if s == 0 then
		s = 0x6D2B79F5
	end
	return { state = s }
end

-- xorshift32
function Hash.next(r: Rng): number
	local x = r.state
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	r.state = x
	return x / TWO32
end

return Hash
