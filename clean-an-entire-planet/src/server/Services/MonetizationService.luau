--!strict
-- Cosmetic-only purchases. Server-verified, idempotent, persisted before confirming to Roblox.
-- INERT until real product ids are approved and entered in Config/Monetization (all ids are 0 today).
-- Verify current Roblox ProcessReceipt docs before going live (docs/RELEASE_CHECKLIST.md).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Monetization = require(Shared.Config.Monetization)
local ProfileSchema = require(Shared.Logic.ProfileSchema)
local Remotes = require(Shared.Net.Remotes)

local Services = script.Parent
local Data = require(Services.PlayerDataService)
local Gameplay = require(Services.GameplayService)
local Analytics = require(Services.AnalyticsService)

local MonetizationService = {}

local function processReceipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox retries on their next join
	end
	local session = Data.get(player)
	if not session then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(info.PurchaseId)
	if ProfileSchema.hasReceipt(session.profile, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local grants = Monetization.grantsForProduct(info.ProductId)
	if not grants then
		warn("[Monetization] unknown product id " .. tostring(info.ProductId) .. " — not granted")
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	for _, cosmeticId in grants do
		session.profile.cosmetics.owned[cosmeticId] = true
	end
	ProfileSchema.addReceipt(session.profile, purchaseId)
	if not session.ephemeral and not Data.saveNow(player) then
		-- Keep the grant in memory (receipt recorded, so a retry here won't double-grant) but let Roblox
		-- retry: if this server dies before a later save, the next server grants it again from scratch.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	Analytics.event(player, "PurchaseCompleted")
	Gameplay.notify(player, "CosmeticPurchased", { grants = grants })
	Gameplay.markDirty(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function onPrompt(player: Player, id: any)
	local session = Data.get(player)
	if not Monetization.Enabled or not session or type(id) ~= "string" then
		return
	end
	if Monetization.HideDuringOnboarding and session.profile.missions.index <= 4 and not session.profile.tutorialDone then
		return
	end
	local productId = 0
	local cosmetic = Monetization.CosmeticById[id]
	local bundle = Monetization.BundleById[id]
	if cosmetic and cosmetic.source == "Robux" and not session.profile.cosmetics.owned[id] then
		productId = cosmetic.productId
	elseif bundle then
		productId = bundle.productId
	end
	if productId == 0 then
		Gameplay.notify(player, "Info", { text = "This item is not on sale yet." })
		return
	end
	Analytics.event(player, "CosmeticPrompted")
	MarketplaceService:PromptProductPurchase(player, productId)
end

local function onEquipCosmetic(player: Player, slot: any, id: any)
	local session = Data.get(player)
	if not session or type(slot) ~= "string" then
		return
	end
	if id == nil then
		session.profile.cosmetics.equipped[slot] = nil
	elseif type(id) == "string" then
		local c = Monetization.CosmeticById[id]
		if not c or c.slot ~= slot or not session.profile.cosmetics.owned[id] then
			return
		end
		session.profile.cosmetics.equipped[slot] = id
	else
		return
	end
	-- Visual application to the avatar is ASTRA-owned (see docs/ASTRA_HANDOFF.md, task ART-COS-01).
	player:SetAttribute("Cosmetic_" .. slot, session.profile.cosmetics.equipped[slot])
	Gameplay.markDirty(player)
end

function MonetizationService.start()
	MarketplaceService.ProcessReceipt = processReceipt
	Remotes.get("PromptCosmetic").OnServerEvent:Connect(onPrompt)
	Remotes.get("EquipCosmetic").OnServerEvent:Connect(onEquipCosmetic)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, _productId, purchased)
		local player = Players:GetPlayerByUserId(userId)
		if player and not purchased then
			Analytics.event(player, "PurchaseCancelled")
		end
	end)
end

return MonetizationService
