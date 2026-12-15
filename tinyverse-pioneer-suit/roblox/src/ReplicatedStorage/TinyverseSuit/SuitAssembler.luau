--!strict
-- Builds the Explorer Suit onto an R15 character (or a local preview dummy).
--
--   SuitAssembler.apply(character, appearance)   -- (re)build, idempotent
--   SuitAssembler.setHelmet(character, on)        -- fast toggle, no rebuild
--   SuitAssembler.remove(character)               -- restore the original avatar
--
-- Assets contract (see docs/INTEGRATION.md):
--   ReplicatedStorage.TinyverseAssets.PioneerSuit.<mesh name>   MeshPart templates (from the FBX)
--   ReplicatedStorage.TinyverseAssets.Surfaces.<template>       SurfaceAppearance templates
-- Missing templates degrade gracefully: a missing SurfaceAppearance falls back to a Roblox
-- material, a missing mesh is skipped with one warning.
--
-- Everything is welded to the body part it was modelled for and scaled by that part's real
-- size, so the suit follows avatar body scaling, animations, seats, ragdolls and any gravity
-- direction (nothing here assumes world up).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(script.Parent.SuitCatalog)
local Manifest = require(script.Parent.PioneerManifest)
local Schema = require(script.Parent.AppearanceSchema)

type Appearance = Schema.Appearance

local SuitAssembler = {}

local SUIT_FOLDER = "TV_Suit"
local ORIG_ATTR = "TV_OrigTransparency"

-- Body parts hidden when the item that covers them is worn.
local COVERS = {
	Suit = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
		"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" },
	Gloves = { "LeftHand", "RightHand" },
	Boots = { "LeftFoot", "RightFoot" },
} :: { [string]: { string } }

-- Small high-frequency parts other clients hide at long range (SuitEffectsClient).
local DETAIL_ROLES = { Indicators = true, Metal = true, Accent = true, Straps = true, Emblem = true, Markings = true }

-- Fallback look when the SurfaceAppearance template is not available yet.
local FALLBACK = {
	Fabric = { Enum.Material.Fabric, nil },
	Panel = { Enum.Material.SmoothPlastic, nil },
	Accent = { Enum.Material.SmoothPlastic, nil },
	Titanium = { Enum.Material.Metal, Color3.fromHex("9EA3A8") },
	Aluminum = { Enum.Material.DiamondPlate, Color3.fromHex("B8BCC0") },
	Composite = { Enum.Material.SmoothPlastic, Color3.fromHex("1E2124") },
	Rubber = { Enum.Material.Rubber, Color3.fromHex("1A1B1D") },
} :: { [string]: { any } }

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, msg: string)
	if not warned[key] then
		warned[key] = true
		warn("[TinyverseSuit] " .. msg)
	end
end

local function assetsRoot(): Instance?
	return ReplicatedStorage:FindFirstChild("TinyverseAssets")
end

local function meshTemplate(name: string): MeshPart?
	local root = assetsRoot()
	local folder = root and root:FindFirstChild("PioneerSuit")
	local t = folder and folder:FindFirstChild(name, true)
	if t and t:IsA("MeshPart") then
		return t
	end
	warnOnce(name, "missing mesh template " .. name .. " (run StudioSetup after importing the FBX files)")
	return nil
end

local function surfaceTemplate(name: string): SurfaceAppearance?
	local root = assetsRoot()
	local folder = root and root:FindFirstChild("Surfaces")
	local t = folder and folder:FindFirstChild(name)
	if t and t:IsA("SurfaceAppearance") then
		return t
	end
	return nil
end

local function colorOf(id: string): Color3
	local e = Catalog.findColor(id)
	return if e then e.color else Color3.new(1, 1, 1)
end

-- Resolve the tint for a mesh entry from the appearance.
local function tintFor(tint: string?, a: Appearance): Color3?
	if tint == "primary" then
		return colorOf(a.primary)
	elseif tint == "secondary" then
		return colorOf(a.secondary)
	elseif tint == "accent" then
		return colorOf(a.accent)
	end
	return nil
end

