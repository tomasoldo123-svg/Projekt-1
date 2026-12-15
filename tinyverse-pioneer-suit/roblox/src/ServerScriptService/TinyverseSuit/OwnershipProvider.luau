--!strict
-- Who owns which cosmetic. Default-unlock content is owned by everyone; everything else is
-- resolved through a hook the gameplay / progression owner installs, so this module never
-- duplicates the existing progression, research or achievement data.
--
-- Integration (from the progression system, server side):
--   local Ownership = require(ServerScriptService.TinyverseSuit.OwnershipProvider)
--   Ownership.setResolver(function(player, unlock) -- unlock = { kind, key, text }
--       return MyProgression.hasMilestone(player, unlock.key)
--   end)
--   Ownership.notifyChanged(player)  -- after granting something, refreshes the client UI
--
-- Until a resolver is installed, a player attribute "TV_Unlock_<key>" = true also grants
-- the unlock (handy for testing and for simple achievement scripts).
--
-- Premium cosmetics: intentionally unresolvable here. No product is sold or granted until the
-- project owner approves the monetization plan; premium items never grant stats.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.TinyverseSuit.SuitCatalog)

type Unlock = Catalog.Unlock
type Resolver = (player: Player, unlock: Unlock) -> boolean

local Ownership = {}

local resolver: Resolver? = nil
local changed = Instance.new("BindableEvent")
Ownership.Changed = changed.Event

function Ownership.setResolver(fn: Resolver)
	resolver = fn
end

function Ownership.notifyChanged(player: Player)
	changed:Fire(player)
end

local function hasUnlock(player: Player, unlock: Unlock): boolean
	if unlock.kind == "default" then
		return true
	end
	if unlock.kind == "premium" then
		return false
	end
	if unlock.key and player:GetAttribute("TV_Unlock_" .. unlock.key) == true then
		return true
	end
	if resolver then
		local ok, result = pcall(resolver, player, unlock)
		return ok and result == true
	end
	return false
end

-- owns(kind, id) for AppearanceSchema.sanitize
function Ownership.forPlayer(player: Player): (string, string) -> boolean
	return function(kind: string, id: string): boolean
		if kind == "item" then
			local it = Catalog.Items[id]
			return it ~= nil and hasUnlock(player, it.unlock)
		elseif kind == "visor" then
			local v = Catalog.findVisor(id)
			return v ~= nil and hasUnlock(player, v.unlock)
		elseif kind == "emblem" then
			local e = Catalog.findEmblem(id)
			return e ~= nil and hasUnlock(player, e.unlock)
		elseif kind == "color" or kind == "finish" then
			return true
		end
		return false
	end
end

-- Snapshot for the client UI: { ["item:Pioneer_Helmet"] = true, ["visor:gold"] = true, ... }
function Ownership.snapshot(player: Player): { [string]: boolean }
	local owns = Ownership.forPlayer(player)
	local out = {}
	for id in Catalog.Items do
		if owns("item", id) then
			out["item:" .. id] = true
		end
	end
	for _, v in Catalog.Visors do
		if owns("visor", v.id) then
			out["visor:" .. v.id] = true
		end
	end
	for _, e in Catalog.Emblems do
		if owns("emblem", e.id) then
			out["emblem:" .. e.id] = true
		end
	end
	return out
end

return Ownership
