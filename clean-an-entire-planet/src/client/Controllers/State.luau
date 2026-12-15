--!strict
-- Client mirror of the server's profile view (read-only on the client: the server owns all values).
local Remotes = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Net.Remotes)

local State = {}
State.view = nil :: any
local changed = Instance.new("BindableEvent")
State.Changed = changed.Event
local notified = Instance.new("BindableEvent")
State.Notified = notified.Event -- (kind, data)

function State.start()
	Remotes.get("Sync").OnClientEvent:Connect(function(view)
		local previous = State.view
		State.view = view
		changed:Fire(view, previous)
	end)
	Remotes.get("Notify").OnClientEvent:Connect(function(kind, data)
		notified:Fire(kind, data)
	end)
end

function State.waitForView(): any
	while not State.view do
		State.Changed:Wait()
	end
	return State.view
end

return State
