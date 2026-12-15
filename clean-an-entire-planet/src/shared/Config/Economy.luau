--!strict
-- Economy knobs. Tune here; nothing else hardcodes a price or payout.
-- Pacing targets (design hypotheses, to be checked in playtests; see tools/simulate_economy.luau):
--   first collect < 10 s, first recycle 60-90 s, first upgrade 2-3 min, first region milestone < 5 min.

local Economy = {}

Economy.CurrencyName = "Eco Credits"
Economy.StartingCredits = 0

-- Recycling payout = sum(item.value) * RecycleMultiplier * (1 + region restoration bonus)
Economy.RecycleMultiplier = 1.0

-- One-off rewards when a region crosses a restoration stage (stage index -> credits per region item total)
-- Paid as: floor(regionItemCount * StageRewardPerItem[stage])
Economy.StageRewardPerItem = { [1] = 0.05, [2] = 0.08, [3] = 0.12, [4] = 0.2, [5] = 0.4 }

Economy.RestorationStages = {
	{ min = 0, name = "Heavily Polluted" },
	{ min = 20, name = "Early Recovery" },
	{ min = 40, name = "Ecosystem Recovery" },
	{ min = 60, name = "Thriving Environment" },
	{ min = 80, name = "Final Restoration" },
	{ min = 100, name = "Fully Restored" },
}

-- Anti-cheat tolerances used by the server when validating collection
Economy.Validation = {
	DistanceSlack = 6, -- studs added to tool radius (latency, animation)
	RateSlack = 1.5, -- token bucket refill multiplier over tool rate
	BurstSeconds = 1.5, -- bucket size = rate * BurstSeconds
	MaxIdsPerRequest = 40,
	MaxRequestsPerSecond = 12,
	RecycleDistance = 22, -- studs from a station's pad
}

Economy.AutosaveSeconds = 90

return Economy
