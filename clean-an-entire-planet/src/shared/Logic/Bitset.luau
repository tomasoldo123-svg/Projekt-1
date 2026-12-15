--!strict
-- Compact collected-item state: 1 bit per item id.
-- EDEN: 1,000,000 bits = 125,000 bytes raw. Saved/sent with run-length compression ("R1:" format):
-- runs of all-clean or all-dirty bytes collapse to a few bytes, so a fresh planet or a finished planet is
-- tiny, and real play (players clean area by area, ids are contiguous per chunk) compresses well.
-- Worst case (random pattern) ~170 KB of base64, well under the 4 MB DataStore value limit.

export type Bitset = { buf: buffer, bits: number }

local Bitset = {}

local POP = table.create(256, 0)
for b = 0, 255 do
	local n, x = 0, b
	while x > 0 do
		n += bit32.band(x, 1)
		x = bit32.rshift(x, 1)
	end
	POP[b + 1] = n
end

function Bitset.new(bits: number): Bitset
	return { buf = buffer.create(math.max(1, math.ceil(bits / 8))), bits = bits }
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

-- Number of set bits in [from, to) — fast: whole bytes use a popcount table.
function Bitset.countRange(s: Bitset, from: number, to: number): number
	from = math.max(0, from)
	to = math.min(s.bits, to)
	local n = 0
	local i = from
	while i < to and i % 8 ~= 0 do
		if Bitset.get(s, i) then
			n += 1
		end
		i += 1
	end
	while i + 8 <= to do
		n += POP[buffer.readu8(s.buf, i // 8) + 1]
		i += 8
	end
	while i < to do
		if Bitset.get(s, i) then
			n += 1
		end
		i += 1
	end
	return n
end

function Bitset.count(s: Bitset): number
	return Bitset.countRange(s, 0, s.bits)
end

-- base64 ---------------------------------------------------------------------------------------
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local ENC = {}
local DEC = {}
for i = 1, 64 do
	local ch = string.sub(ALPHABET, i, i)
	ENC[i - 1] = ch
	DEC[string.byte(ch)] = i - 1
end

local function b64encode(buf: buffer, len: number): string
	local out = table.create(math.ceil(len / 3) * 4)
	for o = 0, len - 1, 3 do
		local b1 = buffer.readu8(buf, o)
		local b2 = if o + 1 < len then buffer.readu8(buf, o + 1) else 0
		local b3 = if o + 2 < len then buffer.readu8(buf, o + 2) else 0
		local n = b1 * 65536 + b2 * 256 + b3
		table.insert(out, ENC[n // 262144])
		table.insert(out, ENC[(n // 4096) % 64])
		table.insert(out, if o + 1 < len then ENC[(n // 64) % 64] else "=")
		table.insert(out, if o + 2 < len then ENC[n % 64] else "=")
	end
	return table.concat(out)
end

-- Returns buffer and length, or nil on malformed input.
local function b64decode(str: string, from: number): (buffer?, number)
	local len = #str - from + 1
	if len < 0 or len % 4 ~= 0 then
		return nil, 0
	end
	local out = buffer.create(math.max(1, len // 4 * 3))
	local o = 0
	for p = from, #str, 4 do
		local c1, c2, c3, c4 = string.byte(str, p, p + 3)
		local d1, d2 = DEC[c1], DEC[c2]
		local d3 = if c3 == 61 then 0 else DEC[c3]
		local d4 = if c4 == 61 then 0 else DEC[c4]
		if d1 == nil or d2 == nil or d3 == nil or d4 == nil then
			return nil, 0
		end
		local n = d1 * 262144 + d2 * 4096 + d3 * 64 + d4
		buffer.writeu8(out, o, n // 65536)
		o += 1
		if c3 ~= 61 then
			buffer.writeu8(out, o, (n // 256) % 256)
			o += 1
		end
		if c4 ~= 61 then
			buffer.writeu8(out, o, n % 256)
			o += 1
		end
	end
	return out, o
end

-- Plain base64 of the raw bytes (legacy format, kept for reading old saves).
function Bitset.toBase64(s: Bitset): string
	return b64encode(s.buf, buffer.len(s.buf))
end

-- Run-length compressed ------------------------------------------------------------------------
-- Token stream: 0 <varint n> = n zero bytes; 1 <varint n> = n 0xFF bytes; 2 <varint n> <n bytes> = literal.
local function writeVarint(out: { number }, n: number)
	while n >= 128 do
		table.insert(out, n % 128 + 128)
		n //= 128
	end
	table.insert(out, n)
end

function Bitset.encode(s: Bitset): string
	local len = buffer.len(s.buf)
	local out: { number } = {}
	local i = 0
	while i < len do
		local b = buffer.readu8(s.buf, i)
		if b == 0 or b == 255 then
			local j = i
			while j < len and buffer.readu8(s.buf, j) == b do
				j += 1
			end
			table.insert(out, if b == 0 then 0 else 1)
			writeVarint(out, j - i)
			i = j
		else
			-- literal until a run of >= 3 uniform 0x00/0xFF bytes starts
			local j = i
			while j < len do
				local v = buffer.readu8(s.buf, j)
				if (v == 0 or v == 255) and j + 2 < len and buffer.readu8(s.buf, j + 1) == v and buffer.readu8(s.buf, j + 2) == v then
					break
				end
				j += 1
			end
			table.insert(out, 2)
			writeVarint(out, j - i)
			for k = i, j - 1 do
				table.insert(out, buffer.readu8(s.buf, k))
			end
			i = j
		end
	end
	local packed = buffer.create(math.max(1, #out))
	for k, v in out do
		buffer.writeu8(packed, k - 1, v)
	end
	return "R1:" .. b64encode(packed, #out)
end

-- Accepts "R1:" compressed, legacy plain base64, nil or garbage. Never errors: bad data -> empty set.
function Bitset.decode(str: string?, bits: number): Bitset
	local s = Bitset.new(bits)
	if type(str) ~= "string" or str == "" then
		return s
	end
	local len = buffer.len(s.buf)
	if string.sub(str, 1, 3) == "R1:" then
		local packed, plen = b64decode(str, 4)
		if not packed then
			return s
		end
		local p, o = 0, 0
		local function varint(): number?
			local n, mul = 0, 1
			while p < plen do
				local v = buffer.readu8(packed :: buffer, p)
				p += 1
				n += (v % 128) * mul
				if v < 128 then
					return n
				end
				mul *= 128
			end
			return nil
		end
		while p < plen do
			local tag = buffer.readu8(packed, p)
			p += 1
			local n = varint()
			if n == nil or o + n > len or tag > 2 then
				return Bitset.new(bits)
			end
			if tag == 1 then
				buffer.fill(s.buf, o, 255, n)
			elseif tag == 2 then
				if p + n > plen then
					return Bitset.new(bits)
				end
				buffer.copy(s.buf, o, packed, p, n)
				p += n
			end
			o += n
		end
		return s
	end
	local raw, rlen = b64decode(str, 1)
	if not raw then
		return s
	end
	buffer.copy(s.buf, 0, raw, 0, math.min(rlen, len))
	return s
end

-- Back-compat names
Bitset.fromBase64 = Bitset.decode

return Bitset
