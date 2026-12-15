--!strict
-- Optional, cosmetic-only products. Prices are HYPOTHESES to test, not final.
-- productId / gamePassId = 0 means "not created yet": the server refuses to prompt or grant them.
-- Do NOT fill in real ids until the owner has approved creating the products on Roblox.
-- Nothing here changes gameplay stats. Founder items are not time-limited.

export type Cosmetic = {
	id: string,
	name: string,
	slot: string, -- "Suit" | "Helmet" | "Backpack" | "ToolSkin" | "Trail" | "RobotSkin" | "VehicleSkin" | "Title" | "ColorSet"
	collection: string,
	source: "Robux" | "Earned" | "Free",
	priceRobux: number?, -- display/test price; real price is set on the Roblox product page
	productId: number, -- developer product (one-time cosmetic unlock)
	unlock: string?, -- for earned items: achievement / mission id
}

export type Bundle = {
	id: string,
	name: string,
	priceRobux: number,
	productId: number,
	grants: { string },
}

local Monetization = {}

Monetization.Enabled = true -- master switch (prompts are additionally blocked while productId == 0)
Monetization.HideDuringOnboarding = true -- no shop prompts before mission M04 is complete

Monetization.Cosmetics = {
	-- Earnable through cleaning milestones (Config/Milestones). `unlock` = "MS_<count>".
	{ id = "Title_Rookie", name = "Title: Rookie Restorer", slot = "Title", collection = "Restorer", source = "Earned", productId = 0, unlock = "MS_100" },
	{ id = "Trail_Leaf", name = "Leaf Trail", slot = "Trail", collection = "Restorer", source = "Earned", productId = 0, unlock = "MS_1000" },
	{ id = "Color_Meadow", name = "Meadow Colour Set", slot = "ColorSet", collection = "Restorer", source = "Earned", productId = 0, unlock = "MS_25000" },
	{ id = "Title_PlanetCleaner", name = "Title: Planet Cleaner", slot = "Title", collection = "Restorer", source = "Earned", productId = 0, unlock = "MS_100000" },
	{ id = "Trail_Rainbow", name = "Rainbow Restoration Trail", slot = "Trail", collection = "Restorer", source = "Earned", productId = 0, unlock = "MS_250000" },
	{ id = "Title_HalfPlanet", name = "Title: Half a Million", slot = "Title", collection = "Restorer", source = "Earned", productId = 0, unlock = "MS_500000" },
	{ id = "Helmet_Aurora", name = "Aurora Helmet", slot = "Helmet", collection = "Restorer", source = "Earned", productId = 0, unlock = "MS_750000" },
	{ id = "Suit_Eden", name = "EDEN Ranger Suit", slot = "Suit", collection = "Restorer", source = "Earned", productId = 0, unlock = "MS_1000000" },
	{ id = "Title_Guardian", name = "Title: Galactic Guardian", slot = "Title", collection = "Restorer", source = "Earned", productId = 0, unlock = "MS_1000000" },
	-- Premium (cosmetic only)
	{ id = "Trail_Spark", name = "Spark Collection Effect", slot = "Trail", collection = "Neon Technology", source = "Robux", priceRobux = 49, productId = 0 },
	{ id = "Color_Industrial", name = "Industrial Colour Set", slot = "ColorSet", collection = "Industrial", source = "Robux", priceRobux = 79, productId = 0 },
	{ id = "Helmet_Golden", name = "Golden Restorer Helmet", slot = "Helmet", collection = "Golden Restorer", source = "Robux", priceRobux = 99, productId = 0 },
	{ id = "ToolSkin_Neon", name = "Neon Vacuum Skin", slot = "ToolSkin", collection = "Neon Technology", source = "Robux", priceRobux = 149, productId = 0 },
	{ id = "RobotSkin_Arctic", name = "Arctic Robot Skin", slot = "RobotSkin", collection = "Arctic Expedition", source = "Robux", priceRobux = 149, productId = 0 },
	{ id = "Suit_Arctic", name = "Arctic Expedition Suit", slot = "Suit", collection = "Arctic Expedition", source = "Robux", priceRobux = 199, productId = 0 },
	{ id = "VehicleSkin_Industrial", name = "Industrial Rover Skin", slot = "VehicleSkin", collection = "Industrial", source = "Robux", priceRobux = 249, productId = 0 },
	{ id = "Suit_Galactic", name = "Galactic Explorer Suit", slot = "Suit", collection = "Galactic Explorer", source = "Robux", priceRobux = 199, productId = 0 },
	{ id = "Suit_Founder", name = "Founder Suit", slot = "Suit", collection = "Founder", source = "Robux", priceRobux = 799, productId = 0 },
} :: { Cosmetic }

Monetization.Bundles = {
	{ id = "Bundle_Golden", name = "Golden Restorer Collection", priceRobux = 399, productId = 0,
		grants = { "Helmet_Golden" } },
	{ id = "Bundle_Arctic", name = "Arctic Expedition Collection", priceRobux = 599, productId = 0,
		grants = { "Suit_Arctic", "RobotSkin_Arctic" } },
	{ id = "Bundle_Supporter", name = "Supporter Collection", priceRobux = 999, productId = 0,
		grants = { "Suit_Galactic", "ToolSkin_Neon", "Trail_Spark", "Color_Industrial" } },
} :: { Bundle }

Monetization.CosmeticById = {} :: { [string]: Cosmetic }
for _, c in Monetization.Cosmetics do
	Monetization.CosmeticById[c.id] = c
end
Monetization.BundleById = {} :: { [string]: Bundle }
for _, b in Monetization.Bundles do
	Monetization.BundleById[b.id] = b
end

-- productId -> what it grants. Built at load; ignores products that have no id yet.
function Monetization.grantsForProduct(productId: number): { string }?
	if productId == 0 then
		return nil
	end
	for _, c in Monetization.Cosmetics do
		if c.productId == productId and c.source == "Robux" then
			return { c.id }
		end
	end
	for _, b in Monetization.Bundles do
		if b.productId == productId then
			return b.grants
		end
	end
	return nil
end

return Monetization
