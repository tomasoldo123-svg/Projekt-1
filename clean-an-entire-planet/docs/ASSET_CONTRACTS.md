# ASSET CONTRACTS & REGISTRY

Units: studs. Y up. One MeshPart per prop where possible. Mobile budget first.

## Global rules
- Triangles: rubbish ≤ 300, tools ≤ 2,000, stations ≤ 8,000, robots ≤ 3,000, vehicles ≤ 8,000.
- Textures: 512² (rubbish share one 1024² atlas), SurfaceAppearance only on tools, stations and vehicles.
- CollisionFidelity Box for rubbish (they're non-colliding anyway), Hull for stations. CastShadow off for rubbish.
- Pivot at the base centre (props) or the grip (tools). Name exactly as below.
- Mark anything temporary with attribute `Placeholder = true`.

## Rubbish (ReplicatedStorage.Assets.Rubbish.<TypeId>) — owner: Astra
| TypeId | Size (x,y,z) | Notes |
|---|---|---|
| Bottle | 0.5,1.4,0.5 | 3 colour variants via Color, not new meshes |
| Can | 0.5,0.9,0.5 | dented |
| Paper | 0.7,0.7,0.7 | crumpled |
| Cardboard | 1.6,1.1,1.3 | half-open flap |
| GlassJar | 0.6,0.9,0.6 | Glass material, transparency 0.3 |
| ScrapMetal | 1.8,0.4,1.0 | bent sheet |
| Tire | 2.2,0.8,2.2 | lying flat |
| Electronics | 1.4,0.9,1.0 | old monitor/console |
| Barrel | 2.0,2.8,2.0 | rusty, hazard band |
| Machinery | 4.0,3.0,3.0 | broken generator |
Must be a single BasePart (MeshPart). Renderer sets CFrame with Y along the surface normal; keep sizes within ±20% of the table so server reach checks stay fair.

## Tools (ServerStorage.Tools.<ToolId> as Roblox Tool) — owner: Astra; wiring: Claude (EQ-02)
Handle + an Attachment or Part named `Nozzle` at the intake (collection animation target). Silhouettes: Config/Equipment `silhouette`, concept board "Equipment tiers 1–5".

## Stations — owner: Astra
`RecycleStation_<StationId>` Model, PrimaryPart = pad (≥18 studs wide, flat), conveyor, hopper, sorter; animated belts via Texture offset (client). `UpgradeStation` Model with PrimaryPart holding ProximityPrompt `OpenShop`.

## Restoration art — owner: Astra
Under `Planet_EDEN/Restoration`, any BasePart/ParticleEmitter/Light/Beam with attributes `Region` (region id), `MinStage` (0–5), optional `MaxStage`, optional `BaseTransparency`. Examples: dead trunks (MaxStage 1), leafy canopies (MinStage 2), brown water (MaxStage 2), clear water (MinStage 3), birds emitter (MinStage 3), waterfall (MinStage 4).

## Audio — owner: Astra (licensed or original only)
AUD-01 collect pops ×4 variants (soft, short, < 0.2 s) · AUD-02 vacuum loop per tool class · AUD-03 recycle machine + coin chime · AUD-04 stage-up sting · AUD-05 planet complete theme · AUD-06 EDEN ambient music (polluted + restored layers). Current placeholder: `rbxasset://sounds/electronicpingshort.wav`.

## TINYVERSE reuse — evaluation checklist (do on the owner's PC, GRAV-01/ART-00)
Copy, never move. For each candidate record: path, licence/origin, tri count, texture size, scripts inside (strip survival logic), verdict.
| Candidate | Likely verdict | Why |
|---|---|---|
| Radial gravity + camera | **Reuse if stable** | Core to the USP; test walk/run/jump/respawn/mobile/2 players |
| Spherical planet terrain/meshes | Reuse for EDEN base | Re-texture to polluted palette, keep ≤ 1 draw-heavy mesh |
| Rocks, mountains, vegetation | Reuse | Fill regions; vegetation becomes stage-tagged restoration art |
| Lighting, atmosphere, weather | Reuse lighting; skip weather v1 | Weather fights readability |
| Spacesuits, character animations | Reuse | Base for cosmetics |
| Rovers | Reuse for Cleaning Rover (VEH-01) | Add vacuum + container |
| Spaceships | Reuse for planet travel cutscene | No spaceflight sim in v1 |
| Research stations, sci-fi buildings | Reuse as Landing base, Upgrade Station | |
| Survival systems (hunger, O₂, crafting) | **Do not import** | Out of scope |

## Million-objects hooks (added with MILLION_OBJECTS.md)
- `ReplicatedStorage.Assets.LitterCarpet` (BasePart, flat, ~17×17 studs, tileable dirty-ground texture). It replaces the far-LOD placeholder. The code sets Size, CFrame, Color and Transparency.
- Planet-wide art: any instance under `Planet_<ID>/Restoration` with attribute `Milestone = <count>` (number) is shown once the player's validated count reaches it. It may also carry `Region` / `MinStage` / `MaxStage`; without `Region` it counts planet-wide.
- VFX-01 butterflies/birds particle textures (replace the placeholder sparkle in RestorationController `ambientLife`).
- AUD-07 milestone fanfare (short, 3 sizes: small <10k, medium <250k, big ≥250k). AUD-08 1M restoration cinematic music, ~18 s, before→after swell.
