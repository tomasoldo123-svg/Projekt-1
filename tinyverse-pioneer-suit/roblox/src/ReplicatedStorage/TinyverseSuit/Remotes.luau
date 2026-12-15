--!strict
-- Remote contract. The server creates these (Remotes.server()), clients wait for them.
--
--   GetState      RemoteFunction  () -> { appearance, owned, firstTime }
--   Submit        RemoteFunction  (appearance, completeOnboarding: boolean) -> (ok, sanitizedAppearance)
--   SetSuitState  RemoteEvent     (key: "helmet" | "visor" | "lamp", value: boolean)
--   StateChanged  RemoteEvent     server -> client: (owned) after an unlock

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local DEFS: { [string]: string } = {
	GetState = "RemoteFunction",
	Submit = "RemoteFunction",
	SetSuitState = "RemoteEvent",
	StateChanged = "RemoteEvent",
}

local function folder(create: boolean): Instance
	local root = ReplicatedStorage:FindFirstChild("TinyverseSuitRemotes")
	if not root then
		if not create then
			return ReplicatedStorage:WaitForChild("TinyverseSuitRemotes")
		end
		root = Instance.new("Folder")
		root.Name = "TinyverseSuitRemotes"
		root.Parent = ReplicatedStorage
	end
	return root :: Instance
end

function Remotes.server(): { [string]: Instance }
	local root = folder(true)
	local out: { [string]: Instance } = {}
	for name, class in DEFS do
		local r = root:FindFirstChild(name)
		if not r then
			r = Instance.new(class)
			assert(r)
			r.Name = name
			r.Parent = root
		end
		out[name] = r :: Instance
	end
	return out
end

function Remotes.client(): { [string]: Instance }
	local root = folder(false)
	local out: { [string]: Instance } = {}
	for name in DEFS do
		out[name] = root:WaitForChild(name)
	end
	return out
end

return Remotes
