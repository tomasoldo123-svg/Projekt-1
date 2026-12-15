--!strict
-- Player save schema, defaults and migrations. Pure: tested outside Roblox.
-- Stored in its own DataStore (see server PlayerDataService) — never shares keys with TINYVERSE.

local ProfileSchema = {}

ProfileSchema.Version = 2

export type PlanetSave = {
	bits: string, -- Bitset.encode() of collected item ids (run-length compressed)
	layoutVersion: number,
	regionCollected: { [string]: number },
	stagesPaid: { [string]: number }, -- highest restoration stage already rewarded per region
	completed: boolean,
	cleaned: number, -- validated pieces cleaned on this planet (= set bits); the headline counter
	milestones: { [string]: boolean }, -- "1000" = true once granted
	completedAt: number?,
}

export type Profile = {
	version: number,
	credits: number,
	lifetimeCredits: number,
	tools: { [string]: boolean },
	equippedTool: string,
	storage: { [string]: boolean },
	equippedStorage: string,
	inventory: { [string]: number }, -- rubbish type id -> count carried
	inventoryCount: number,
	currentPlanet: string,
	planets: { [string]: PlanetSave },
	stats: { collected: number, recycled: number, recycleTrips: number, discoveries: number, regionsRestored: number,
		bestRate: number, playSeconds: number },
	unlockedPlanets: { [string]: boolean },
	missions: { index: number, progress: number },
	cosmetics: { owned: { [string]: boolean }, equipped: { [string]: string } },
	achievements: { [string]: boolean },
	discoveries: { [string]: boolean },
	settings: { music: number, sfx: number, reducedMotion: boolean, graphics: string, autoCollect: boolean },
	receipts: { string }, -- processed PurchaseIds, newest last, capped
	firstJoin: number,
	lastJoin: number,
	sessions: number,
	tutorialDone: boolean,
}

function ProfileSchema.default(now: number): Profile
	return {
		version = ProfileSchema.Version,
		credits = 0,
		lifetimeCredits = 0,
		tools = { BasicPicker = true },
		equippedTool = "BasicPicker",
		storage = { SmallBag = true },
		equippedStorage = "SmallBag",
		inventory = {},
		inventoryCount = 0,
		currentPlanet = "EDEN",
		planets = {},
		stats = { collected = 0, recycled = 0, recycleTrips = 0, discoveries = 0, regionsRestored = 0, bestRate = 0, playSeconds = 0 },
		unlockedPlanets = { EDEN = true },
		missions = { index = 1, progress = 0 },
		cosmetics = { owned = {}, equipped = {} },
		achievements = {},
		discoveries = {},
		settings = { music = 0.6, sfx = 0.8, reducedMotion = false, graphics = "Auto", autoCollect = false },
		receipts = {},
		firstJoin = now,
		lastJoin = now,
		sessions = 0,
		tutorialDone = false,
	}
end

function ProfileSchema.newPlanetSave(layoutVersion: number): PlanetSave
	return { bits = "", layoutVersion = layoutVersion, regionCollected = {}, stagesPaid = {}, completed = false, cleaned = 0, milestones = {} }
end

-- Fill any missing keys from defaults (recursively for plain tables), keep existing values.
local function fill(target: any, defaults: any)
	for k, v in defaults do
		if target[k] == nil then
			if type(v) == "table" then
				target[k] = table.clone(v)
				fill(target[k], v)
			else
				target[k] = v
			end
		elseif type(v) == "table" and type(target[k]) == "table" and next(v) ~= nil then
			fill(target[k], v)
		end
	end
end

-- Accepts anything loaded from a DataStore (nil, corrupt, old versions) and returns a valid Profile.
function ProfileSchema.migrate(raw: any, now: number): Profile
	if type(raw) ~= "table" then
		return ProfileSchema.default(now)
	end
	local data = raw
	local v = tonumber(data.version) or 0
	-- Version steps go here, in order. Example for the future:
	-- v2: EDEN became the 1,000,000-item planet (layoutVersion 2). Old planet saves are dropped by the
	-- layoutVersion check in GameplayService; nothing else to convert. (No v1 build was ever released.)
	if v < 2 then
		v = 2
	end
	if v > ProfileSchema.Version then
		-- Saved by a newer server build: keep it, do not downgrade fields we don't know.
		v = data.version
	end
	fill(data, ProfileSchema.default(now))
	data.version = math.max(v, ProfileSchema.Version)
	if type(data.credits) ~= "number" or data.credits ~= data.credits or data.credits < 0 then
		data.credits = 0
	end
	return data :: Profile
end

ProfileSchema.ReceiptCap = 200

function ProfileSchema.hasReceipt(p: Profile, purchaseId: string): boolean
	return table.find(p.receipts, purchaseId) ~= nil
end

function ProfileSchema.addReceipt(p: Profile, purchaseId: string)
	table.insert(p.receipts, purchaseId)
	while #p.receipts > ProfileSchema.ReceiptCap do
		table.remove(p.receipts, 1)
	end
end

return ProfileSchema
