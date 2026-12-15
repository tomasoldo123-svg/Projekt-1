--!strict
-- TINYVERSE Explorer Suit — one-time Studio setup (paste into the Studio command bar, or run as a
-- plugin script). Safe to run again: it only creates / updates instances it marked itself
-- (attribute TV_Generated) and never deletes anything.
--
-- Before running:
--   1. Sync the Luau with Rojo (roblox/default.project.json), or copy the three folders in.
--   2. Import every assets/meshes/*.fbx with the 3D Importer (File > Import 3D). Keep the
--      default options; the imported Models can stay wherever the importer put them.
--   3. Upload the PNGs from assets/textures (Asset Manager > Bulk Import) and paste the
--      resulting asset ids into TEXTURE_IDS below. Leave an entry blank to keep the Roblox-
--      material fallback for that material.
--
-- What it does:
--   * creates ReplicatedStorage.TinyverseAssets.{PioneerSuit, Surfaces}
--   * moves every imported MeshPart whose name is in PioneerManifest into PioneerSuit and sets
--     cosmetic-only physics (no collision / query / touch, massless, unanchored)
--   * builds SurfaceAppearance templates from TEXTURE_IDS
--   * prints a report of missing meshes and textures

local TEXTURE_IDS: { [string]: { [string]: string } } = {
	-- PBR sets: ColorMap / NormalMap / RoughnessMap / MetalnessMap ("rbxassetid://123")
	Panel_matte = { Color = "", Normal = "", Roughness = "", Metalness = "" },
	Panel_satin = { Color = "", Normal = "", Roughness = "", Metalness = "" },
	Panel_gloss = { Color = "", Normal = "", Roughness = "", Metalness = "" },
	Fabric = { Color = "", Normal = "", Roughness = "", Metalness = "" },
	Accent = { Color = "", Normal = "", Roughness = "", Metalness = "" },
	Titanium = { Color = "", Normal = "", Roughness = "", Metalness = "" },
	Aluminum = { Color = "", Normal = "", Roughness = "", Metalness = "" },
	Composite = { Color = "", Normal = "", Roughness = "", Metalness = "" },
	Rubber = { Color = "", Normal = "", Roughness = "", Metalness = "" },
	-- Decals (RGBA, colour only)
	Emblem_Core = { Color = "" },
	Emblem_Survey = { Color = "" },
	Emblem_Signal = { Color = "" },
	Markings_Pioneer = { Color = "" },
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Manifest = require(ReplicatedStorage:WaitForChild("TinyverseSuit"):WaitForChild("PioneerManifest")) :: any

local function ensureFolder(parent: Instance, name: string): Instance
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f:SetAttribute("TV_Generated", true)
		f.Parent = parent
	end
	return f :: Instance
end

local root = ensureFolder(ReplicatedStorage, "TinyverseAssets")
local meshFolder = ensureFolder(root, "PioneerSuit")
local surfFolder = ensureFolder(root, "Surfaces")

-- 1. Collect wanted mesh names from the manifest -----------------------------------------
local wanted: { [string]: boolean } = {}
local wantedCount = 0
for _, item in Manifest.items do
	for _, m in item.meshes do
		wanted[m.name] = true
		wantedCount += 1
	end
end

-- 2. Move imported MeshParts into the template folder ------------------------------------
local moved, already = 0, 0
local function adopt(mp: MeshPart)
	if mp:IsDescendantOf(meshFolder) then
		already += 1
	else
		local existing = meshFolder:FindFirstChild(mp.Name)
		if existing and existing ~= mp then
			if existing:GetAttribute("TV_Generated") then
				existing.Parent = nil -- replace our own older copy (re-import)
			else
				warn("[StudioSetup] " .. mp.Name .. " already exists and is not ours; skipped")
				return
			end
		end
		moved += 1
	end
	mp.Anchored = false
	mp.CanCollide = false
	mp.CanQuery = false
	mp.CanTouch = false
	mp.Massless = true
	mp.CastShadow = true
	mp.RenderFidelity = Enum.RenderFidelity.Automatic
	mp.CollisionFidelity = Enum.CollisionFidelity.Box
	mp:SetAttribute("TV_Generated", true)
	mp.Parent = meshFolder
end

for _, container in { workspace, ReplicatedStorage, game:GetService("ServerStorage") } do
	for _, d in container:GetDescendants() do
		if d:IsA("MeshPart") and wanted[d.Name] then
			adopt(d)
		end
	end
end

-- 3. SurfaceAppearance templates -----------------------------------------------------------
local isDecal = { Emblem_Core = true, Emblem_Survey = true, Emblem_Signal = true, Markings_Pioneer = true }
local built, skipped = 0, {} :: { string }
for name, maps in TEXTURE_IDS do
	if (maps.Color or "") == "" then
		table.insert(skipped, name)
		continue
	end
	local sa = surfFolder:FindFirstChild(name)
	if sa and not sa:GetAttribute("TV_Generated") then
		warn("[StudioSetup] Surfaces." .. name .. " exists and is not ours; left unchanged")
		continue
	end
	if not sa then
		sa = Instance.new("SurfaceAppearance")
		sa.Name = name
		sa:SetAttribute("TV_Generated", true)
		sa.Parent = surfFolder
	end
	local s = sa :: SurfaceAppearance
	-- Note: ColorMap etc. are plugin/command-bar-only properties; that is why templates are
	-- built here once and cloned at runtime.
	s.ColorMap = maps.Color
	s.NormalMap = maps.Normal or ""
	s.RoughnessMap = maps.Roughness or ""
	s.MetalnessMap = maps.Metalness or ""
	s.AlphaMode = if isDecal[name] then Enum.AlphaMode.Transparency else Enum.AlphaMode.Overlay
	built += 1
end

-- 4. Report ---------------------------------------------------------------------------------
local missing = {}
for name in wanted do
	if not meshFolder:FindFirstChild(name) then
		table.insert(missing, name)
	end
end
table.sort(missing)
table.sort(skipped)
print(("[StudioSetup] meshes: %d/%d in place (%d moved now)"):format(wantedCount - #missing, wantedCount, moved))
if #missing > 0 then
	warn("[StudioSetup] missing meshes (import the FBX that contains them): " .. table.concat(missing, ", "))
end
print(("[StudioSetup] surface templates built/updated: %d"):format(built))
if #skipped > 0 then
	warn("[StudioSetup] no texture ids yet (Roblox-material fallback is used): " .. table.concat(skipped, ", "))
end
print("[StudioSetup] Empty importer Models left in Workspace can be deleted by hand once you have checked them.")
