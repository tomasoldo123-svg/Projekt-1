# CHANGELOG

## 2026-12-15 — session 1 (Claude, cloud, no Studio)
- New independent project `clean-an-entire-planet/` (Rojo). TINYVERSE untouched.
- Shared config: rubbish (10 types), tools (15, 5 released), storage (5, 4 released), vehicles/robots (planned), EDEN (8 regions) + 3 future planet stubs, economy, 13 missions, cosmetic catalogue (ids 0).
- Pure logic + 21 unit tests; economy pacing simulator.
- Server: session-locked DataStore, greybox world, gameplay loop, cosmetic purchases, analytics.
- Client: chunked rubbish renderer, collection feel, HUD + shop, waypoint guide, restoration visuals, gravity adapter (polar fallback).
- Early prices tuned after simulation (Improved Picker 90→160, Handheld Vacuum 400→650, Reinforced Backpack 150→260).
- Claude Design canvas: art direction, HUD, equipment tiers 1–5.
- Docs: state, design, architecture, contracts, economy, monetization, tasks, handoff, tests, release.

## 2026-12-15 — million objects cleaning system (Claude, cloud, no Studio)
- EDEN now has exactly 1,000,000 pieces (G=48, 13,824 chunks, dense ids, layoutVersion 2 — old v1 saves reset for EDEN by design).
- Bitset: per-range popcount and run-length `R1:` save encoding; ProfileSchema v2 (`cleaned`, `milestones`, `completedAt`, `bestRate`, `playSeconds`, `unlockedPlanets`).
- 12 milestones (100 → 1,000,000) with credits, equipment, cosmetics and planet-wide environment changes; earned cosmetics now unlock at milestones.
- Tools 6–10 and Quantum Compressor released.
- Server: validated counter, 5 s speed, best speed, CommunityService (server + global counters), completePlanet → next planet unlocked; PlanetBits sent in parts.
- Client: TRASH CLEANED counter card + chips, milestone celebration, LOD litter carpet, envLevel ambient life + `Milestone` art attribute, 1M restoration cinematic (skippable, replayable).
- Claude Design: new boards "HUD v2 — million counter" and "1,000,000 — restoration cinematic".
- Docs: MILLION_OBJECTS.md (new), architecture, contracts, economy, assets, tests, tasks, handoff updated.
