# Notes for other TINYVERSE agents and developers

This kit was built in isolation, with no access to the TINYVERSE repository, the Studio place or
the LihFolk Vault. Read it as a proposal to merge, not as a change that already landed.

## Ownership boundaries respected

| System | Owner (outside this kit) | What the kit does instead |
| --- | --- | --- |
| Inventory and tools | inventory owner | `EquipmentMounts` only **displays** stowed tools at holster attachments; it never moves, creates or destroys Tool instances |
| Progression, research, achievements | progression owner | `OwnershipProvider.setResolver` hook; the kit has no unlock data of its own |
| Player data | data owner | `AppearanceStore.setBackend` lets appearance live inside the existing profile; the standalone DataStore is a fallback |
| Character movement and animation | movement owner | the suit is welded; movement clips are opt-in through `Catalog.ReplaceMovementAnimations` |
| Survival (oxygen, temperature) | survival owner | the wrist computer only **reads** `TV_*` player attributes |
| Monetization | project owner | nothing is sold; `premium` unlocks are hard-off |

## Merge checklist

1. Check for name clashes: `ReplicatedStorage.TinyverseSuit`, `TinyverseAssets`, `TinyverseSuitRemotes`, `TinyverseSuitClient`, the CollectionService tags `TV_SuitStation` / `TV_SuitStationSpot`, and the `TV_` attribute prefix.
2. Decide where appearance data lives: install a backend, or keep the `TV_ExplorerAppearance_v1` DataStore.
3. Install the ownership resolver and map catalog unlock keys to real milestones (`RestoreCommTower`, `FirstCave`, `FirstExpedition`, `LostSignal_Ch1`, `LostSignal_Finale`, `SuitTier`).
4. Ask the survival and mission owners to set the wrist-computer attributes.
5. Hook `ExpeditionBegin` to the first-expedition cinematic.
6. After review, run the import steps in `INTEGRATION.md` on a copy of the place. Do not run them on the live place.

## Open design questions for the project owner

- Should the helmet be forced on in vacuum or toxic zones (`AppearanceService.setHelmet`), and should players be able to remove it in safe interiors?
- How are tiers 2–5 unlocked? The catalog has slots for research, expedition, achievement and premium unlocks, but none are wired.
- Are premium cosmetics planned at all? If so, which store flow, and when? This needs explicit approval first.
