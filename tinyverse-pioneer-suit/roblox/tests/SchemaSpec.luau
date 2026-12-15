--!strict
-- Pure-logic tests for SuitCatalog + AppearanceSchema. Run with tests/run.py (standalone Luau,
-- Roblox types shimmed) or from any TestEZ-style runner by requiring the two modules.
return function(Catalog: any, Schema: any, check: (boolean, string) -> ())
	local function ownsAll(_k: string, _id: string): boolean
		return true
	end
	local function ownsDefault(kind: string, id: string): boolean
		if kind == "item" then
			local it = Catalog.Items[id]
			return it ~= nil and it.unlock.kind == "default"
		elseif kind == "visor" then
			local v = Catalog.findVisor(id)
			return v ~= nil and v.unlock.kind == "default"
		elseif kind == "emblem" then
			local e = Catalog.findEmblem(id)
			return e ~= nil and e.unlock.kind == "default"
		end
		return true
	end

	-- defaults are valid and stable
	local d = Schema.default()
	check(Schema.equal(Schema.sanitize(d, ownsDefault), d), "default survives sanitize")

	-- garbage input never errors and yields the default
	for _, junk in { nil, 5, "x", { helmet = 12, primary = {}, accessories = "no" }, { v = 999 } } :: { any } do
		local ok, out = pcall(Schema.sanitize, junk, ownsDefault)
		check(ok and Schema.equal(out, d), "junk input -> default: " .. tostring(junk) .. " " .. tostring(out))
	end

	-- an explicit empty accessory list is honoured (player removed everything)
	local none = Schema.serialize(d)
	none.accessories = {}
	check(next(Schema.sanitize(Schema.deserialize(none), ownsDefault).accessories) == nil, "empty accessory list honoured")

	-- locked / unavailable / unknown values are rejected
	local raw = Schema.serialize(d)
	raw.helmet = "Tier5_Helmet"
	raw.visor = "signal"
	raw.emblem = "signal"
	raw.primary = "hot_pink"
	raw.accessories = { "Acc_Antenna", "Acc_DoesNotExist" }
	local clean = Schema.sanitize(Schema.deserialize(raw), ownsDefault)
	check(clean.helmet == d.helmet, "roadmap helmet rejected")
	check(clean.visor == d.visor, "locked visor rejected")
	check(clean.emblem == d.emblem, "locked emblem rejected")
	check(clean.primary == d.primary, "unknown colour rejected")
	check(clean.accessories.Acc_Antenna ~= true, "unowned accessory rejected")
	check(clean.accessories.Acc_DoesNotExist == nil, "unknown accessory dropped")

	-- owned unlocks are accepted
	local clean2 = Schema.sanitize(Schema.deserialize(raw), ownsAll)
	check(clean2.visor == "signal" and clean2.emblem == "signal", "owned unlocks accepted")
	check(clean2.accessories.Acc_Antenna == true, "owned accessory accepted")

	-- serialize/deserialize round trip
	local rt = Schema.deserialize(Schema.serialize(clean2))
	check(Schema.equal(rt, clean2), "serialize round trip")

	-- every preset is valid with default ownership and differs from the others
	check(#Catalog.Presets >= 6, "at least six colour combinations")
	local seen: { [string]: boolean } = {}
	for _, p in Catalog.Presets do
		local a = Schema.applyPreset(Schema.default(), p.id)
		local s = Schema.sanitize(a, ownsDefault)
		check(Schema.equal(s, a), "preset " .. p.id .. " valid with default ownership")
		local key = a.primary .. "/" .. a.secondary .. "/" .. a.accent
		check(not seen[key], "preset " .. p.id .. " unique")
		seen[key] = true
	end

	-- randomize stays inside owned options
	local rng = Random.new(7)
	for _ = 1, 200 do
		local r = Schema.randomize(d, ownsDefault, rng)
		if not Schema.equal(Schema.sanitize(r, ownsDefault), r) then
			check(false, "randomize produced an unowned/invalid look")
			break
		end
	end
	check(true, "randomize x200 valid")

	-- no catalog entry is sold or premium in this kit
	for id, it in Catalog.Items do
		check(it.unlock.kind ~= "premium" and it.unlock.kind ~= "robux", "no paid unlock on " .. id)
	end
end
