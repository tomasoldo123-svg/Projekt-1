# TEST RESULTS

## 2026-12-15 — cloud session (no Roblox Studio)
| Check | Tool | Result |
|---|---|---|
| Unit tests, pure logic (21 cases: hash, grid round-trip for all 3,456 chunks, field determinism/consistency, malformed ids, bitset + corrupt saves, migration, receipts, shop rules, stage rewards, validator exploits incl. distance/dup/heavy/locked/full/rate/oversize, missions, monetization safety, config integrity) | `lune run tests/run.luau` | **21 passed, 0 failed** |
| Strict type check of all server/client/shared code with Roblox API definitions | luau-lsp analyze | **0 errors** (after fixing 1 real bug: an ambiguous call in GravityAdapter that would have mis-parsed) |
| Syntax of every file | luau-compile | ok |
| Place builds | rojo build | ok |
| Economy pacing | tools/simulate_economy.luau | see SIMULATION_OUTPUT.txt (model, not playtest) |

## 2026-12-15 — million-objects update
| Check | Result |
|---|---|
| `lune run tests/run.luau` (23 cases; new: exact 1,000,000 allocation and ≤160 per chunk, dense id mapping and invalid ids incl. 1000000, bitset countRange + R1 compression round trip, legacy base64 load, save sizes, corrupt `R1:` strings, 12 milestones / once-only grants / owned-tool fallback / envLevel) | **23 passed, 0 failed**. Field build ~77 ms |
| Save sizes | fresh 11 B · finished 11 B · region by region (272k) 33,599 B · random half 166,675 B |
| luau-lsp analyze (strict) incl. new CinematicController, CommunityService | **0 errors** (fixed 6 strict-nil/type findings) |
| luau-compile all files / rojo build | ok / ok |

## Not tested yet (needs Studio) — every item in QA-01 and TASK_BOARD §48
New/returning onboarding, million counter + milestone banners + 1M cinematic on screen, LOD carpet look and frame time with 13,824 chunks, real collection feel, replication, DataStore save/load/lock, shutdown save, rejoin, multiplayer, mobile controls, UI scaling, ProcessReceipt, performance. **No claim is made that these work.**
