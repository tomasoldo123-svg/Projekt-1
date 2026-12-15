--!strict
-- Server-authoritative validation of a batch of collection requests. Pure (no Roblox APIs) so every
-- exploit case is covered by tests/run.luau. The server passes in the live state it owns.
--
-- Checks per id: well-formed, exists, not already collected, not duplicated within the batch,
-- region unlocked, weight class allowed by tool, within reach, storage space, rate budget.

local RubbishField = require(script.Parent.RubbishField)
local Bitset = require(script.Parent.Bitset)
local Rubbish = require(script.Parent.Parent.Config.Rubbish)
local Economy = require(script.Parent.Parent.Config.Economy)

local CollectValidator = {}

export type Bucket = { tokens: number, last: number, rate: number, burst: number }

function CollectValidator.newBucket(rate: number, now: number): Bucket
	local r = rate * Economy.Validation.RateSlack
	local burst = math.max(2, rate * Economy.Validation.BurstSeconds)
	return { tokens = burst, last = now, rate = r, burst = burst }
end

function CollectValidator.setRate(b: Bucket, rate: number)
	b.rate = rate * Economy.Validation.RateSlack
	b.burst = math.max(2, rate * Economy.Validation.BurstSeconds)
end

local function refill(b: Bucket, now: number)
	local dt = math.max(0, now - b.last)
	b.tokens = math.min(b.burst, b.tokens + dt * b.rate)
	b.last = now
end

export type Context = {
	field: any,
	bits: Bitset.Bitset,
	rootPos: { x: number, y: number, z: number },
	tool: any, -- Config.Equipment Tool
	freeSpace: number,
	bucket: Bucket,
	now: number,
	isRegionOpen: (regionId: string) -> boolean,
}

export type Result = { accepted: { any }, rejected: { [string]: number } }

function CollectValidator.validate(ids: any, ctx: Context): Result
	local result: Result = { accepted = {}, rejected = {} }
	local function reject(reason: string)
		result.rejected[reason] = (result.rejected[reason] or 0) + 1
	end
	if type(ids) ~= "table" then
		reject("BadPayload")
		return result
	end
	if #ids > Economy.Validation.MaxIdsPerRequest then
		reject("TooMany")
		return result
	end
	refill(ctx.bucket, ctx.now)
	local reach = ctx.tool.radius + Economy.Validation.DistanceSlack
	local reach2 = reach * reach
	local seen: { [number]: boolean } = {}
	local space = ctx.freeSpace
	for _, id in ids do
		local item = RubbishField.item(ctx.field, id)
		if not item then
			reject("Invalid")
		elseif seen[item.id] then
			reject("Duplicate")
		elseif Bitset.get(ctx.bits, item.id) then
			reject("AlreadyCollected")
		else
			seen[item.id] = true
			local t = Rubbish.get(item.typeIndex)
			local dx = item.pos.x - ctx.rootPos.x
			local dy = item.pos.y - ctx.rootPos.y
			local dz = item.pos.z - ctx.rootPos.z
			if not ctx.isRegionOpen(RubbishField.regionIdOfChunk(ctx.field, item.chunk)) then
				reject("RegionLocked")
			elseif t.weightClass > ctx.tool.maxWeightClass then
				reject("TooHeavy")
			elseif dx * dx + dy * dy + dz * dz > reach2 then
				reject("TooFar")
			elseif space <= 0 then
				reject("StorageFull")
			elseif ctx.bucket.tokens < 1 then
				reject("RateLimited")
			else
				ctx.bucket.tokens -= 1
				space -= 1
				table.insert(result.accepted, item)
			end
		end
	end
	return result
end

return CollectValidator
