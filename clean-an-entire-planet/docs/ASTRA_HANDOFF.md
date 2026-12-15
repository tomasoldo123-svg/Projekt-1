# ASTRA HANDOFF — read this first

Hi Astra. Claude built the gameplay systems in code; you own how the game looks and sounds. Nothing has run in Roblox Studio yet (no PC access this session) — see PROJECT_STATE.md.

## 10-minute orientation
1. `README.md` → run with `rojo serve`, Play. Everything you see is greybox (`Placeholder = true`).
2. Claude Design canvas (art direction, HUD layout, tool silhouettes): https://claude.ai/artifact/EDWed1HX2c32m78R7jS44B — source in `design/claude-design/`. These are **concepts**, not game models.
3. Contracts you build against: `ASSET_CONTRACTS.md` (names, sizes, budgets, attribute tags) and `API_CONTRACTS.md` (HUD element names, world anchors).

## Your first tasks (TASK_BOARD.md has acceptance criteria)
1. **ART-00** TINYVERSE asset audit — copies only, never edit/publish TINYVERSE.
2. **ART-02** 10 rubbish meshes → `ReplicatedStorage.Assets.Rubbish.<TypeId>` (they replace placeholders automatically).
3. **ART-01** `Workspace.Planet_EDEN` with `Gameplay/` stations and `Restoration/` stage-tagged art. Landing Zone is the **north pole** (spawn direction 0,1,0); planet radius 520, centre (0,-520,0). Region anchor directions are in `src/shared/Config/Planets.luau`.
4. **EQ-01** tools 1–5 with a `Nozzle` attachment. **UI-01** polished HUD with the same element names.
5. **AUD-01..08** audio (original or licensed only).
6. **Million objects** (`MILLION_OBJECTS.md`): `Assets.LitterCarpet`, milestone art sets tagged `Milestone = <count>` (MIL-03), restyle `TrashCounter` / `CounterChips` keeping names. Design boards "HUD v2" and "1,000,000" on the canvas.

## File ownership (avoid overwriting each other)
| Area | Owner | Other agent may… |
|---|---|---|
| `src/**` (all Luau) | Claude | Astra: propose changes via INTEGRATION_QUEUE below; small UI-only edits to `HUDController.luau` allowed if logged |
| `src/shared/Config/Rubbish.luau` `size`/`color` | shared | Astra may tune visuals; ids/values/order are Claude's |
| Studio: `Workspace.Planet_*`, `ReplicatedStorage.Assets`, `StarterGui.HUD`, `ServerStorage.Tools`, Lighting | Astra | Claude reads only |
| `docs/**` | both | append, don't rewrite the other's sections |
| `design/**` | Astra (Claude seeded it) | |

Rojo syncs `src/` only, so Studio-side art and Rojo code don't collide. Save the place file before each `rojo serve` session.

## ACTIVE_LOCKS
| File/object | Locked by | Since | Why |
|---|---|---|---|
| — | — | — | none |

## INTEGRATION_QUEUE
| # | From | Request | Status |
|---|---|---|---|
| 1 | Claude | When `StarterGui.HUD` exists, tell Claude → UI-02 rebinds HUDController to it | open |
| 2 | Claude | Tell Claude the final rubbish sizes if they differ > 20% from the table | open |

## Don'ts
No copied assets/branding/audio from other games. No paid-only gameplay power. Don't mark anything done without testing it in Studio.
