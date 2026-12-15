--!strict
-- Appearance data: defaults, validation and (de)serialisation. Pure functions, no services,
-- so it can be unit-tested and used identically on server and client.
--
-- The server is the authority: it always runs `sanitize` with the player's real ownership
-- before saving or applying. The client uses the same function for its local preview.

local Catalog = require(script.Parent.SuitCatalog)

export type Appearance = {
	v: number,
	helmet: string,
	suit: string,
	gloves: string,
	boots: string,
	backpack: string,
	visor: string,
	primary: string,
	secondary: string,
	accent: string,
	finish: string,
	emblem: string,
	accessories: { [string]: boolean },
	helmetOn: boolean,
}

-- owns(kind, id) -> boolean. kind is "item" | "visor" | "emblem" | "color" | "finish"
export type OwnsFn = (kind: string, id: string) -> boolean

local Schema = {}
Schema.VERSION = 1

function Schema.default(): Appearance
	return {
		v = Schema.VERSION,
		helmet = "Pioneer_Helmet",
		suit = "Pioneer_Suit",
		gloves = "Pioneer_Gloves",
		boots = "Pioneer_Boots",
		backpack = "Pioneer_Backpack",
		visor = "gold",
		primary = "expedition_white",
		secondary = "graphite",
		accent = "safety_orange",
		finish = "satin",
		emblem = "core",
		accessories = { Acc_ShoulderLight = true },
		helmetOn = true,
	}
end

function Schema.clone(a: Appearance): Appearance
	local acc = {}
	for k, v in a.accessories do
		acc[k] = v
	end
	local c = table.clone(a)
	c.accessories = acc
	return c
end

local function validItem(id: any, category: string, owns: OwnsFn): boolean
	if type(id) ~= "string" then
		return false
	end
	local it = Catalog.Items[id]
	return it ~= nil and it.available and it.category == category and owns("item", id)
end

-- Returns a fully valid appearance. Unknown, unavailable or unowned values fall back to the
-- default for that field (never errors, never trusts the input's shape).
function Schema.sanitize(raw: any, owns: OwnsFn): Appearance
	local d = Schema.default()
	if type(raw) ~= "table" then
		return d
	end
	local out = Schema.default()
	local outAny: any = out
	for category, field in Catalog.SlotField do
		local value = raw[field]
		outAny[field] = if validItem(value, category, owns) then value else (d :: any)[field]
	end
	local function color(field: string)
		local v = raw[field]
		if type(v) == "string" and Catalog.findColor(v) and owns("color", v) then
			(out :: any)[field] = v
		end
	end
	color("primary")
	color("secondary")
	color("accent")
	if type(raw.visor) == "string" and Catalog.findVisor(raw.visor) and owns("visor", raw.visor) then
		out.visor = raw.visor
	end
	if type(raw.finish) == "string" then
		for _, f in Catalog.Finishes do
			if f.id == raw.finish then
				out.finish = raw.finish
			end
		end
	end
	if type(raw.emblem) == "string" and Catalog.findEmblem(raw.emblem) and owns("emblem", raw.emblem) then
		out.emblem = raw.emblem
	end
	-- A missing/corrupt accessories field keeps the defaults; an explicit empty set means "none".
	if type(raw.accessories) == "table" then
		out.accessories = {}
		for _, id in Catalog.Accessories do
			if raw.accessories[id] == true and validItem(id, "Accessory", owns) then
				out.accessories[id] = true
			end
		end
	end
	out.helmetOn = if type(raw.helmetOn) == "boolean" then raw.helmetOn else true
	return out
end

function Schema.equal(a: Appearance, b: Appearance): boolean
	for k, v in a :: any do
		if k ~= "accessories" and (b :: any)[k] ~= v then
			return false
		end
	end
	for _, id in Catalog.Accessories do
		if (a.accessories[id] == true) ~= (b.accessories[id] == true) then
			return false
		end
	end
	return true
end

function Schema.applyPreset(a: Appearance, presetId: string): Appearance
	local p = Catalog.findPreset(presetId)
	if not p then
		return a
	end
	local c = Schema.clone(a)
	c.primary, c.secondary, c.accent, c.visor = p.primary, p.secondary, p.accent, p.visor
	return c
end

-- Randomise within owned options, biased toward curated presets so results stay tasteful.
function Schema.randomize(base: Appearance, owns: OwnsFn, rng: Random?): Appearance
	local r = rng or Random.new()
	local c = Schema.clone(base)
	for category, field in Catalog.SlotField do
		local options = {}
		for _, it in Catalog.itemsInCategory(category) do
			if it.available and owns("item", it.id) then
				table.insert(options, it.id)
			end
		end
		if #options > 0 then
			(c :: any)[field] = options[r:NextInteger(1, #options)]
		end
	end
	if r:NextNumber() < 0.65 then
		c = Schema.applyPreset(c, Catalog.Presets[r:NextInteger(1, #Catalog.Presets)].id)
	else
		local light, dark, bright = {}, {}, {}
		for _, e in Catalog.Colors do
			if owns("color", e.id) then
				local _, s, v = e.color:ToHSV()
				if s > 0.45 and v > 0.5 then
					table.insert(bright, e.id)
				elseif v < 0.35 then
					table.insert(dark, e.id)
				else
					table.insert(light, e.id)
				end
			end
		end
		if #light > 0 then c.primary = light[r:NextInteger(1, #light)] end
		if #dark > 0 then c.secondary = dark[r:NextInteger(1, #dark)] end
		if #bright > 0 then c.accent = bright[r:NextInteger(1, #bright)] end
	end
	local finishes = Catalog.Finishes
	c.finish = finishes[r:NextInteger(1, #finishes)].id
	local visors = {}
	for _, v in Catalog.Visors do
		if owns("visor", v.id) then
			table.insert(visors, v.id)
		end
	end
	if #visors > 0 and r:NextNumber() < 0.5 then
		c.visor = visors[r:NextInteger(1, #visors)]
	end
	return Schema.sanitize(c, owns)
end

-- DataStore payload: plain table, only known keys.
function Schema.serialize(a: Appearance): { [string]: any }
	local acc = {}
	for id, on in a.accessories do
		if on then
			table.insert(acc, id)
		end
	end
	return {
		v = Schema.VERSION,
		helmet = a.helmet, suit = a.suit, gloves = a.gloves, boots = a.boots, backpack = a.backpack,
		visor = a.visor, primary = a.primary, secondary = a.secondary, accent = a.accent,
		finish = a.finish, emblem = a.emblem, accessories = acc, helmetOn = a.helmetOn,
	}
end

function Schema.deserialize(data: any): any
	if type(data) ~= "table" then
		return nil
	end
	local raw = table.clone(data)
	if type(data.accessories) == "table" then
		local acc = {}
		for _, id in data.accessories do
			if type(id) == "string" then
				acc[id] = true
			end
		end
		raw.accessories = acc
	else
		raw.accessories = nil -- sanitize() then keeps the default accessories
	end
	-- future migrations: if data.v < Schema.VERSION then ... end
	return raw
end

return Schema