local function styleMesh(part: MeshPart, entry: Manifest.MeshEntry, a: Appearance)
	local mat = entry.material
	if mat == "Glass" then
		local v = Catalog.findVisor(a.visor) or Catalog.Visors[1]
		part.Material = Enum.Material.Glass
		part.Color = v.color
		part.Transparency = v.transparency
		part.Reflectance = v.reflectance
		return
	elseif mat == "Neon" then
		part.Material = Enum.Material.Neon
		part.Color = if entry.tint == "screen" then Catalog.ScreenColor else Catalog.LampColor
		part.CastShadow = false
		return
	elseif mat == "Emblem" or mat == "Markings" then
		local templateName: string? = nil
		if mat == "Markings" then
			templateName = "Markings_Pioneer"
		else
			local e = Catalog.findEmblem(a.emblem)
			templateName = e and e.template
		end
		local sa = if templateName then surfaceTemplate(templateName :: string) else nil
		if sa then
			sa:Clone().Parent = part
			part.Transparency = 0
		else
			part.Transparency = 1 -- a decal without its texture would be a grey card: hide it
		end
		part.CastShadow = false
		return
	end

	local templateName = if mat == "Panel" then "Panel_" .. a.finish else mat
	local tint = tintFor(entry.tint, a)
	local sa = surfaceTemplate(templateName)
	if sa then
		local c = sa:Clone()
		if tint then
			c.Color = tint -- SurfaceAppearance tint multiplies the near-white ColorMap
		end
		c.Parent = part
		part.Color = tint or Color3.new(1, 1, 1)
	else
		local fb = FALLBACK[mat]
		if fb then
			part.Material = fb[1]
			part.Color = tint or fb[2] or Color3.new(0.8, 0.8, 0.8)
			if mat == "Panel" then
				part.Reflectance = if a.finish == "gloss" then 0.08 elseif a.finish == "satin" then 0.03 else 0
			end
		end
	end
end

local function scaleRatio(bodyPart: BasePart, partName: string): Vector3
	local base = Manifest.baseSizes[partName]
	if not base then
		return Vector3.one
	end
	return bodyPart.Size / base
end

local function equippedItems(a: Appearance): { string }
	local list = { a.helmet, a.suit, a.gloves, a.boots, a.backpack }
	for _, id in Catalog.AlwaysEquipped do
		table.insert(list, id)
	end
	for _, id in Catalog.Accessories do
		if a.accessories[id] then
			table.insert(list, id)
		end
	end
	return list
end

local function hidePart(p: BasePart)
	if p:GetAttribute(ORIG_ATTR) == nil then
		p:SetAttribute(ORIG_ATTR, p.Transparency)
	end
	p.Transparency = 1
	for _, d in p:GetChildren() do
		if d:IsA("Decal") and d.Name ~= "face" then
			if d:GetAttribute(ORIG_ATTR) == nil then
				d:SetAttribute(ORIG_ATTR, d.Transparency)
			end
			d.Transparency = 1
		end
	end
end

local function restorePart(p: Instance)
	local orig = p:GetAttribute(ORIG_ATTR)
	if typeof(orig) == "number" and (p:IsA("BasePart") or p:IsA("Decal")) then
		(p :: any).Transparency = orig
		p:SetAttribute(ORIG_ATTR, nil)
	end
end

local HEAD_ACCESSORY_TYPES = {
	[Enum.AccessoryType.Hat] = true,
	[Enum.AccessoryType.Hair] = true,
	[Enum.AccessoryType.Face] = true,
	[Enum.AccessoryType.Eyebrow] = true,
	[Enum.AccessoryType.Eyelash] = true,
}

-- Avatar accessories clip through hard-surface gear: body accessories are always hidden while
-- the suit is worn, head accessories only while the helmet is on.
local function updateAccessories(character: Model, helmetOn: boolean)
	for _, acc in character:GetChildren() do
		if acc:IsA("Accessory") then
			local handle = acc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				local isHead = HEAD_ACCESSORY_TYPES[acc.AccessoryType] == true
				if isHead and not helmetOn then
					restorePart(handle)
				else
					hidePart(handle)
				end
			end
		end
	end
end

function SuitAssembler.remove(character: Model)
	local f = character:FindFirstChild(SUIT_FOLDER)
	if f then
		f:Destroy()
	end
	for _, d in character:GetDescendants() do
		restorePart(d)
	end
	character:SetAttribute("TV_SuitApplied", nil)
end

