# MASTER GAME DESIGN — Clean an Entire Planet!

## Pitch
A whole planet is buried in rubbish. Grab it, recycle it, upgrade your gear, and watch grey wasteland turn into green hills, clear lakes and wildlife — on a planet you can walk all the way around.
**USP:** the restoration is *visible and spherical*: every patch you clean sprouts grass immediately; every region's sky and colour shift through 6 stages; the planet seen from orbit changes colour.

Loop: **Collect → Recycle → Earn → Upgrade → Clean faster → Restore → Unlock new planets.**

## Five-second read
Spawn on the north pole of EDEN, rubbish glowing within arm's reach, a yellow "MISSION: First Cleanup — grab it" card, a big COLLECT button on mobile. No text walls.

## First session (targets → model result, see ECONOMY_DESIGN)
| Target | Design | Model |
|---|---|---|
| First collect < 10 s | Spawn inside Landing Zone, nearest item highlighted (M01) | instant |
| First recycle 60–90 s | 25-slot bag, recycler 50 studs from spawn, waypoint when full | ~15–60 s (model ignores tutorial reading) |
| First upgrade 2–3 min | Improved Picker 160 | ~1 min model; real players ~2 min |
| First visible restoration < 5 min | Cleaned chunk = grass + flowers instantly; Landing 20% stage | 6 min |
| Major tool < 15 min | Backpack Vacuum 1,600 | ~11 min |

## EDEN regions (Config/Planets.luau)
| Region | Opens at planet % | Rubbish | Items |
|---|---|---|---|
| Landing Zone (north pole) | 0 | bottles, cans, paper | 4,926 |
| Polluted Meadows | 0 | + cardboard, glass, scrap | 11,149 |
| Abandoned Forest | 3 | + electronics | 9,830 |
| Plastic Beach | 6 | bottle-heavy, tires | 20,451 |
| Forgotten Lake | 10 | tires, barrels | 13,654 |
| Industrial Valley | 18 | scrap, machinery | 18,944 |
| Mountain Waste Facility | 30 | heavy | 16,673 |
| Final Restoration Zone (south pole) | 50 | heavy, machinery | 24,521 |

Each region has its own % and stage. Stage thresholds: 0 Heavily Polluted, 20 Early Recovery, 40 Ecosystem Recovery, 60 Thriving, 80 Final Restoration, 100 Fully Restored. Stage-ups pay a bonus once.

## Restoration (signature feature)
- **Local, instant:** a chunk (~33×33 studs) with no rubbish left gets a grass disc and flowers (client, RubbishRenderer).
- **Regional:** atmosphere density/haze/colour and colour-grade saturation follow the stage of the region you stand in (RestorationController).
- **Art hooks:** any object under `Planet_EDEN/Restoration` with attributes `Region`, `MinStage`, `MaxStage` appears/disappears by stage (trees, clear water, wildlife, waterfalls) — Astra builds these.
- **Planet complete:** server fires `PlanetComplete`; cinematic + stats + reward is task PRES-04.

## Multiplayer
Personal planets in a shared server. Players see each other, compare gear and cosmetics, and clean side by side; their rubbish fields are independent so nobody can steal, grief or undo progress. Later: party mode where a friend's collections also count for the host (fair split), weekly community restoration goal (global counter via MemoryStore/OrderedDataStore).

## Progression beyond the slice
Tools 6–15, vehicles (Cart → Planetary Cleaner), robots (WheelBot → EnviroBot), discoveries book, achievements, leaderboards (recycled, planets restored, regions, discoveries — never spend), planets ARIDIA, NIVALIS, OCEANIS, PYRA, VERDANTIS, LUNARIS, MECHANICA (registry only now; one excellent planet first).

## Story
You're a new Restorer with the Interplanetary Restoration Corps. Coordinator Pip (friendly drone NPC) gives one-line, skippable missions. 13 story missions exist (Config/Missions.luau). The tutorial is M01–M06 and can be skipped.

## Retention (fair)
Long equipment ladder, visible planet %, discoveries, achievements, optional dailies that never punish missed days, weekly community goals, new planets. No streak loss, no energy timers, no FOMO pricing.

## Monetization (summary — MONETIZATION_PLAN.md)
Cosmetic only. No gameplay power, no loot boxes, no paid randomness, no fake scarcity, no prompts during onboarding.
