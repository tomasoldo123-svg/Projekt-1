--!strict
-- Cooperative counters, both built only from server-validated collections:
--   * together: pieces cleaned by everyone in THIS server since it started (live)
--   * community: pieces cleaned by ALL players of the game, ever (DataStore counter, flushed once a minute
--     per server, so it is at most ~1 minute behind and never double-counts a flush that failed).

local DataStoreService = game:GetService("DataStoreService")

local CommunityService = {}

local STORE = "CAEP_Community_v1"
local KEY = "cleaned_total"
local FLUSH_SECONDS = 60

local together = 0
local pending = 0 -- validated, not yet written to the global counter
local communityKnown = 0 -- last value read back from the DataStore
local store: DataStore? = nil

function CommunityService.add(n: number)
	together += n
	pending += n
end

function CommunityService.together(): number
	return together
end

-- Best live estimate: last stored global value + what this server hasn't flushed yet.
function CommunityService.community(): number
	return communityKnown + pending
end

local function flush()
	if not store then
		return
	end
	local amount = pending
	local ok, result = pcall(function()
		if amount <= 0 then
			return (store :: DataStore):GetAsync(KEY) -- just refresh other servers' progress
		end
		return (store :: DataStore):IncrementAsync(KEY, amount)
	end)
	if ok and type(result) == "number" then
		pending -= amount
		communityKnown = result
	end
end

function CommunityService.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE)
	end)
	if not ok then
		return -- Studio without API access: community counter stays local
	end
	store = result
	pcall(function()
		local v = (store :: DataStore):GetAsync(KEY)
		if type(v) == "number" then
			communityKnown = v
		end
	end)
	task.spawn(function()
		while true do
			task.wait(FLUSH_SECONDS)
			flush()
		end
	end)
	game:BindToClose(flush)
end

return CommunityService
