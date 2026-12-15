# MILLION OBJECTS CLEANING SYSTEM

EDEN holds **exactly 1,000,000** individually collectable pieces of rubbish. Cleaning all of them is the game's goal.
The counter on screen is always the server's validated count: one bit per piece, set only after
`CollectValidator` accepted it.

## Where the million comes from
- `Config/Planets.luau` EDEN: `totalItems = 1000000`, `gridSize = 48` (13,824 chunks of ~17×17 studs), `maxPerChunk = 160`, `layoutVersion = 2`.
- `Logic/RubbishField.new` gives every chunk a weight (region density × hash jitter) and hands out **exactly** `totalItems`
  with the largest-remainder method. A test checks the sum is 1,000,000 and no chunk goes over 160.
- Item ids are **dense**: 0..999,999. `chunkStart[c]` is the first id of chunk `c`; `chunkOf(id)` is a binary search.
  Each item's type, position and yaw are derived from a hash of (seed, chunk, slot, layoutVersion). Nothing is
  replicated per item.
- Per region: Landing 41,405 · Meadows 92,527 · Forest 79,983 · Beach 170,756 · Lake 112,338 · Industrial 156,898 ·
  Mountain 138,798 · Final 207,295.

## Persistence
- 1 bit per piece = 125,000 bytes raw. Saved as `R1:` + base64 of a run-length stream (zero runs, full runs, literals).
- Measured: fresh 11 B, finished planet 11 B, cleaned region by region (272k) 33.6 KB, random half 167 KB (worst case,
  under the 4 MB DataStore limit). Legacy plain base64 saves still load.
- `save.cleaned` and region counters are **rebuilt from the bits** on every load (bits are the truth).

## Counter and stats (Sync view fields)
`cleaned, total, remaining, planetPct, rate (validated pieces/s, 5 s window), bestRate, lifetime, together (this
server, this session), community (all players, global DataStore `CAEP_Community_v1`, flushed every 60 s with
IncrementAsync), milestoneLast, milestoneNext, envLevel, completed`.

HUD (`HUDController`): `TrashCounter` card at the top: "TRASH CLEANED", odometer `n / 1,000,000` (tweened, with a pulse),
progress bar, planet %, and a line with remaining, speed, best and next milestone. `CounterChips`: Lifetime /
This server / All players.

## Milestones (`Config/Milestones.luau`, granted by `Logic/MilestoneLogic.claim`, once per planet)
| Cleaned | Credits | Reward | Planet change |
|---|---|---|---|
| 100 | 60 | Title Rookie | |
| 500 | 150 | Reinforced Backpack | |
| 1,000 | 400 | Leaf Trail | Butterflies |
| 5,000 | 1,500 | Handheld Vacuum | |
| 10,000 | 4,000 | Industrial Container | Water starts to clear |
| 25,000 | 9,000 | Meadow colour | Birds return |
| 50,000 | 20,000 | Industrial Vacuum | |
| 100,000 | 50,000 | Title Planet Cleaner | Forests regrow |
| 250,000 | 120,000 | Quantum Compressor + Rainbow Trail | Clear skies |
| 500,000 | 300,000 | Title Half-Planet Hero | Wildlife |
| 750,000 | 600,000 | Aurora Helmet | Aurora |
| 1,000,000 | 1,500,000 | EDEN Ranger Suit + Galactic Guardian | Fully restored → cinematic, next planet unlocked |

If an equipment reward is already owned, the player gets half its shop price in credits instead.
All rewards are earned. None can be bought.

## Visible cleaning
- Far away, each chunk is a "litter carpet" tile. Its colour and opacity follow how much of that chunk is left, so the
  planet visibly changes from orbit-height views. Near chunks show the individual pooled pieces. A fully cleaned chunk
  becomes grass with flowers.
- Planet-wide `envLevel` (0–8) raises the lighting/atmosphere look everywhere and turns on ambient life particles;
  art tagged `Milestone = <count>` under `Planet_<ID>/Restoration` appears at that count (ASSET_CONTRACTS).

## 1,000,000
Server `GameplayService.completePlanet`: marks complete, unlocks the next planet in `Planets.Order` (ARIDIA, not released
yet → "arriving in a future update"), saves at once, sends `Notify("PlanetComplete")`.
Client `CinematicController`: HUD hidden, letterbox bars, the camera lifts into orbit, then "BEFORE" (grey and hazy)
and "AFTER" (colour floods back while orbiting), then a stats card with continue. It can be skipped (button / Space /
gamepad B), it shows only the card with reduced motion, and `CinematicController.replay()` replays it.

## Pacing (model, `tools/simulate_economy.luau`)
100k at ~1.5 h, 250k ~2.8 h, 500k ~4.5 h, 750k ~6.3 h, **1M ~14.4 h** for a focused player; real players are probably
1.5–2× slower. The last 25% is slow because rubbish gets sparse. Robots and vehicles (planned) are meant to carry it.
