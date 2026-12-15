--!strict
-- Cleaning equipment, storage, vehicles and robots. All prices and stats live here, nowhere else.
-- `released = false` items exist for planning and are hidden from the shop until their models and tests land.
-- Equipment is earnable with Eco Credits only. Paid products never change these stats (see Config/Monetization).

export type Mode = "Pick" | "Vacuum" | "Area"

export type Tool = {
	id: string,
	name: string,
	tier: number,
	cost: number,
	radius: number, -- studs from the character's root
	rate: number, -- max items per second
	perTick: number, -- max items grabbed in one collection tick
	maxWeightClass: number, -- see Config/Rubbish weightClass
	mode: Mode,
	released: boolean,
	blurb: string,
	silhouette: string, -- art direction note for Astra (see docs/ASSET_CONTRACTS.md)
}

export type Storage = {
	id: string,
	name: string,
	tier: number,
	cost: number,
	capacity: number,
	released: boolean,
	blurb: string,
}

local Equipment = {}

Equipment.Tools = {
	{ id = "BasicPicker", name = "Basic Litter Picker", tier = 1, cost = 0, radius = 7, rate = 2.5, perTick = 1,
		maxWeightClass = 1, mode = "Pick", released = true,
		blurb = "Every clean planet starts with one grab.",
		silhouette = "Long thin grabber pole, yellow trigger grip, two-claw head." },
	{ id = "ImprovedPicker", name = "Improved Litter Picker", tier = 2, cost = 160, radius = 9, rate = 4, perTick = 2,
		maxWeightClass = 1, mode = "Pick", released = true,
		blurb = "Longer reach, double claw.",
		silhouette = "Telescoping pole, four-claw head, wrist strap, small bin clip." },
	{ id = "HandVacuum", name = "Handheld Vacuum", tier = 3, cost = 650, radius = 11, rate = 6, perTick = 3,
		maxWeightClass = 2, mode = "Vacuum", released = true,
		blurb = "Continuous suction. Lifts cardboard, scrap and electronics.",
		silhouette = "Chunky pistol vacuum, clear canister on top, short flared nozzle." },
	{ id = "BackpackVacuum", name = "Backpack Vacuum", tier = 4, cost = 1600, radius = 14, rate = 9, perTick = 4,
		maxWeightClass = 2, mode = "Vacuum", released = true,
		blurb = "Hose-fed suction from a back-mounted turbine.",
		silhouette = "Cylindrical turbine pack with a ribbed hose to a long wand; glowing intake ring." },
	{ id = "IndustrialVacuum", name = "Industrial Vacuum", tier = 5, cost = 5500, radius = 17, rate = 13, perTick = 5,
		maxWeightClass = 3, mode = "Vacuum", released = true,
		blurb = "Strong enough for tires and barrels.",
		silhouette = "Two-handed cannon vacuum, wide rectangular mouth, hazard stripes, side vents." },
	{ id = "DualNozzle", name = "Dual-Nozzle Vacuum", tier = 6, cost = 15000, radius = 19, rate = 18, perTick = 6,
		maxWeightClass = 3, mode = "Vacuum", released = false,
		blurb = "Two intakes, double the flow.",
		silhouette = "Y-split wand with twin round nozzles." },
	{ id = "WideCollector", name = "Wide-Area Collector", tier = 7, cost = 38000, radius = 24, rate = 24, perTick = 8,
		maxWeightClass = 3, mode = "Area", released = false,
		blurb = "Sweeps a wide arc in front of you.",
		silhouette = "Broad squeegee-like intake bar on a gimbal." },
	{ id = "MagnetCollector", name = "Magnetic Scrap Collector", tier = 8, cost = 85000, radius = 26, rate = 30, perTick = 10,
		maxWeightClass = 3, mode = "Area", released = false,
		blurb = "Pulls metal from far away.",
		silhouette = "Horseshoe magnet head with orbiting rings." },
	{ id = "Multitool", name = "Recycling Multitool", tier = 9, cost = 190000, radius = 28, rate = 36, perTick = 12,
		maxWeightClass = 3, mode = "Area", released = false,
		blurb = "Sorts while it sucks.",
		silhouette = "Rotating triple-head turret on a compact body." },
	{ id = "AdvancedIndustrial", name = "Advanced Industrial Collector", tier = 10, cost = 420000, radius = 30, rate = 45, perTick = 14,
		maxWeightClass = 4, mode = "Area", released = false,
		blurb = "Lifts abandoned machinery.",
		silhouette = "Exo-arm rig with shoulder intake." },
	{ id = "HeavyDebris", name = "Heavy Debris Collector", tier = 11, cost = 900000, radius = 32, rate = 55, perTick = 16,
		maxWeightClass = 4, mode = "Area", released = false,
		blurb = "Built for industrial valleys.", silhouette = "Twin-claw crane gauntlets." },
	{ id = "EnergyCollector", name = "Energy-Powered Collector", tier = 12, cost = 2000000, radius = 35, rate = 66, perTick = 18,
		maxWeightClass = 4, mode = "Area", released = false,
		blurb = "Tractor-beam suction.", silhouette = "Floating emitter disc over the wrist." },
	{ id = "EnviroVacuum", name = "Advanced Environmental Vacuum", tier = 13, cost = 4500000, radius = 38, rate = 80, perTick = 20,
		maxWeightClass = 4, mode = "Area", released = false,
		blurb = "Cleans without disturbing wildlife.", silhouette = "Organic leaf-shaped intake, green glow." },
	{ id = "RoboticSystem", name = "Robotic Collection System", tier = 14, cost = 10000000, radius = 42, rate = 96, perTick = 24,
		maxWeightClass = 4, mode = "Area", released = false,
		blurb = "Mini arms grab around you.", silhouette = "Back harness with four articulated arms." },
	{ id = "RestorationMachine", name = "High-Capacity Restoration Machine", tier = 15, cost = 22000000, radius = 48, rate = 120, perTick = 30,
		maxWeightClass = 4, mode = "Area", released = false,
		blurb = "Planetary restoration technology.", silhouette = "Hovering ring that orbits the player." },
} :: { Tool }

