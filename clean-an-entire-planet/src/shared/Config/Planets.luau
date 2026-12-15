--!strict
-- Planet registry. A planet is a sphere (center + radius) split into a cube-sphere grid of chunks.
-- Regions are assigned per chunk by nearest anchor direction (spherical Voronoi), so region shapes
-- come from anchor placement alone. Adding a planet = adding an entry here plus its art.
--
-- THE GOAL OF THE GAME: every planet holds exactly `totalItems` pieces of rubbish (EDEN: 1,000,000).
-- Region `density` values are RELATIVE weights; the generator allocates exactly `totalItems` across chunks.
-- Item ids are dense: 0 .. totalItems-1, so the saved bitset is exactly totalItems bits.
--
-- IMPORTANT: changing `seed`, `gridSize`, `totalItems`, anchors, densities or Rubbish.Types order of a
-- released planet re-rolls every item and corrupts saved collection bitsets. Bump `layoutVersion` if you must.

export type Region = {
	id: string,
	name: string,
	anchor: { x: number, y: number, z: number }, -- direction from planet center (normalised at load)
	density: number, -- relative rubbish density (weight) of this region's chunks
	weights: { [string]: number }, -- Rubbish type id -> relative spawn weight
	unlockRestoration: number, -- planet restoration % needed before items here can be collected (0 = open)
	theme: string, -- art direction note
}

export type Planet = {
	id: string,
	name: string,
	seed: number,
	layoutVersion: number,
	radius: number,
	center: { x: number, y: number, z: number },
	gridSize: number, -- chunks per cube face edge; total chunks = 6 * gridSize^2
	maxPerChunk: number, -- hard cap per chunk (generator asserts it is never exceeded)
	totalItems: number, -- exact number of rubbish pieces on the planet: the headline goal
	released: boolean,
	unlockCost: number,
	regions: { Region },
	recycleStations: { { id: string, region: string, dir: { x: number, y: number, z: number } } },
	spawnDir: { x: number, y: number, z: number },
}

local Planets = {}

