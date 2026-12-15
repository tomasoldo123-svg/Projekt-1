--!strict
-- Advances the linear story mission from gameplay events. Pure.
-- Event: { kind = "collect"|"recycle"|"earn"|"buyTool"|"buyStorage"|"tick", amount = n, param = id }
-- `percentOf(kind, param)` lets the caller answer regionPercent / planetPercent without coupling.

local Missions = require(script.Parent.Parent.Config.Missions)

local MissionLogic = {}

function MissionLogic.current(p: any): any
	return Missions.Story[p.missions.index]
end

-- Returns the completed mission (or nil). Completes at most one mission per call; call again for chains.
function MissionLogic.onEvent(p: any, event: any, percentOf: (string, string?) -> number): any
	local m = Missions.Story[p.missions.index]
	if not m then
		return nil
	end
	if m.kind == "regionPercent" then
		p.missions.progress = math.floor(percentOf("region", m.param))
	elseif m.kind == "planetPercent" then
		p.missions.progress = math.floor(percentOf("planet", nil))
	elseif event.kind == m.kind then
		if m.kind == "buyTool" or m.kind == "buyStorage" then
			if event.param == m.param then
				p.missions.progress = 1
			end
		else
			p.missions.progress += event.amount or 1
		end
	end
	-- Buying ahead of the mission (e.g. already owned) also satisfies it.
	if m.kind == "buyTool" and p.tools[m.param] then
		p.missions.progress = 1
	elseif m.kind == "buyStorage" and p.storage[m.param] then
		p.missions.progress = 1
	end
	if p.missions.progress >= m.target then
		p.missions.index += 1
		p.missions.progress = 0
		p.credits += m.reward
		p.lifetimeCredits += m.reward
		if m.id == "M06" then
			p.tutorialDone = true
		end
		return m
	end
	return nil
end

return MissionLogic
