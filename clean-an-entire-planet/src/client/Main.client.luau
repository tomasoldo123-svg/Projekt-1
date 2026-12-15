--!strict
-- Client entry point.
local Controllers = script.Parent:WaitForChild("Controllers")

local State = require(Controllers.State)
State.start() -- first: catches the initial Sync

require(Controllers.RubbishRenderer).start()
require(Controllers.CollectorController).start()
require(Controllers.HUDController).start()
require(Controllers.GuideController).start()
require(Controllers.RestorationController).start()
require(Controllers.CinematicController).start()
require(Controllers.GravityAdapter).start()

local view = State.waitForView()
require(Controllers.RubbishRenderer).setQuality(view.settings.graphics)
if view.ephemeral then
	require(Controllers.HUDController).toast("Studio test: progress is not saved (enable API access to test saving)")
end
