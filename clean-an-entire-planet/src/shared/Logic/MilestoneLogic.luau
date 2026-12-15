--!strict
-- Applies cleaning milestones exactly once each. Pure: the server calls it after validated collections.

local Milestones = require(script.Parent.Parent.Config.Milestones)
local Equipment = require(script.Parent.Parent.Config.Equipment)

local MilestoneLogic = {}

export type Grant = {
	milestone: any,
	credits: number,
	tool: string?,
	storage: string?,
	cosmetics: { string },
}

-- Highest milestone at or below `cleaned`, and the next one (or nil).
function MilestoneLogic.bracket(cleaned: number): (any, any)
	local last, nextM = nil, nil
	for _, m in Milestones.List do
		if m.at <= cleaned then
			last = m
		elseif not nextM then
			nextM = m
		end
	end
	return last, nextM
end

-- Grants every milestone reached by `save.cleaned` that has not been granted yet. Mutates profile + save.
function MilestoneLogic.claim(p: any, save: any): { Grant }
	local out: { Grant } = {}
	save.milestones = save.milestones or {}
	for _, m in Milestones.List do
		local key = tostring(m.at)
		if save.cleaned >= m.at and not save.milestones[key] then
			save.milestones[key] = true
			local g: Grant = { milestone = m, credits = m.credits, cosmetics = {} }
			if m.grantTool then
				local tool = Equipment.ToolById[m.grantTool]
				if p.tools[m.grantTool] then
					g.credits += math.floor(tool.cost / 2)
				else
					p.tools[m.grantTool] = true
					g.tool = m.grantTool
					local current = Equipment.ToolById[p.equippedTool]
					if not current or current.tier < tool.tier then
						p.equippedTool = m.grantTool
					end
				end
			end
			if m.grantStorage then
				local st = Equipment.StorageById[m.grantStorage]
				if p.storage[m.grantStorage] then
					g.credits += math.floor(st.cost / 2)
				else
					p.storage[m.grantStorage] = true
					g.storage = m.grantStorage
					local current = Equipment.StorageById[p.equippedStorage]
					if not current or current.capacity < st.capacity then
						p.equippedStorage = m.grantStorage
					end
				end
			end
			for _, c in m.cosmetics or {} do
				if not p.cosmetics.owned[c] then
					p.cosmetics.owned[c] = true
					table.insert(g.cosmetics, c)
				end
			end
			p.credits += g.credits
			p.lifetimeCredits += g.credits
			table.insert(out, g)
		end
	end
	return out
end

-- How many environment stages the planet shows for a cleaned count.
function MilestoneLogic.envLevel(cleaned: number): number
	local level = 0
	for _, m in Milestones.List do
		if m.env and cleaned >= m.at then
			level = table.find(Milestones.EnvOrder, m.env) or level
		end
	end
	return level
end

return MilestoneLogic
