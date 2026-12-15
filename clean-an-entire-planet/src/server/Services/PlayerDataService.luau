--!strict
-- Player persistence with session locking, autosave, retries and shutdown saving.
-- Uses its own DataStore name: it can never read or overwrite TINYVERSE data.
--
-- Stored value: { data = Profile, lock = { job = JobId, t = os.time() } | nil }
-- Collected-item bitsets live decoded in the session and are re-encoded into data.planets[*].bits on save.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ProfileSchema = require(Shared.Logic.ProfileSchema)
local Bitset = require(Shared.Logic.Bitset)
local Economy = require(Shared.Config.Economy)

local STORE_NAME = "CAEP_Players_v1"
local LOCK_EXPIRY = 600 -- seconds; autosave refreshes the lock well before this
local MAX_ATTEMPTS = 5

export type Session = {
	player: Player,
	key: string,
	profile: ProfileSchema.Profile,
	bits: { [string]: Bitset.Bitset },
	ephemeral: boolean, -- true when DataStores are unavailable (Studio without API access): nothing is saved
	released: boolean,
	saving: boolean,
	state: { [string]: any }, -- per-session runtime state owned by other services (buckets, timers)
}

local PlayerDataService = {}
local sessions: { [Player]: Session } = {}
local loadedCallbacks: { (Session) -> () } = {}
local beforeSaveCallbacks: { (Session) -> () } = {}

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[Data] DataStore unavailable, running ephemeral:", result)
	end
end

local function now(): number
	return os.time()
end

local function backoff(attempt: number)
	task.wait(math.min(8, 2 ^ (attempt - 1)))
end

-- Returns raw saved data (or nil for new player), "locked", or "error".
local function acquire(key: string): (string, any)
	if not store then
		return "error", nil
	end
	for attempt = 1, MAX_ATTEMPTS do
		local status, data = "error", nil
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(key, function(old)
				old = if type(old) == "table" then old else {}
				local lock = old.lock
				if type(lock) == "table" and lock.job ~= game.JobId and now() - (tonumber(lock.t) or 0) < LOCK_EXPIRY then
					status = "locked"
					return nil -- cancel the write
				end
				old.lock = { job = game.JobId, t = now() }
				status, data = "ok", old.data
				return old
			end)
		end)
		if ok and status == "ok" then
			return "ok", data
		end
		if not ok then
			warn(string.format("[Data] load attempt %d failed for %s: %s", attempt, key, tostring(err)))
		end
		backoff(attempt)
	end
	return "locked", nil
end

local function encodeBits(session: Session)
	for planetId, bits in session.bits do
		local save = session.profile.planets[planetId]
		if save then
			save.bits = Bitset.toBase64(bits)
		end
	end
end

-- Writes the profile. release = true clears the session lock (player leaving / shutdown).
local function write(session: Session, release: boolean): boolean
	if session.ephemeral or not store then
		return true
	end
	for _, cb in beforeSaveCallbacks do
		pcall(cb, session)
	end
	encodeBits(session)
	session.profile.lastJoin = now()
	for attempt = 1, MAX_ATTEMPTS do
		local stolen = false
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(session.key, function(old)
				old = if type(old) == "table" then old else {}
				local lock = old.lock
				if type(lock) == "table" and lock.job ~= game.JobId then
					stolen = true -- another server owns this profile now: never overwrite it
					return nil
				end
				old.data = session.profile
				old.lock = if release then nil else { job = game.JobId, t = now() }
				return old
			end)
		end)
		if ok then
			if stolen then
				warn("[Data] session lock lost for " .. session.key .. "; save skipped")
				return false
			end
			return true
		end
		warn(string.format("[Data] save attempt %d failed for %s: %s", attempt, session.key, tostring(err)))
		if attempt < MAX_ATTEMPTS then
			backoff(attempt)
		end
	end
	return false
end

local function onPlayerAdded(player: Player)
	local key = "u_" .. player.UserId
	local status, raw = acquire(key)
	if not player.Parent then
		-- left while loading: release the lock we may have taken
		if status == "ok" and store then
			pcall(function()
				(store :: DataStore):UpdateAsync(key, function(old)
					if type(old) == "table" and type(old.lock) == "table" and old.lock.job == game.JobId then
						old.lock = nil
						return old
					end
					return nil
				end)
			end)
		end
		return
	end
	local ephemeral = false
	if status == "locked" then
		player:Kick("Your progress is still being saved by another server. Please rejoin in a minute.")
		return
	elseif status == "error" then
		if RunService:IsStudio() then
			ephemeral = true
			warn("[Data] Studio without DataStore access: progress will NOT be saved this session.")
		else
			player:Kick("Could not load your progress. Please rejoin.")
			return
		end
	end
	local profile = ProfileSchema.migrate(raw, now())
	profile.sessions += 1
	local session: Session = {
		player = player,
		key = key,
		profile = profile,
		bits = {},
		ephemeral = ephemeral,
		released = false,
		saving = false,
		state = {},
	}
	sessions[player] = session
	for _, cb in loadedCallbacks do
		task.spawn(cb, session)
	end
end

local function onPlayerRemoving(player: Player)
	local session = sessions[player]
	if not session or session.released then
		return
	end
	session.released = true
	write(session, true)
	sessions[player] = nil
end

function PlayerDataService.get(player: Player): Session?
	return sessions[player]
end

function PlayerDataService.onLoaded(cb: (Session) -> ())
	table.insert(loadedCallbacks, cb)
	for _, s in sessions do
		task.spawn(cb, s)
	end
end

-- Called just before every save (e.g. to flush runtime counters into the profile).
function PlayerDataService.onBeforeSave(cb: (Session) -> ())
	table.insert(beforeSaveCallbacks, cb)
end

-- Immediate save keeping the lock. Used after purchases. Returns success.
function PlayerDataService.saveNow(player: Player): boolean
	local session = sessions[player]
	if not session then
		return false
	end
	return write(session, false)
end

function PlayerDataService.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end
	task.spawn(function()
		while true do
			task.wait(Economy.AutosaveSeconds)
			for _, session in sessions do
				if not session.released and not session.saving then
					session.saving = true
					task.spawn(function()
						write(session, false)
						session.saving = false
					end)
				end
			end
		end
	end)
	game:BindToClose(function()
		local pending = 0
		for player, session in sessions do
			if not session.released then
				session.released = true
				pending += 1
				task.spawn(function()
					write(session, true)
					pending -= 1
				end)
			end
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return PlayerDataService
