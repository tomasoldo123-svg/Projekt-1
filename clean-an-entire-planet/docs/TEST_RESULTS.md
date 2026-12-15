# TEST RESULTS

## 2026-12-15 — cloud session (no Roblox Studio)
| Check | Tool | Result |
|---|---|---|
| Unit tests, pure logic (21 cases: hash, grid round-trip for all 3,456 chunks, field determinism/consistency, malformed ids, bitset + corrupt saves, migration, receipts, shop rules, stage rewards, validator exploits incl. distance/dup/heavy/locked/full/rate/oversize, missions, monetization safety, config integrity) | `lune run tests/run.luau` | **21 passed, 0 failed** |
| Strict type check of all server/client/shared code with Roblox API definitions | luau-lsp analyze | **0 errors** (after fixing 1 real bug: an ambiguous call in GravityAdapter that would have mis-parsed) |
| Syntax of every file | luau-compile | ok |
| Place builds | rojo build | ok |
| Economy pacing | tools/simulate_economy.luau | see SIMULATION_OUTPUT.txt (model, not playtest) |

## Not tested yet (needs Studio) — every item in QA-01 and TASK_BOARD §48
New/returning onboarding, real collection feel, replication, DataStore save/load/lock, shutdown save, rejoin, multiplayer, mobile controls, UI scaling, ProcessReceipt, performance. **No claim is made that these work.**
