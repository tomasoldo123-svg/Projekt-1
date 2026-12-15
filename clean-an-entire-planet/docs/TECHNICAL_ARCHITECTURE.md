# TECHNICAL ARCHITECTURE

## Principles
- **Config-driven:** every price, stat, region and mission is data in `src/shared/Config`. New content = new rows.
- **Pure core:** rules live in `src/shared/Logic` with zero Roblox APIs, so they are unit-tested with Lune (`tests/run.luau`) exactly as shipped (the test loader emulates `script.Parent`).
- **Server-authoritative:** the client predicts for feel; the server decides every reward. No client-sent amounts exist in any remote.

## The million-items problem (details: MILLION_OBJECTS.md)
- A planet is a cube-sphere grid (6 faces × G² chunks, tangent-warped for near-equal areas). EDEN: G=48 → 13,824 chunks of ~17×17 studs.
- Exactly `totalItems` (1,000,000) are allocated across chunks (largest remainder); item ids are dense 0..999,999 with `chunkStart` prefix sums.
- Each item's type/position/yaw comes from a hash of `(planet seed, chunk, slot, layoutVersion)`. Nothing is stored or replicated per item. Server validates an id by regenerating only that chunk (LRU-cached, 260 chunks).
- **Saved state** = 1 bit per id, run-length compressed (`R1:`): 11 B to ~167 KB worst case. Region counters and `cleaned` are rebuilt from the bits on load.
- **Planet bits to client** in parts of ≤60,000 chars (`PlanetBits(planetId, part, partCount, data)`).
- **Client LOD:** near chunks (28–55 studs by graphics setting, at least tool radius + 12) draw pooled pieces; far chunks (110–220) draw one litter-carpet tile whose look tracks how much is left; cleaned chunks get grass + flowers.
- **Never** change seed/gridSize/totalItems/anchors/densities/Rubbish.Types order of a released planet — it re-rolls all ids. Bump `layoutVersion` if unavoidable (saves for that planet reset by design).

## Collection flow
1. Client tick (every `perTick/rate` s while holding or auto): nearest liftable items in reach → part tweens into the nozzle, pitch-varied pop, id queued.
2. Every 0.12 s: `Collect(planetId, ids≤40)`.
3. Server: request-rate guard (12/s) → `CollectValidator.validate` (exists, not collected, no dup, region open, weight ≤ tool, distance ≤ radius+6, storage, token bucket at 1.5× tool rate) → set bits, add to inventory, region counters, stage rewards, missions → `CollectResult(accepted, rejected)`.
4. Client confirms accepted; rejected (or no reply in 3 s) pop back.

## Recycling
Server loop every 0.4 s: a player with items within 22 studs of a station pad recycles automatically. No remote → nothing to spoof.

## Persistence (PlayerDataService)
DataStore `CAEP_Players_v1`, key `u_<UserId>`, value `{data, lock={job,t}}`.
- Load: `UpdateAsync` takes the lock unless another live server holds it (<600 s old); 5 tries with backoff; then kick politely ("still saving elsewhere"). Studio without API access → ephemeral session with an on-screen warning.
- Save: `UpdateAsync` refuses to write if another server owns the lock. Autosave every 90 s, on leave (releases lock), on BindToClose (parallel, 25 s budget), and immediately after a purchase.
- Schema: `ProfileSchema.migrate` fills defaults, sanitises credits, keeps newer-version data. Receipts ledger (last 200 PurchaseIds) makes ProcessReceipt idempotent.

## Purchases
`ProcessReceipt`: player+session must exist → already in ledger? Granted → unknown product id? NotProcessedYet (never grant) → grant cosmetics, record receipt, `saveNow` → only then PurchaseGranted. All product ids are 0 until approved, so prompts are refused today.

## Folder map (Rojo `default.project.json`)
| Path | Roblox location |
|---|---|
| `src/shared` | ReplicatedStorage.Shared |
| `src/server` | ServerScriptService.Server |
| `src/client` | StarterPlayer.StarterPlayerScripts.Client |

## Gravity
`client/Controllers/GravityAdapter.luau` loads `ReplicatedStorage.Shared.Vendor.GravityController` if present (TINYVERSE port, GRAV-01); otherwise default gravity ("polar mode"). Server distance checks use straight-line distance so they work with either.

## Performance budget (targets, unmeasured)
≤2k rubbish parts drawn, ≤60 KB/s per player network, server Collect handler < 0.3 ms per call, mobile 30+ FPS on a mid phone. Measure in QA-03 with MicroProfiler — no claims until measured.
