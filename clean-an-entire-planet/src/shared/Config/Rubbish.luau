--!strict
-- Rubbish catalogue. Pure data: no Roblox APIs, so it is shared by server, client and tests.
-- `weightClass` gates which equipment can lift an item (see Config/Equipment `maxWeightClass`).
-- `value` is Eco Credits paid per item at a recycling station, before multipliers.

export type Category = "Plastic" | "Metal" | "Paper" | "Glass" | "Electronics" | "Rubber"

export type RubbishType = {
	id: string,
	displayName: string,
	category: Category,
	value: number,
	weightClass: number, -- 1 light, 2 medium, 3 heavy, 4 massive
	size: { x: number, y: number, z: number }, -- placeholder primitive size in studs
	color: { r: number, g: number, b: number }, -- placeholder colour (0-255)
	shape: "Cylinder" | "Block" | "Ball",
}

local Rubbish = {}

Rubbish.Categories = { "Plastic", "Metal", "Paper", "Glass", "Electronics", "Rubber" } :: { Category }

Rubbish.CategoryColors = {
	Plastic = { r = 79, g = 195, b = 247 },
	Metal = { r = 176, g = 190, b = 197 },
	Paper = { r = 255, g = 224, b = 130 },
	Glass = { r = 128, g = 222, b = 234 },
	Electronics = { r = 186, g = 104, b = 200 },
	Rubber = { r = 97, g = 97, b = 97 },
}

-- Ordered list; the index of a type is stable and used by the deterministic generator.
-- Only ever APPEND new types: reordering changes every generated planet.
Rubbish.Types = {
	{ id = "Bottle", displayName = "Plastic Bottle", category = "Plastic", value = 1, weightClass = 1,
		size = { x = 0.5, y = 1.4, z = 0.5 }, color = { r = 120, g = 200, b = 240 }, shape = "Cylinder" },
	{ id = "Can", displayName = "Drink Can", category = "Metal", value = 2, weightClass = 1,
		size = { x = 0.5, y = 0.9, z = 0.5 }, color = { r = 220, g = 60, b = 60 }, shape = "Cylinder" },
	{ id = "Paper", displayName = "Crumpled Paper", category = "Paper", value = 1, weightClass = 1,
		size = { x = 0.7, y = 0.7, z = 0.7 }, color = { r = 245, g = 240, b = 225 }, shape = "Ball" },
	{ id = "Cardboard", displayName = "Cardboard Box", category = "Paper", value = 3, weightClass = 2,
		size = { x = 1.6, y = 1.1, z = 1.3 }, color = { r = 181, g = 136, b = 86 }, shape = "Block" },
	{ id = "GlassJar", displayName = "Glass Jar", category = "Glass", value = 3, weightClass = 1,
		size = { x = 0.6, y = 0.9, z = 0.6 }, color = { r = 150, g = 230, b = 200 }, shape = "Cylinder" },
	{ id = "ScrapMetal", displayName = "Scrap Metal", category = "Metal", value = 5, weightClass = 2,
		size = { x = 1.8, y = 0.4, z = 1.0 }, color = { r = 140, g = 140, b = 150 }, shape = "Block" },
	{ id = "Tire", displayName = "Old Tire", category = "Rubber", value = 8, weightClass = 3,
		size = { x = 2.2, y = 0.8, z = 2.2 }, color = { r = 40, g = 40, b = 44 }, shape = "Cylinder" },
	{ id = "Electronics", displayName = "Broken Electronics", category = "Electronics", value = 12, weightClass = 2,
		size = { x = 1.4, y = 0.9, z = 1.0 }, color = { r = 70, g = 70, b = 90 }, shape = "Block" },
	{ id = "Barrel", displayName = "Rusty Barrel", category = "Metal", value = 25, weightClass = 3,
		size = { x = 2.0, y = 2.8, z = 2.0 }, color = { r = 150, g = 80, b = 40 }, shape = "Cylinder" },
	{ id = "Machinery", displayName = "Abandoned Machinery", category = "Electronics", value = 60, weightClass = 4,
		size = { x = 4.0, y = 3.0, z = 3.0 }, color = { r = 90, g = 100, b = 80 }, shape = "Block" },
} :: { RubbishType }

Rubbish.IndexById = {} :: { [string]: number }
for i, t in Rubbish.Types do
	Rubbish.IndexById[t.id] = i
end

function Rubbish.get(index: number): RubbishType
	return Rubbish.Types[index]
end

return Rubbish
