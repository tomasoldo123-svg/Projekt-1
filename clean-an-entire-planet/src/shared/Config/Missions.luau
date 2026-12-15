--!strict
-- Linear story missions (the tutorial is missions 1-6). Optional daily missions come later and never punish absence.
-- Objective kinds: "collect" (items), "recycle" (trips), "earn" (credits from recycling), "buyTool", "buyStorage",
-- "regionPercent" (target = percent, region = id), "planetPercent".

export type Mission = {
	id: string,
	title: string,
	line: string, -- one short line from Coordinator Pip (skippable)
	kind: string,
	target: number,
	param: string?, -- tool/storage/region id where relevant
	reward: number,
	hint: string, -- world marker hint: "rubbish" | "recycler" | "shop" | "region:<id>"
}

local Missions = {}

Missions.Coordinator = "Coordinator Pip"

Missions.Story = {
	{ id = "M01", title = "First Cleanup", line = "Welcome, Restorer! See that rubbish? Grab it.",
		kind = "collect", target = 10, reward = 10, hint = "rubbish" },
	{ id = "M02", title = "Recycle It", line = "Bag full? The recycler turns rubbish into Eco Credits.",
		kind = "recycle", target = 1, reward = 15, hint = "recycler" },
	{ id = "M03", title = "Better Tools", line = "Spend credits on a better picker at the Upgrade Station.",
		kind = "buyTool", target = 1, param = "ImprovedPicker", reward = 25, hint = "shop" },
	{ id = "M04", title = "Bigger Bag", line = "More space means fewer trips.",
		kind = "buyStorage", target = 1, param = "ReinforcedBackpack", reward = 40, hint = "shop" },
	{ id = "M05", title = "Green Again", line = "Clean a fifth of the Landing Zone and watch it bloom.",
		kind = "regionPercent", target = 20, param = "Landing", reward = 120, hint = "region:Landing" },
	{ id = "M06", title = "Suction Power", line = "Time for a real vacuum.",
		kind = "buyTool", target = 1, param = "HandVacuum", reward = 150, hint = "shop" },
	{ id = "M07", title = "The Meadows", line = "The meadows next door are drowning in bottles.",
		kind = "regionPercent", target = 25, param = "Meadows", reward = 400, hint = "region:Meadows" },
	{ id = "M08", title = "Into the Forest", line = "The forest is open. Bring a bigger bag.",
		kind = "regionPercent", target = 25, param = "Forest", reward = 700, hint = "region:Forest" },
	{ id = "M09", title = "Backpack Vacuum", line = "Engineers built you something special.",
		kind = "buyTool", target = 1, param = "BackpackVacuum", reward = 600, hint = "shop" },
	{ id = "M10", title = "Plastic Beach", line = "The ocean is choking. Clear the beach.",
		kind = "regionPercent", target = 40, param = "Beach", reward = 2500, hint = "region:Beach" },
	{ id = "M11", title = "Landing Zone Restored", line = "Finish the Landing Zone completely.",
		kind = "regionPercent", target = 100, param = "Landing", reward = 3000, hint = "region:Landing" },
	{ id = "M12", title = "Heavy Duty", line = "Tires and barrels need industrial suction.",
		kind = "buyTool", target = 1, param = "IndustrialVacuum", reward = 2000, hint = "shop" },
	{ id = "M13", title = "Restore EDEN", line = "One planet, fully alive. Let's finish it.",
		kind = "planetPercent", target = 100, reward = 50000, hint = "rubbish" },
} :: { Mission }

return Missions
