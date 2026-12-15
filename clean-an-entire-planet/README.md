# CLEAN AN ENTIRE PLANET!

Roblox incremental cleaning simulator: collect rubbish → recycle → earn Eco Credits → upgrade → restore spherical planets.
This is a **separate project** from TINYVERSE: own code, own DataStore (`CAEP_Players_v1`), nothing here touches TINYVERSE.

**Start here:** [`docs/PROJECT_STATE.md`](docs/PROJECT_STATE.md) (what is real, what is not) → [`docs/ASTRA_HANDOFF.md`](docs/ASTRA_HANDOFF.md) → [`docs/TASK_BOARD.md`](docs/TASK_BOARD.md).

## Run it in Roblox Studio (needs the owner's computer)

1. Install [Rojo](https://rojo.space) 7.x and the Rojo Studio plugin.
2. In this folder: `rojo serve` → in Studio: Rojo plugin → Connect. (Or `rojo build -o CleanAnEntirePlanet.rbxl` and open the file.)
3. Press Play. With no art imported you get a clearly-placeholder greybox: a 1040-stud sphere, recyclers, upgrade kiosk, exactly 1,000,000 rubbish items generated deterministically (only nearby ones are drawn).
4. To test saving in Studio: Game Settings → Security → Enable Studio Access to API Services. Without it the game runs and shows "progress is not saved".

## Test without Roblox

```
lune run tests/run.luau               # 21 unit tests for the pure gameplay logic
lune run tools/simulate_economy.luau  # pacing model for EDEN
```

Tools used to verify this build: Lune 0.10.4, Rojo 7.6.1, luau-lsp (strict type check with Roblox definitions).

## Layout

```
src/shared/Config   all tunable data: rubbish, equipment, planets/regions, economy, missions, monetization
src/shared/Logic    pure rules (no Roblox APIs, unit-tested): field generation, bitset saves, validation, progression, missions
src/shared/Net      remote names
src/server          data (session-locked DataStore), world, gameplay, monetization, analytics
src/client          rubbish renderer, collector feel, HUD, waypoint guide, restoration visuals, gravity adapter
design/claude-design  source of the Claude Design canvas (art direction, HUD, equipment)
docs/               design, architecture, contracts, tasks, handoff, test results
```
