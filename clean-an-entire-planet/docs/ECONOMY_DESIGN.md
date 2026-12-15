# ECONOMY DESIGN

Currency: **Eco Credits**. All numbers: `Config/Economy.luau`, `Config/Equipment.luau`, `Config/Rubbish.luau`, `Config/Missions.luau`.

## Sources
Recycling (sum of item values), region stage-ups (`regionItems × 0.05/0.08/0.12/0.2/0.4`, once each), mission rewards. Later: discoveries, achievements, co-op bonus.
## Sinks
Tools, storage. Later: vehicles, robots, planet travel unlocks, earnable cosmetics.

## Item values
Bottle 1, Paper 1, Can 2, Cardboard 3, Glass Jar 3, Scrap 5, Tire 8, Electronics 12, Barrel 25, Machinery 60.

## Released ladder
| Tool | Cost | Reach | Rate/s | Lifts |
|---|---|---|---|---|
| Basic Litter Picker | 0 | 7 | 2.5 | light |
| Improved Litter Picker | 160 | 9 | 4 | light |
| Handheld Vacuum | 650 | 11 | 6 | medium |
| Backpack Vacuum | 1,600 | 14 | 9 | medium |
| Industrial Vacuum | 5,500 | 17 | 13 | heavy |

| Storage | Cost | Capacity |
|---|---|---|
| Small Bag | 0 | 25 |
| Reinforced Backpack | 260 | 70 |
| Industrial Container | 1,100 | 200 |
| Compression Backpack | 6,000 | 600 |

Tools 6–15 (to 22M), vehicles, robots are priced but unreleased.

## Pacing model (`lune run tools/simulate_economy.luau`, output in SIMULATION_OUTPUT.txt)
Focused player, walk 16 studs/s, half sweep efficiency:
0.9 min Improved Picker · 2.0 Reinforced Backpack · 4.4 Handheld Vacuum · 6.1 Landing 20% · 11.4 Backpack Vacuum · 21.7 Industrial Vacuum · 44 min EDEN 10% · 90 min 25% · 3.1 h 50% · 5.7 h 75%.

**Read with care:** it ignores tutorial reading, getting lost, breaks and real walking paths. Expect real players at roughly 1.5–2× these times. Re-tune after the first playtest (QA-01) using analytics funnel times.

## Known balance issues to watch
- With tools 6+ unreleased, credits pile up after ~30 min (model: ~1.2M unspent at 6 h). Release tools 6–8 + robots + vehicles before launch, or the mid-game has nothing to buy (ECON-02).
- Late regions are big (Final zone 24.5k items); robots/vehicles must carry the late game.
- Anti-inflation: no multiplier stacking, no rebirth in v1; payouts are linear in items collected, and items are finite per planet — the economy cannot inflate past the planet's total value.
