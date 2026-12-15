--!strict
-- Compact collected-item state: 1 bit per item id, serialised as base64 for DataStores.
-- EDEN: 3456 chunks * 64 slots = 221,184 bits = 27.6 KB raw, ~37 KB base64 (DataStore limit is 4 MB).

export type Bitset = { buf: buffer, bits: number }

local Bitset = {}

function Bitset.new(bits: number): Bitset
	return { buf = buffer.create(math.ceil(bits / 8)), bits = bits }
end

function Bitset.get(s: Bitset, i: number): boolean
	if i < 0 or i >= s.bits then
		return false
	end
	local byte = buffer.readu8(s.buf, i // 8)
	return bit32.btest(byte, bit32.lshift(1, i % 8))
end

function Bitset.set(s: Bitset, i: number)
	if i < 0 or i >= s.bits then
		return
	end
	local o = i // 8
	buffer.writeu8(s.buf, o, bit32.bor(buffer.readu8(s.buf, o), bit32.lshift(1, i % 8)))
end

function Bitset.count(s: Bitset): number
	local n = 0
	for o = 0, buffer.len(s.buf) - 1 do
		local b = buffer.readu8(s.buf, o)
		while b > 0 do
			n += bit32.band(b, 1)
			b = bit32.rshift(b, 1)
		end
	end
	return n
end

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local ENC = {}
local DEC = {}
for i = 1, 64 do
	local ch = string.sub(ALPHABET, i, i)
	ENC[i - 1] = ch
	DEC[string.byte(ch)] = i - 1
end

function Bitset.toBase64(s: Bitset): string
	local len = buffer.len(s.buf)
	local out = table.create(math.ceil(len / 3) * 4)
	for o = 0, len - 1, 3 do
		local b1 = buffer.readu8(s.buf, o)
		local b2 = if o + 1 < len then buffer.readu8(s.buf, o + 1) else 0
		local b3 = if o + 2 < len then buffer.readu8(s.buf, o + 2) else 0
		local n = b1 * 65536 + b2 * 256 + b3
		table.insert(out, ENC[n // 262144])
		table.insert(out, ENC[(n // 4096) % 64])
		table.insert(out, if o + 1 < len then ENC[(n // 64) % 64] else "=")
		table.insert(out, if o + 2 < len then ENC[n % 64] else "=")
	end
	return table.concat(out)
end

-- Returns an empty bitset if the string is missing or malformed (never errors on bad save data).
function Bitset.fromBase64(str: string?, bits: number): Bitset
	local s = Bitset.new(bits)
	if type(str) ~= "string" or #str % 4 ~= 0 then
		return s
	end
	local len = buffer.len(s.buf)
	local o = 0
	for p = 1, #str, 4 do
		local c1, c2, c3, c4 = string.byte(str, p, p + 3)
		local d1, d2 = DEC[c1], DEC[c2]
		local d3 = if c3 == 61 then 0 else DEC[c3]
		local d4 = if c4 == 61 then 0 else DEC[c4]
		if d1 == nil or d2 == nil or d3 == nil or d4 == nil then
			return Bitset.new(bits)
		end
		local n = d1 * 262144 + d2 * 4096 + d3 * 64 + d4
		local bytes = { n // 65536, (n // 256) % 256, n % 256 }
		for k = 1, 3 do
			if o < len then
				buffer.writeu8(s.buf, o, bytes[k])
				o += 1
			end
		end
	end
	return s
end

return Bitset
