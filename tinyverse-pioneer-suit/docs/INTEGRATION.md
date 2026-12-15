# Pioneer Suit — integration guide

How to bring the kit into the TINYVERSE place and how its systems talk to the rest of the game.
The kit adds new folders only. It does not edit, replace or delete any existing script, model,
DataStore key or movement system.

## 1. Import steps (Studio)

1. **Code.** Sync `roblox/default.project.json` with Rojo. It maps only these three folders:
   - `ReplicatedStorage.TinyverseSuit`
   - `ServerScriptService.TinyverseSuit`
   - `StarterPlayer.StarterPlayerScripts.TinyverseSuit`

   You can also copy those three folders in by hand.
2. **Meshes.** Use File → Import 3D on each `assets/meshes/*.fbx` with the default options. Mesh names must stay as exported (`<Item>__<BodyPart>__<Role>`).
3. **Textures.** Upload `assets/textures/*.png` with Asset Manager → Bulk Import, then paste the ids into `TEXTURE_IDS` at the top of `roblox/studio/StudioSetup.luau`.
4. **Setup script.** Paste `StudioSetup.luau` into the command bar and run it. It:
   - creates `ReplicatedStorage.TinyverseAssets.{PioneerSuit, Surfaces}`
   - moves the imported MeshParts there with cosmetic-only physics
   - builds the SurfaceAppearance templates
   - prints a report of anything missing

   It is safe to run again, and it never touches instances it did not create.
5. **Animations.**
   1. Insert each `roblox/animations/*.rbxmx` (right-click a rig → Insert from File).
   2. Open it in the Animation Editor and publish it.
   3. Paste the ids into `Catalog.Animations` in `SuitCatalog.luau`.
6. **Station.** Optional: tag a placeholder part `TV_SuitStationSpot` where the locker should stand. `Bootstrap` builds a Suit Station there.
7. Play-test. Without textures the suit already shows, using Roblox-material fallbacks. Without animation ids, the game's own animations are left untouched.

Steps 2 to 4 need Studio and an account that can upload assets, so they have not been done from
this kit.

## 2. Runtime architecture

```
Server                                         Client (each player)
AppearanceService ── loads/saves ─▶ AppearanceStore (DataStore or your backend)
   │  sanitize(raw, Ownership.forPlayer)        CustomizationController
   │  SuitAssembler.apply(character)  ◀─Submit──   ├─ CustomizationUI (2D panels)
   │                                  ─GetState─▶  ├─ PreviewStage (3D bay, local only)
   └─ SetSuitState (helmet / visor / lamp)       ├─ SuitEffectsClient (visor, LOD, dirt, wrist UI)
OwnershipProvider ── resolver hook               └─ SuitAnimations (gestures)
SuitStation (locker + ProximityPrompt)
```

- **The server is the only authority.** Every submission goes through `Schema.sanitize` with the player's real ownership, so locked, unknown, roadmap or unowned values fall back to defaults. Remotes are rate-limited (Submit 1 s, SetSuitState 0.2 s).
- **The suit is welded, not rigged.** Each mesh is welded to the R15 part it was modelled for and scaled by that part's real size. So it follows the game's existing animations, avatar scaling, seats (rover, cockpit), ragdolls and custom gravity. No Humanoid or movement code is replaced. Covered body parts get `Transparency = 1` and are restored on removal.
- **The preview bay is client-only.** It is built at y = 4000, so the world, the network and other players are unaffected.

## 3. Contracts

### Remotes (`ReplicatedStorage.TinyverseSuitRemotes`)

| Name | Type | Payload |
| --- | --- | --- |
| `GetState` | RemoteFunction | → `{ appearance, owned, firstTime }` |
| `Submit` | RemoteFunction | `(appearance, completeOnboarding?)` → `(ok, savedAppearance)` |
| `SetSuitState` | RemoteEvent | `("helmet" \| "visor" \| "lamp", boolean)` |
| `StateChanged` | RemoteEvent | server → client: new `owned` snapshot |

### Server API

```lua
local Ownership = require(ServerScriptService.TinyverseSuit.OwnershipProvider)
Ownership.setResolver(function(player, unlock) -- unlock = { kind, key, text }
	return Progression.has(player, unlock.key)  -- your existing system; nothing is duplicated
end)
Ownership.notifyChanged(player)                -- after a grant: refreshes that player's UI

local Store = require(ServerScriptService.TinyverseSuit.AppearanceStore)
Store.setBackend({ load = function(p) ... end, save = function(p, data) ... end })
-- Default backend: DataStore "TV_ExplorerAppearance_v1", key "u_<UserId>", UpdateAsync + retry.
-- A failed load is never overwritten with defaults.

local Appearance = require(ServerScriptService.TinyverseSuit.AppearanceService)
Appearance.get(player)          -- current appearance (copy)
Appearance.isOnboarded(player)
Appearance.setHelmet(player, on) -- e.g. force the helmet on in vacuum / toxic zones
Appearance.Changed:Connect(function(player, appearance) end)
```

Until a resolver is installed, the server-side Player attribute `TV_Unlock_<key> = true` grants an
unlock. That is handy for tests and simple achievement scripts. Attributes a client sets on its own
Player do not replicate to the server, so a client cannot grant itself an unlock this way.

### Attributes