Equipment.Storage = {
	{ id = "SmallBag", name = "Small Collection Bag", tier = 1, cost = 0, capacity = 25, released = true,
		blurb = "Holds a handful of rubbish." },
	{ id = "ReinforcedBackpack", name = "Reinforced Backpack", tier = 2, cost = 260, capacity = 70, released = true,
		blurb = "Stitched for heavier loads." },
	{ id = "IndustrialContainer", name = "Industrial Container", tier = 3, cost = 1100, capacity = 200, released = true,
		blurb = "A small skip on your back." },
	{ id = "CompressionBackpack", name = "Compression Backpack", tier = 4, cost = 6000, capacity = 600, released = true,
		blurb = "Compacts rubbish as you collect." },
	{ id = "QuantumCompressor", name = "Quantum Compressor", tier = 5, cost = 32000, capacity = 1800, released = false,
		blurb = "Bigger on the inside." },
} :: { Storage }

-- Vehicles and robots: planned progression milestones (Phase 4). Not purchasable until released.
Equipment.Vehicles = {
	{ id = "CollectionCart", name = "Basic Collection Cart", cost = 25000, storageBonus = 500, released = false },
	{ id = "CleaningRover", name = "Cleaning Rover", cost = 120000, storageBonus = 1500, released = false },
	{ id = "IndustrialTruck", name = "Industrial Cleaning Truck", cost = 600000, storageBonus = 5000, released = false },
	{ id = "AutonomousCleaner", name = "Autonomous Cleaning Vehicle", cost = 3000000, storageBonus = 8000, released = false },
	{ id = "PlanetaryCleaner", name = "Advanced Planetary Cleaner", cost = 15000000, storageBonus = 20000, released = false },
}

Equipment.Robots = {
	{ id = "WheelBot", name = "Small Wheeled Collector", cost = 8000, rate = 1.5, radius = 10, released = false },
	{ id = "HoverDrone", name = "Floating Utility Drone", cost = 45000, rate = 3, radius = 16, released = false },
	{ id = "IndustrialBot", name = "Industrial Cleaning Robot", cost = 250000, rate = 6, radius = 20, released = false },
	{ id = "EnviroBot", name = "Advanced Environmental Robot", cost = 1500000, rate = 12, radius = 26, released = false },
}

Equipment.ToolById = {} :: { [string]: Tool }
for _, t in Equipment.Tools do
	Equipment.ToolById[t.id] = t
end
Equipment.StorageById = {} :: { [string]: Storage }
for _, s in Equipment.Storage do
	Equipment.StorageById[s.id] = s
end

Equipment.DefaultTool = "BasicPicker"
Equipment.DefaultStorage = "SmallBag"

return Equipment
