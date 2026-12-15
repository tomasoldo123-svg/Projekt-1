--!strict
-- Appearance persistence. Default backend: its own DataStore key per player, written with
-- UpdateAsync and retried with backoff. Appearance is cosmetic and small, so last-write-wins
-- is acceptable; it never touches inventory, progression or any other player data.
--
-- If TINYVERSE already has a profile system, plug it in instead of using a second store:
--   AppearanceStore.setBackend({
--       load = function(player) return Profiles.get(player).Appearance end,       -- table | nil
--       save = function(player, data) Profiles.get(player).Appearance = data end,
--   })

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

export type Backend = {
	load: (player: Player) -> any,
	save: (player: Player, data: any) -> (),
}

local AppearanceStore = {}

local STORE_NAME = "TV_ExplorerAppearance_v1"
local MAX_ATTEMPTS = 4

local store: DataStore? = nil
local function getStore(): DataStore?
	if store then
		return store
	end
	local ok, s = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = s
	elseif RunService:IsStudio() then
		warn("[TinyverseSuit] DataStore unavailable in Studio (enable API access to test saving).")
	end
	return store
end

local function withRetry<T>(label: string, fn: () -> T): (boolean, T?)
	local delay = 1
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn(string.format("[TinyverseSuit] %s failed (attempt %d/%d): %s", label, attempt, MAX_ATTEMPTS, tostring(result)))
		if attempt < MAX_ATTEMPTS then
			task.wait(delay)
			delay *= 2
		end
	end
	return false, nil
end

local function key(player: Player): string
	return "u_" .. player.UserId
end

local DataStoreBackend: Backend = {
	load = function(player: Player): any
		local s = getStore()
		if not s then
			return nil
		end
		local ok, data = withRetry("load appearance", function()
			return s:GetAsync(key(player))
		end)
		if not ok then
			error("load failed") -- caller must not treat a failed load as "new player"
		end
		return data
	end,
	save = function(player: Player, data: any)
		local s = getStore()
		if not s then
			return
		end
		withRetry("save appearance", function()
			s:UpdateAsync(key(player), function(_old)
				return data
			end)
			return true
		end)
	end,
}

local backend: Backend = DataStoreBackend

function AppearanceStore.setBackend(b: Backend)
	backend = b
end

-- Returns (ok, data). ok=false means the load failed: do not overwrite the saved appearance.
function AppearanceStore.load(player: Player): (boolean, any)
	local ok, data = pcall(backend.load, player)
	return ok, if ok then data else nil
end

function AppearanceStore.save(player: Player, data: any)
	local ok, err = pcall(backend.save, player, data)
	if not ok then
		warn("[TinyverseSuit] save error: " .. tostring(err))
	end
end

return AppearanceStore