| On | Attribute | Set by | Meaning |
| --- | --- | --- | --- |
| Character | `TV_Environment` | gameplay (server) | `"Desert" \| "Snow" \| "Rain" \| "Cold" \| "Cave"`; anything else cleans the suit over time |
| Character | `TV_SuitApplied`, `TV_HelmetOn`, `TV_VisorOpen`, `TV_LampOn` | kit (server) | read-only state for other systems |
| Player | `TV_Mission`, `TV_Planet`, `TV_Objective`, `TV_Hazard` (string), `TV_Temperature` (°C), `TV_Oxygen`, `TV_Battery` (0..1) | gameplay | shown on the wrist computer |
| Player | `TV_Unlock_<key>` | progression (server) | grants a catalog unlock |
| Tool | `TV_ToolKind` | tools owner | `Pickaxe`, `MiningDrill`, `Axe`, `Scanner`, `NavigationUnit`, `ConstructionMultitool`, `Flashlight`. Picks the visible holster point (also matched by tool name) |
| Tool | `TV_HolsterOffset` | tools owner | optional CFrame for the stowed pose |

### Client signals (`ReplicatedStorage.TinyverseSuitClient`)

- `OpenOutfitting:Fire("station")` opens the bay from anywhere.
- `ExpeditionBegin` fires once after onboarding is confirmed or skipped. Hook the first-expedition cinematic here.
- `OutfittingOpen` (BoolValue) is true while the bay is open. Use it to hide the HUD and pause prompts.

### Mount points (Attachments, created on the character)

`TV_ToolMount_Back`, `TV_ToolMount_PackSide`, `TV_ToolMount_HipLeft`, `TV_ToolMount_HipRight`,
`TV_ToolMount_Chest`, `TV_ShoulderLight`, `TV_WristScreen`, `TV_VisorPivot`, `TV_HelmetLamp`,
`TV_BackpackStatus`, `TV_DustEmitter`.

Stowed tools are shown read-only at these points by `EquipmentMounts`. Tools are only displayed;
the existing inventory stays the owner of the Tool instances.

## 4. Animations

| Clip | Length | Priority | Use |
| --- | --- | --- | --- |
| `TV_Idle` | 4.0 s loop | Idle | breathing, weight shift, glance |
| `TV_Walk` | 1.0 s loop | Movement | heavier explorer gait |
| `TV_Run` | 0.66 s loop | Movement | with flight phase |
| `TV_WristCheck` | 2.4 s | Action | raise forearm, read, tap, lower (key **J**) |
| `TV_VisorToggle` | 0.95 s | Action | hand to visor, plays when the visor attribute flips |

- The poses are authored as R15 `Motor6D.Transform` rotations. They are baked at 15 keys/s with linear easing, so playback does not depend on easing tokens.
- The wrist-check arm poses were solved numerically against the rig, so the screen faces the visor.
- Movement clips are applied **only** if `Catalog.ReplaceMovementAnimations = true` (default `false`). Turn that on together with whoever owns character movement.
- Gestures are skipped while seated, so the rover or cockpit pose wins.

## 5. Performance budget

| Item | Meshes | Triangles |
| --- | ---: | ---: |
| Helmet | 8 | 9,452 |
| Suit | 43 | 23,496 |
| Wrist computer | 6 | 1,820 |
| Gloves | 8 | 4,872 |
| Boots | 12 | 8,864 |
| Backpack | 9 | 4,378 |
| Shoulder light / antenna / thigh pouch | 7 | 1,732 |
| **Total** | **93** | **54,614** |

- The largest single mesh is 3,820 triangles, well under Roblox's per-mesh limit.
- MeshParts use `RenderFidelity.Automatic`, so the engine's own LOD applies.
- Other players' small detail parts (LEDs, straps, decals, trims) are hidden beyond 140 studs.
- Environment particles scale with the graphics quality setting.
- Texture memory is 9 PBR sets at 1024², shared by every player, plus four RGBA decals. Tinting is per instance and costs no texture memory.
- **Recommended before a public release:** run the Studio microprofiler with 20+ suited players on mobile. If needed, lower `LOD_DISTANCE` or merge the suit's detail meshes per body part. That reduces the 93 parts to about 40 at the cost of fewer tint zones.

## 6. Monetization and fairness rules followed

- Every suit item is cosmetic. Nothing in the kit reads appearance data to change stats, oxygen, speed or protection.
- `OwnershipProvider` treats `premium` unlocks as not owned, and nothing is for sale. No purchase prompt, product id or paid randomized reward exists in the code.
- Roadmap tiers are shown as "In development". There are no countdowns, fake scarcity or discount displays.

## 7. Known limitations

- Not yet imported into or tested in Studio. Expect to adjust weld offsets by a few hundredths of a stud on non-default body proportions or Rthro scales.
- `SurfaceAppearance` texture ids cannot be set at runtime, so templates are made once by `StudioSetup` and cloned. Tinting through `SurfaceAppearance.Color` is supported at runtime ([announcement](https://devforum.roblox.com/t/full-release-surfaceappearance-tinting/3129960), [API reference](https://create.roblox.com/docs/reference/engine/classes/SurfaceAppearance)).
- The helmet hides the player's own hats while it is worn. Hats come back when the helmet is taken off.
- The cinematic, tiers 2–5 and real progression hooks are left to the TINYVERSE owners (see `COLLABORATION.md`).