-- Build (or rebuild) the suit. Returns the suit folder, or nil if the rig is not R15.
function SuitAssembler.apply(character: Model, appearance: Appearance): Folder?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		warnOnce("rig", "the Explorer Suit needs an R15 character; skipping " .. character.Name)
		return nil
	end
	local old = character:FindFirstChild(SUIT_FOLDER)
	if old then
		old:Destroy()
	end
	for _, d in character:GetDescendants() do
		restorePart(d)
	end

	local folder = Instance.new("Folder")
	folder.Name = SUIT_FOLDER

	-- Attachment points (tools, lights, effects). Created once per body part, rescaled each apply.
	for _, att in Manifest.attachments do
		local bodyPart = character:FindFirstChild(att.part)
		if bodyPart and bodyPart:IsA("BasePart") then
			local ratio = scaleRatio(bodyPart, att.part)
			local a = bodyPart:FindFirstChild(att.name) :: Attachment?
			if not a then
				a = Instance.new("Attachment")
				assert(a)
				a.Name = att.name
				a.Parent = bodyPart
			end
			assert(a)
			local r = att.rotation
			a.CFrame = CFrame.new(att.position * ratio) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
		end
	end

	for _, itemId in equippedItems(appearance) do
		local entry = Manifest.items[itemId]
		local info = Catalog.Items[itemId]
		if not entry or not info then
			continue
		end
		local itemFolder = Instance.new("Folder")
		itemFolder.Name = itemId
		itemFolder:SetAttribute("Category", info.category)
		itemFolder.Parent = folder
		for _, mesh in entry.meshes do
			local bodyPart = character:FindFirstChild(mesh.part)
			local template = meshTemplate(mesh.name)
			if not (bodyPart and bodyPart:IsA("BasePart") and template) then
				continue
			end
			local ratio = scaleRatio(bodyPart, mesh.part)
			if info.category == "Helmet" then
				-- heads are not box-shaped: scale the helmet uniformly by the larger horizontal axis
				local u = math.max(ratio.X, ratio.Z)
				ratio = Vector3.new(u, u, u)
			end
			local p = template:Clone()
			for _, ch in p:GetChildren() do
				if ch:IsA("SurfaceAppearance") then
					ch:Destroy()
				end
			end
			p.Name = mesh.role
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.Size = mesh.size * ratio
			p:SetAttribute("Role", mesh.role)
			p:SetAttribute("Part", mesh.part)
			if DETAIL_ROLES[mesh.role] then
				p:SetAttribute("TV_Detail", true)
				p.CastShadow = false
			end
			styleMesh(p, mesh, appearance)

			local offset = mesh.offset * ratio
			if mesh.material == "Glass" and info.category == "Helmet" then
				-- the visor hinges on a Motor6D so SuitEffectsClient can raise it
				local pivotAtt = bodyPart:FindFirstChild("TV_VisorPivot") :: Attachment?
				local pivot = if pivotAtt then pivotAtt.Position else Vector3.zero
				local m = Instance.new("Motor6D")
				m.Name = "TV_VisorHinge"
				m.Part0 = bodyPart
				m.Part1 = p
				m.C0 = CFrame.new(pivot)
				m.C1 = CFrame.new(pivot - offset)
				m.Parent = p
			else
				local w = Instance.new("Weld")
				w.Name = "TV_Weld"
				w.Part0 = bodyPart
				w.Part1 = p
				w.C0 = CFrame.new(offset)
				w.Parent = p
			end
			p.CFrame = bodyPart.CFrame * CFrame.new(offset)
			p.Parent = itemFolder
		end
		local covered = COVERS[info.category]
		if covered then
			for _, name in covered do
				local bp = character:FindFirstChild(name)
				if bp and bp:IsA("BasePart") then
					hidePart(bp)
				end
			end
		end
	end

	-- Shoulder lamp: real light, off by default (toggled through the TV_LampOn attribute)
	if appearance.accessories.Acc_ShoulderLight then
		local torso = character:FindFirstChild("UpperTorso")
		local att = torso and torso:FindFirstChild("TV_ShoulderLight")
		if att then
			local oldLamp = att:FindFirstChild("TV_Lamp")
			if oldLamp then
				oldLamp:Destroy()
			end
			local spot = Instance.new("SpotLight")
			spot.Name = "TV_Lamp"
			spot.Face = Enum.NormalId.Front
			spot.Angle = 55
			spot.Range = 40
			spot.Brightness = 2.2
			spot.Color = Color3.fromHex("FFE3C4")
			spot.Shadows = true
			spot.Enabled = character:GetAttribute("TV_LampOn") == true
			spot.Parent = att
		end
	end

	folder.Parent = character
	character:SetAttribute("TV_SuitApplied", true)
	SuitAssembler.setHelmet(character, appearance.helmetOn)
	return folder
end

-- Toggle the helmet without rebuilding (the face shows when the helmet is off).
function SuitAssembler.setHelmet(character: Model, on: boolean)
	character:SetAttribute("TV_HelmetOn", on)
	local folder = character:FindFirstChild(SUIT_FOLDER)
	if not folder then
		return
	end
	for _, itemFolder in folder:GetChildren() do
		if itemFolder:GetAttribute("Category") == "Helmet" then
			for _, p in itemFolder:GetChildren() do
				if p:IsA("BasePart") then
					if p:GetAttribute("BaseTransparency") == nil then
						p:SetAttribute("BaseTransparency", p.Transparency)
					end
					p.Transparency = if on then p:GetAttribute("BaseTransparency") :: number else 1
				end
			end
		end
	end
	updateAccessories(character, on)
end

-- Equipment status for other systems (e.g. survival stats): which items are worn.
function SuitAssembler.getEquipped(character: Model): { [string]: boolean }
	local out = {}
	local folder = character:FindFirstChild(SUIT_FOLDER)
	if folder then
		for _, f in folder:GetChildren() do
			out[f.Name] = true
		end
	end
	return out
end

return SuitAssembler
