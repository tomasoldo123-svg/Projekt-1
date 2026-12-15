# TASK BOARD

Status: `DONE-V` done and verified · `WRITTEN` code exists, not run in Roblox · `TODO` · `BLOCKED`.
Agents: **C** = Claude (gameplay engineer) · **A** = Astra/Codex (creative director, technical art) · **O** = Owner (approvals, Studio access).

## Done this session
| ID | Task | Agent | Status | Evidence |
|---|---|---|---|---|
| CORE-01 | Deterministic rubbish field, sphere grid, ids | C | DONE-V | tests/run.luau |
| CORE-02 | Bitset save + base64 | C | DONE-V | tests |
| CORE-03 | Collection validator (anti-exploit) | C | DONE-V | tests |
| CORE-04 | Storage, recycle, shop, restoration %, stage rewards | C | DONE-V | tests |
| CORE-05 | Missions M01–M13 logic | C | DONE-V | tests |
| CORE-06 | Profile schema/migration/receipt ledger | C | DONE-V | tests |
| CORE-07 | Server services (data, world, gameplay, monetization, analytics) | C | WRITTEN | type check 0 errors, rojo build ok |
| CORE-08 | Client (renderer, collector, HUD, shop, guide, restoration) | C | WRITTEN | type check 0 errors |
| DES-01 | Claude Design canvas: art direction, HUD, equipment 1–5 | C | DONE-V | canvas link in PROJECT_STATE |

## Next — in priority order
### QA-01 · First Studio playtest of the vertical slice — P0 · C+O
- Deps: owner's PC with Studio + Rojo. Files: none (bugs fixed where found).
- Acceptance: Join → collect → recycle → buy Improved Picker → buy Reinforced Backpack → Landing Zone reaches 20% → leave → rejoin with the same credits, tools, and cleaned chunks still clean.
- Testing: Studio with API access on; 2-player local server; phone emulator. Record results in TEST_RESULTS.md with screenshots.
- Known limitations: placeholder art; polar mode gravity.

### GRAV-01 · Port TINYVERSE radial gravity — P0 · C (A assists camera)
- Deps: TINYVERSE source on owner's PC. Files: `src/shared/Vendor/GravityController.luau` (new, a copy), GravityAdapter.
- Acceptance: walk/run/jump around the whole planet; camera stays upright to the surface; respawn on the pole; 2 players see each other correctly; mobile thumbstick works; no fall-through at 60 FPS or 20 FPS.
- If unstable after 1 day: keep polar mode for launch (Landing, Meadows, Forest, Beach, Lake are within ~60° of the pole) and redesign regions to fit.

### ART-00 · TINYVERSE asset audit (copies only) — P0 · A
- Acceptance: ASSET_CONTRACTS checklist filled per asset; copies stored in a new place; TINYVERSE untouched.

### ART-01 · EDEN planet art (polluted base + Restoration tagged art) — P0 · A
- Deps: ART-00. Files: Studio `Workspace.Planet_EDEN` (A owns). Acceptance: 8 readable regions, landmarks per region, stage-tagged vegetation/water for Landing + Meadows minimum, ≤ 150k tris visible from spawn.

### ART-02 · Rubbish meshes (10 types) — P0 · A
- Files: `ReplicatedStorage.Assets.Rubbish`. Acceptance: matches table in ASSET_CONTRACTS; readable at 30 studs on a phone.

### EQ-01 · Tool models tiers 1–5 + Nozzle attachment — P1 · A
### EQ-02 · Equip tool models on character, vacuum animation, suction particles — P1 · C (code) + A (anim/VFX)
- Acceptance: equipped tool visible on character; nozzle VFX while collecting; swapping tool in shop updates it.

### UI-01 · Polished HUD from the Claude Design board — P1 · A
### UI-02 · HUDController binds to a Studio-built `StarterGui.HUD` by element names — P1 · C
### UI-03 · Shop: 3D ViewportFrame previews + stat compare — P1 · C+A
### AUD-01..06 · Audio set — P1 · A
### PRES-04 · Region 100% and planet-complete cinematics (skippable, replayable) — P2 · C+A
### ROBOT-01 · WheelBot companion (earned, collects at 1.5/s, uses same validator path) — P2 · C (A model)
### VEH-01 · Cleaning Rover from TINYVERSE rover (after GRAV-01) — P2 · C+A
### DISC-01 · Rare discoveries + collection book — P2 · C
### ACH-01 · Achievements + leaderboards (recycled, regions, planets, discoveries) — P2 · C
### ECON-02 · Release tools 6–8 and re-tune from QA data — P2 · C
### MON-01 · Cosmetic application to avatar (suits, helmets, tool skins, trails) — P2 · A (C wires entitlements)
### MON-02 · Create real products — P3 · **O approval required**
### MP-02 · Party co-op contribution rewards; weekly community goal — P3 · C
### QA-03 · MicroProfiler + phone performance pass — P1 before launch · C
### RES-01 · Market research of top cleaning/incremental sims (principles only, no copying) — P2 · C (needs web)
### REL-01 · Thumbnails, icon, trailer from real gameplay — P3 · A
### REL-02 · Publish — P3 · **O approval required**

### MIL-01 · Studio check of the million system — P0 · C+O
Counter matches validated pickups (collect 50, rejoin, still 50); milestone 100 and 500 banners show once each; far carpet visibly lightens while a chunk is cleaned; 30+ FPS on a mid phone with Low graphics.
### MIL-02 · Debug-only "set cleaned" command (Studio only, gated) to test 250k/750k/1M visuals and the cinematic without 14 h of play — P0 · C
### MIL-03 · Milestone art: Butterflies, ClearingWater, Birds, Forests, ClearSkies, Wildlife, Aurora, Restored sets tagged `Milestone` — P1 · A
### MIL-04 · Cinematic polish: real camera path over landmarks, music AUD-08, before/after split — P2 · A+C
### MIL-05 · Late-game speed (robots/vehicles) so 750k→1M is not a grind — P1 · C

## 7-day plan (adjusted to reality)
| Day | Goal | Tasks |
|---|---|---|
| 1 (today, cloud) | Systems + design + docs | CORE-01..08, DES-01 ✅ |
| 2 (owner's PC) | Slice runs in Studio; TINYVERSE audit | QA-01, ART-00, GRAV-01 start |
| 3 | Gravity decision; EDEN greybox → art | GRAV-01, ART-01, ART-02 |
| 4 | Tools 1–5 models, equip + VFX, one robot | EQ-01, EQ-02, ROBOT-01 |
| 5 | HUD/shop polish, audio, onboarding pass | UI-01..03, AUD |
| 6 | Multiplayer + mobile + perf, monetization review | QA-03, MON-01 |
| 7 | Bugs, private playtest, thumbnails | REL-01, playtest report |
Scope cut order if late: vehicles → discoveries → achievements → robot. Never cut: collection feel, restoration visuals, saving.
