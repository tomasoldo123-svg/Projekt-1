# PROJECT_STATE — 2026-12-15 (session 1)

Honest status. "Verified" means a check actually ran; "written" means code exists but has not run in Roblox.

## Environment this session
| Tool | Available? | Notes |
|---|---|---|
| Roblox Studio | **No** | Owner's computer offline. No Studio change has been made. |
| Blender | **No** | No 3D models exist yet. |
| TINYVERSE files | **No** | Not reachable from the cloud workspace. Nothing was copied, changed or published. |
| Obsidian LihFolk Vault | **No** | Docs are written as Markdown here, ready to copy (see `OBSIDIAN_IMPORT.md`). |
| Claude Design | Yes | Canvas: https://claude.ai/artifact/EDWed1HX2c32m78R7jS44B (private to you). Source in `design/claude-design/`. |
| Luau / Lune / Rojo / luau-lsp | Yes (downloaded into session scratch) | Used for tests, type check and building a `.rbxl`. |
| Market research | Not done | No browsing done this session; see TASK RES-01. |

## Implemented and verified (outside Roblox)
- Deterministic rubbish field for EDEN: 120,148 items, 3,456 chunks, 8 regions, built in ~25 ms. Same on server and client.
- Compact save of collected items (bitset → base64, ~37 KB per planet per player).
- Server-side collection validation: distance, duplicates, already-collected, weight class vs tool, region lock, storage, token-bucket rate limit, malformed payloads.
- Storage, recycling, 15 tools + 5 storage tiers (5 + 4 released), sequential tier unlocks, restoration % and once-only stage rewards.
- 13 story missions (first 6 are the tutorial), chained rewards.
- Profile schema with defaults, migration, corruption tolerance, receipt idempotency ledger.
- Monetization config is cosmetic-only and inert (all product ids are 0 — test enforces it).
- `tests/run.luau`: **21/21 pass**. `luau-lsp analyze` (strict, Roblox defs): **0 errors**. `rojo build`: **succeeds**.
- Economy pacing model (`docs/SIMULATION_OUTPUT.txt`): first upgrade ~1 min, Handheld Vacuum ~4.5 min, Landing Zone 20% ~6 min, EDEN 10% ~45 min, 75% ~6 h (focused player, model only).

## Written but NOT yet run in Roblox (needs Studio playtest — TASK QA-01)
- PlayerDataService (session lock, autosave, retries, BindToClose), WorldService greybox, GameplayService wiring, MonetizationService (ProcessReceipt), AnalyticsService wrapper.
- Client: rubbish renderer with pooling + chunk streaming, collection feel (attraction tween, pitch-varied pop, "+N" burst), HUD, shop, waypoint guide, first-mission highlight, restoration lighting, grass/flower patches on cleaned chunks.

## Not started / blocked
- **Spherical gravity** (GRAV-01): blocked on TINYVERSE source. Until then "polar mode": EDEN's Landing Zone is on the north pole, so the first loop is playable with normal Roblox gravity.
- All 3D art, audio, animation, robots, vehicles, discoveries, achievements, leaderboards, completion cinematic, cosmetic avatar application, planet travel, more planets.
- Real Roblox products (need your approval), publishing (needs your approval).

## Decisions made (reversible)
- Planet progression is **personal**; players share a server and clean side by side; nobody can affect another player's planet. Co-op contribution rewards come later (MP-02).
- Recycling is automatic when you stand on a recycler pad (no remote to spoof; mobile-friendly).
- Rubbish is never replicated as server instances; each client draws only nearby chunks.
- Upgrades are buyable from the HUD anywhere (plus the physical Upgrade Station prompt).
- No paid prompts before mission M04 is complete.
