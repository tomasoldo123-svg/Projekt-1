# API CONTRACTS

Changing anything here needs both agents to agree (log it in CHANGELOG.md).

## Remotes (`ReplicatedStorage.Remotes`, all RemoteEvent)
| Name | Direction | Payload | Server rules |
|---|---|---|---|
| Collect | C→S | `(planetId: string, ids: {number})` ≤40 ids | rate 12 req/s; full validation; amounts never from client |
| CollectResult | S→C | `(accepted: {number}, rejected: {number})` | |
| Buy | C→S | `(kind: "Tool"\|"Storage", id: string)` | `Progression.buy` |
| Equip | C→S | `(kind, id)` | must own |
| SetSetting | C→S | `(key, value)` keys: music, sfx (0–1), reducedMotion, autoCollect (bool), graphics (Auto/Low/Medium/High) | type-checked, clamped |
| SkipTutorial | C→S | `()` | |
| PromptCosmetic | C→S | `(cosmeticOrBundleId)` | blocked during onboarding and while productId = 0 |
| EquipCosmetic | C→S | `(slot, id?)` | must own; sets player attribute `Cosmetic_<slot>` |
| Sync | S→C | view table (below) | coalesced ≤4/s |
| PlanetBits | S→C | `(planetId, part, partCount, data)` — concatenate parts, then `Bitset.decode` | once per planet load |
| Notify | S→C | `(kind, data)` kinds: Recycled, MissionComplete, RegionStage, Milestone `{at,title,credits,tool?,storage?,cosmetics,envText?,finale}`, PlanetComplete `{planet,cleaned,lifetime,bestRate,playSeconds,regions,nextPlanet?,nextReleased,together}`, Bought, BuyFailed, Cosmetic, CosmeticPurchased, Info | |

## Sync view
`credits, inventoryCount, inventory{typeId=n}, capacity, equippedTool, equippedStorage, tools{}, storage{}, planet, planetPct, regions{id={pct,stage}}, mission{index,progress}, tutorialDone, settings{}, cosmetics{owned,equipped}, stats{}, shopUnlocked, ephemeral, cleaned, total, remaining, rate, bestRate, lifetime, together, community, milestoneLast, milestoneNext, envLevel, completed, unlockedPlanets{}`

## HUD element names (Astra may restyle; keep names so code keeps working)
`PlayerGui.HUD`: `Credits/Amount`, `TrashCounter/{Count,Progress/Fill,PlanetPct,Stats}`, `CounterChips/{Lifetime,Together,Community}`, `MilestoneBanner` (created on demand), `Restoration/{Region,RegionPct,RegionBar/Fill,Planet}`, `Mission/{Title,Line,Progress/Fill,SkipTutorial}`, `Storage/{Amount,Bar/Fill,Burst}`, `UpgradesButton`, `AutoToggle`, `CollectButton` (touch only), `Shop/{Close,List}`, `Toasts`.
Preferred path for the art pass: build the polished ScreenGui in Studio as `StarterGui.HUD` with these names; HUDController will be switched to bind to it (task UI-02) instead of building its own.

## World anchors (Workspace)
`Planet_<ID>` model. Inside: `Gameplay/RecycleStation_<StationId>` (Model, PrimaryPart = pad), `Gameplay/UpgradeStation` (PrimaryPart with ProximityPrompt named `OpenShop`), `Restoration/…` (stage-tagged art, see ASSET_CONTRACTS). If missing, WorldService builds placeholders.

## Asset hooks
`ReplicatedStorage.Assets.Rubbish.<TypeId>` — MeshPart replaces the placeholder primitive (see ASSET_CONTRACTS).
`ReplicatedStorage.Shared.Vendor.GravityController` — `{ start(center: Vector3, radius: number), stop() }`.

`PlayerGui.RestorationCinematic` is created by CinematicController for the 1M sequence and destroyed after it.
