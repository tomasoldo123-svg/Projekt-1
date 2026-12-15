--!strict
-- Single place that names every remote. Server creates them; clients wait for them.
-- Payload contracts are documented in docs/API_CONTRACTS.md. Never trust client payloads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	-- client -> server
	"Collect", -- (planetId: string, ids: {number})
	"Buy", -- (kind: "Tool"|"Storage", id: string)
	"Equip", -- (kind: "Tool"|"Storage", id: string)
	"SetSetting", -- (key: string, value: any)
	"SkipTutorial", -- ()
	"PromptCosmetic", -- (cosmeticOrBundleId: string)
	"EquipCosmetic", -- (slot: string, id: string?)
	-- server -> client
	"CollectResult", -- (accepted: {number}, rejected: {number})
	"Sync", -- (view: table) profile view, see GameplayService.view
	"PlanetBits", -- (planetId: string, part: number, partCount: number, data: string) Bitset.encode, split
	"Notify", -- (kind: string, data: table) toasts, stage-ups, mission complete, errors
}

local Remotes = {}
local folder: Folder

if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	folder = if existing and existing:IsA("Folder") then existing else Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in NAMES do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Remotes.get(name: string): RemoteEvent
	assert(table.find(NAMES, name), "unknown remote " .. name)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
