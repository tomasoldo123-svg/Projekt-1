--!strict
-- Visible stowed equipment: when a tool sits in the player's Backpack (not in hand), a visual
-- copy hangs on the suit at its mount point (pickaxe on the pack, scanner on the hip, ...).
--
-- This module only READS the existing inventory (player.Backpack / equipped Tool). It never
-- moves, creates or deletes tools, so it cannot conflict with the hotbar or inventory system.
--
-- How a tool declares its kind (first match wins):
--   1. Tool attribute  TV_ToolKind = "Pickaxe" | "Axe" | "MiningDrill" | "Scanner" | ...
--   2. Tool name contains the kind (case-insensitive), e.g. "Basic Pickaxe"
-- Optional Tool attribute TV_HolsterOffset (CFrame) fine-tunes the hang for a specific model.
-- Run on the server (visuals replicate). Call EquipmentMounts.track(player) once per player.

local Catalog = require(script.Parent.SuitCatalog)

local EquipmentMounts = {}

local FOLDER = "TV_Stowed"

local function kindOf(tool: Tool): string?
	local attr = tool:GetAttribute("TV_ToolKind")
	if typeof(attr) == "string" and Catalog.ToolMounts[attr] then
		return attr
	end
	local lname = string.lower(tool.Name)
	for kind in Catalog.ToolMounts do
		if string.find(lname, string.lower(kind), 1, true) then
			return kind
		end
	end
	return nil
end

local function findAttachment(character: Model, name: string): Attachment?
	for _, d in character:GetDescendants() do
		if d:IsA("Attachment") and d.Name == name then
			return d
		end
	end
	return nil
end

-- Make a non-interactive visual copy of a tool's parts, pivoted on its Handle.
local function visualCopy(tool: Tool): Model?
	local handle = tool:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = tool.Name
	local copies: { [BasePart]: BasePart } = {}
	for _, d in tool:GetDescendants() do
		if d:IsA("BasePart") then
			local c = d:Clone()
			for _, ch in c:GetChildren() do
				if ch:IsA("Script") or ch:IsA("LocalScript") or ch:IsA("TouchTransmitter")
					or ch:IsA("JointInstance") or ch:IsA("WeldConstraint") or ch:IsA("Sound") then
					ch:Destroy()
				end
			end
			c.Anchored = false
			c.CanCollide = false
			c.CanQuery = false
			c.CanTouch = false
			c.Massless = true
			c.Parent = model
			copies[d] = c
		end
	end
	local root = copies[handle]
	model.PrimaryPart = root
	for orig, c in copies do
		if c ~= root then
			local w = Instance.new("Weld")
			w.Part0 = root
			w.Part1 = c
			w.C0 = handle.CFrame:ToObjectSpace(orig.CFrame)
			w.Parent = c
		end
	end
	return model
end

function EquipmentMounts.refresh(player: Player)
	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not character or not backpack then
		return
	end
	local folder = character:FindFirstChild(FOLDER)
	if folder then
		folder:Destroy()
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = FOLDER
	local used: { [string]: boolean } = {}
	for _, tool in backpack:GetChildren() do
		if not tool:IsA("Tool") then
			continue
		end
		local kind = kindOf(tool)
		local mountName = kind and Catalog.ToolMounts[kind]
		if not mountName or used[mountName] then
			continue
		end
		local att = findAttachment(character, mountName)
		local model = att and visualCopy(tool)
		if att and model and model.PrimaryPart then
			used[mountName] = true
			local parent = att.Parent :: BasePart
			local offset = tool:GetAttribute("TV_HolsterOffset")
			local hang = att.CFrame * (if typeof(offset) == "CFrame" then offset else CFrame.identity)
			local w = Instance.new("Weld")
			w.Name = "TV_HolsterWeld"
			w.Part0 = parent
			w.Part1 = model.PrimaryPart
			w.C0 = hang
			w.Parent = model.PrimaryPart
			model.PrimaryPart.CFrame = parent.CFrame * hang
			model:SetAttribute("ToolKind", kind)
			model.Parent = newFolder
		end
	end
	newFolder.Parent = character
end

-- Keeps the stowed visuals in sync with the inventory. Returns a cleanup function.
function EquipmentMounts.track(player: Player): () -> ()
	local conns: { RBXScriptConnection } = {}
	local pending = false
	local function schedule()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			EquipmentMounts.refresh(player)
		end)
	end
	local function hookBackpack(bp: Instance)
		table.insert(conns, bp.ChildAdded:Connect(schedule))
		table.insert(conns, bp.ChildRemoved:Connect(schedule))
		schedule()
	end
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then
		hookBackpack(bp)
	end
	table.insert(conns, player.ChildAdded:Connect(function(c)
		if c:IsA("Backpack") then
			hookBackpack(c)
		end
	end))
	table.insert(conns, player.CharacterAdded:Connect(function(char)
		-- wait until the suit has created its attachment points
		if not char:GetAttribute("TV_SuitApplied") then
			char:GetAttributeChangedSignal("TV_SuitApplied"):Wait()
		end
		schedule()
	end))
	return function()
		for _, c in conns do
			c:Disconnect()
		end
	end
end

return EquipmentMounts
