--!strict
-- Spherical gravity integration point (task GRAV-01, needs the TINYVERSE source on the owner's computer).
--
-- The brief says: reuse TINYVERSE's radial gravity if it is stable. That code is not reachable from this
-- workspace, so this adapter defines the contract and falls back to standard Roblox gravity:
--   * Fallback ("polar mode"): default Humanoid physics. The Landing Zone sits on the north pole of EDEN,
--     so the whole first loop (spawn, collect, recycle, upgrade, restore Landing/Meadows) is playable
--     with no custom gravity. Slopes past ~50° from the pole become hard to walk.
--   * Port: copy TINYVERSE's controller to ReplicatedStorage.Shared.Vendor.GravityController as a
--     ModuleScript returning { start: (planetCenter: Vector3, planetRadius: number) -> (), stop: () -> () }.
--     This adapter picks it up automatically. Acceptance tests: docs/TASK_BOARD.md GRAV-01.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Planets = require(Shared.Config.Planets)

local GravityAdapter = {}
GravityAdapter.mode = "polar"

function GravityAdapter.start()
	local vendor = Shared:FindFirstChild("Vendor")
	local module = vendor and vendor:FindFirstChild("GravityController")
	if module and module:IsA("ModuleScript") then
		local ok, controller = pcall(require, module)
		if ok and type(controller) == "table" and type(controller.start) == "function" then
			local planet = Planets.ById[Planets.Default]
			local start = (controller :: any).start
			start(Vector3.new(planet.center.x, planet.center.y, planet.center.z), planet.radius)
			GravityAdapter.mode = "radial"
			return
		end
		warn("[Gravity] Vendor.GravityController failed to load; using polar mode:", controller)
	end
end

return GravityAdapter
