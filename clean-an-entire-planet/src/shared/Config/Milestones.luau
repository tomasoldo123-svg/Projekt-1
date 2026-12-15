--!strict
-- Cleaning milestones: the spine of the game. Counted per planet from SERVER-VALIDATED collections only.
-- Every milestone pays credits and also moves something forward: free gear, a cosmetic, a visible
-- planet-wide environmental change (`env`), and at 1,000,000 the restoration cinematic + next planet.
-- Equipment grants: given if not owned (and equipped when better); if already owned, half its price in credits.

export type Milestone = {
	at: number,
	title: string,
	credits: number,
	grantTool: string?,
	grantStorage: string?,
	cosmetics: { string }?, -- earned cosmetic ids (Config/Monetization, source = "Earned")
	env: string?, -- planet-wide environment stage id (RestorationController applies it)
	envText: string?,
	finale: boolean?, -- 1,000,000: cinematic + unlock next planet
}

local Milestones = {}

Milestones.List = {
	{ at = 100, title = "First Hundred", credits = 60, cosmetics = { "Title_Rookie" } },
	{ at = 500, title = "Getting Somewhere", credits = 150, grantStorage = "ReinforcedBackpack" },
	{ at = 1000, title = "One Thousand!", credits = 400, cosmetics = { "Trail_Leaf" },
		env = "Butterflies", envText = "Butterflies are back on EDEN" },
	{ at = 5000, title = "Five Thousand", credits = 1500, grantTool = "HandVacuum" },
	{ at = 10000, title = "Ten Thousand", credits = 4000, grantStorage = "IndustrialContainer",
		env = "ClearingWater", envText = "EDEN's rivers are starting to clear" },
	{ at = 25000, title = "Twenty-Five Thousand", credits = 9000, cosmetics = { "Color_Meadow" },
		env = "Birds", envText = "Birds have returned" },
	{ at = 50000, title = "Fifty Thousand", credits = 20000, grantTool = "IndustrialVacuum" },
	{ at = 100000, title = "ONE HUNDRED THOUSAND", credits = 50000, cosmetics = { "Title_PlanetCleaner" },
		env = "Forests", envText = "Forests are regrowing across EDEN" },
	{ at = 250000, title = "Quarter of a Planet", credits = 120000, grantStorage = "QuantumCompressor",
		cosmetics = { "Trail_Rainbow" }, env = "ClearSkies", envText = "The smog has lifted: blue skies everywhere" },
	{ at = 500000, title = "HALF A MILLION", credits = 300000, cosmetics = { "Title_HalfPlanet" },
		env = "Wildlife", envText = "Wildlife roams EDEN again" },
	{ at = 750000, title = "Three Quarters", credits = 600000, cosmetics = { "Helmet_Aurora" },
		env = "Aurora", envText = "An aurora lights up EDEN's night sky" },
	{ at = 1000000, title = "ONE MILLION — EDEN RESTORED", credits = 1500000,
		cosmetics = { "Suit_Eden", "Title_Guardian" }, env = "Restored", envText = "EDEN is fully restored", finale = true },
} :: { Milestone }

-- Environment stages in order (index = how restored the whole planet looks).
Milestones.EnvOrder = { "Butterflies", "ClearingWater", "Birds", "Forests", "ClearSkies", "Wildlife", "Aurora", "Restored" }

return Milestones
