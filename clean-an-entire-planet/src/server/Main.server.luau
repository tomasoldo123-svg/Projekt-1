--!strict
-- Server entry point. Order matters: world anchors and data must exist before gameplay wires remotes.
local Services = script.Parent:WaitForChild("Services")

require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Net"):WaitForChild("Remotes"))
require(Services.WorldService).start()
require(Services.CommunityService).start()
require(Services.GameplayService).start()
require(Services.MonetizationService).start()
require(Services.PlayerDataService).start() -- last: PlayerAdded fires onLoaded callbacks registered above

print("[CleanAnEntirePlanet] server ready")