Planets.List = {
	{
		id = "EDEN",
		name = "EDEN",
		seed = 20261215,
		layoutVersion = 2,
		totalItems = 1000000,
		radius = 520,
		center = { x = 0, y = -520, z = 0 }, -- north pole sits at world origin height 0
		gridSize = 48, -- 13,824 chunks of ~17x17 studs, ~72 items each: densely covered
		maxPerChunk = 160,
		released = true,
		unlockCost = 0,
		spawnDir = { x = 0, y = 1, z = 0 },
		regions = {
			{ id = "Landing", name = "Landing Zone", anchor = { x = 0, y = 1, z = 0 }, density = 30, unlockRestoration = 0,
				weights = { Bottle = 5, Can = 4, Paper = 5, Cardboard = 1, GlassJar = 1 },
				theme = "Flat meadow around the landing pad, recycler, shop and mission coordinator." },
			{ id = "Meadows", name = "Polluted Meadows", anchor = { x = 0.7, y = 0.7, z = 0 }, density = 34, unlockRestoration = 0,
				weights = { Bottle = 5, Can = 4, Paper = 4, Cardboard = 2, GlassJar = 2, ScrapMetal = 1 },
				theme = "Rolling hills, grey grass turning green." },
			{ id = "Forest", name = "Abandoned Forest", anchor = { x = -0.7, y = 0.7, z = 0 }, density = 30, unlockRestoration = 3,
				weights = { Bottle = 3, Can = 3, Paper = 2, Cardboard = 3, GlassJar = 2, ScrapMetal = 2, Electronics = 1 },
				theme = "Dead trunks that regrow leaves as the region recovers." },
			{ id = "Beach", name = "Plastic Beach", anchor = { x = 0, y = 0.6, z = 0.8 }, density = 42, unlockRestoration = 6,
				weights = { Bottle = 8, Can = 2, GlassJar = 3, Tire = 1, Cardboard = 1 },
				theme = "Sand drowning in bottles; water goes from brown to turquoise." },
			{ id = "Lake", name = "Forgotten Lake", anchor = { x = 0, y = 0.6, z = -0.8 }, density = 28, unlockRestoration = 10,
				weights = { Bottle = 3, GlassJar = 3, Tire = 2, ScrapMetal = 2, Barrel = 1 },
				theme = "Murky lake that clears and gains lily pads." },
			{ id = "Industrial", name = "Industrial Valley", anchor = { x = 0.9, y = -0.3, z = 0.3 }, density = 36, unlockRestoration = 18,
				weights = { Can = 2, ScrapMetal = 5, Tire = 3, Electronics = 3, Barrel = 2, Machinery = 1 },
				theme = "Rusted factories and conveyors overgrown once clean." },
			{ id = "Mountain", name = "Mountain Waste Facility", anchor = { x = -0.9, y = -0.3, z = -0.3 }, density = 32, unlockRestoration = 30,
				weights = { ScrapMetal = 4, Electronics = 4, Barrel = 3, Machinery = 2, Tire = 2 },
				theme = "Terraced dump on a mountainside; snow caps return when clean." },
			{ id = "Final", name = "Final Restoration Zone", anchor = { x = 0, y = -1, z = 0 }, density = 40, unlockRestoration = 50,
				weights = { Electronics = 3, Barrel = 3, Machinery = 4, ScrapMetal = 3 },
				theme = "South-pole crater with the planet-restoration machine." },
		},
		recycleStations = {
			{ id = "LandingRecycler", region = "Landing", dir = { x = 0.08, y = 1, z = 0.05 } },
			{ id = "MeadowRecycler", region = "Meadows", dir = { x = 0.7, y = 0.7, z = 0.1 } },
			{ id = "ForestRecycler", region = "Forest", dir = { x = -0.7, y = 0.7, z = 0.1 } },
			{ id = "BeachRecycler", region = "Beach", dir = { x = 0.1, y = 0.6, z = 0.8 } },
			{ id = "LakeRecycler", region = "Lake", dir = { x = 0.1, y = 0.6, z = -0.8 } },
			{ id = "IndustrialRecycler", region = "Industrial", dir = { x = 0.9, y = -0.25, z = 0.35 } },
			{ id = "MountainRecycler", region = "Mountain", dir = { x = -0.9, y = -0.25, z = -0.35 } },
			{ id = "FinalRecycler", region = "Final", dir = { x = 0.05, y = -1, z = 0.05 } },
		},
	},
	-- Future planets: registry only, no layout yet. See docs/PLANET_REGISTRY.md.
	{ id = "ARIDIA", name = "ARIDIA", seed = 7001, layoutVersion = 0, radius = 560, center = { x = 0, y = -520, z = 6000 },
		gridSize = 48, maxPerChunk = 160, totalItems = 1000000, released = false, unlockCost = 250000, spawnDir = { x = 0, y = 1, z = 0 },
		regions = {}, recycleStations = {} },
	{ id = "NIVALIS", name = "NIVALIS", seed = 7002, layoutVersion = 0, radius = 540, center = { x = 0, y = -520, z = 12000 },
		gridSize = 48, maxPerChunk = 160, totalItems = 1000000, released = false, unlockCost = 1500000, spawnDir = { x = 0, y = 1, z = 0 },
		regions = {}, recycleStations = {} },
	{ id = "OCEANIS", name = "OCEANIS", seed = 7003, layoutVersion = 0, radius = 600, center = { x = 0, y = -520, z = 18000 },
		gridSize = 48, maxPerChunk = 160, totalItems = 1000000, released = false, unlockCost = 8000000, spawnDir = { x = 0, y = 1, z = 0 },
		regions = {}, recycleStations = {} },
} :: { Planet }

Planets.ById = {} :: { [string]: Planet }
for _, p in Planets.List do
	Planets.ById[p.id] = p
end

Planets.Default = "EDEN"
-- Completing a planet (all totalItems cleaned) unlocks the next one in this order.
Planets.Order = { "EDEN", "ARIDIA", "NIVALIS", "OCEANIS" }

return Planets
