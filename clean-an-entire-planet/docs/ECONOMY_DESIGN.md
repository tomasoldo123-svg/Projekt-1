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
Focused player, 1,000,000-item EDEN, milestones included:
first upgrade < 3 min · 1k cleaned ~6 min · 10k ~0.4 h · 50k ~1.0 h · 100k ~1.5 h · 250k ~2.8 h · 500k ~4.5 h · 750k ~6.3 h · **1M ~14.4 h**.

**Read with care:** it ignores tutorial reading, getting lost, breaks and real walking paths. Expect real players at roughly 1.5–2× these times. Re-tune after the first playtest (QA-01) using analytics funnel times.

## Known balance issues to watch
- Tools 6–10 and the Quantum Compressor are now released. Even so, credits pile up after tool 10 (model: ~14.7M unspent at 1M). Robots, vehicles and tools 11–15 must become the late-game credit sinks (ECON-02).
- Late regions are big (Final zone 207k items). The last 25% is slow because rubbish gets sparse; robots/vehicles must carry it.
- Anti-inflation: no multiplier stacking, no rebirth in v1; payouts are linear in items collected, and items are finite per planet — the economy cannot inflate past the planet's total value.
