--!strict
-- Thin, failure-proof wrapper over Roblox AnalyticsService. Aggregated gameplay events only:
-- no personal data, no spend-based targeting. Event list: docs/ANALYTICS_PLAN.md.

local RobloxAnalytics = game:GetService("AnalyticsService")

local Analytics = {}

-- Onboarding funnel steps (must stay in this order once live; Roblox keys the funnel by step number)
Analytics.Funnel = {
	Joined = 1,
	FirstCollect = 2,
	FirstRecycle = 3,
	FirstUpgrade = 4,
	BiggerBag = 5,
	RegionStage1 = 6,
	TutorialDone = 7,
}

local logged: { [Player]: { [number]: boolean } } = {}

function Analytics.funnel(player: Player, stepName: string)
	local step = Analytics.Funnel[stepName]
	if not step then
		return
	end
	logged[player] = logged[player] or {}
	if logged[player][step] then
		return
	end
	logged[player][step] = true
	pcall(function()
		RobloxAnalytics:LogOnboardingFunnelStepEvent(player, step, stepName)
	end)
end

function Analytics.event(player: Player, name: string, value: number?)
	pcall(function()
		RobloxAnalytics:LogCustomEvent(player, name, value or 1)
	end)
end

-- flow: "Source" | "Sink"
function Analytics.economy(player: Player, flow: string, amount: number, balance: number, transactionType: string, sku: string?)
	pcall(function()
		local flowType = if flow == "Source" then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink
		RobloxAnalytics:LogEconomyEvent(player, flowType, "EcoCredits", amount, balance, transactionType, sku)
	end)
end

function Analytics.forget(player: Player)
	logged[player] = nil
end

return Analytics
