# MONETIZATION PLAN

Goal: things players *want to show off*, never power. Config: `src/shared/Config/Monetization.luau`. Code: `src/server/Services/MonetizationService.luau`.

## Rules (enforced in code/tests where possible)
- Cosmetic only — test fails if a paid item id matches any tool or storage id.
- No loot boxes, paid randomness, fake discounts, false scarcity, countdown pressure, spend leaderboards.
- No prompt before mission M04 (`HideDuringOnboarding`); never prompt on join.
- Founder collection is **not** time-limited; if that ever changes, say so accurately in the store.
- Every paid cosmetic gets an accurate 3D preview (ViewportFrame) before purchase (UI-03).
- Real product ids stay **0** until you approve creating them; test fails if a non-zero id is committed.

## Collections and test prices (hypotheses)
| Item | Robux |
|---|---|
| Spark Collection Effect (Neon Technology) | 49 |
| Industrial Colour Set | 79 |
| Golden Restorer Helmet | 99 |
| Neon Vacuum Skin | 149 |
| Arctic Robot Skin | 149 |
| Arctic Expedition Suit | 199 |
| Galactic Explorer Suit | 199 |
| Industrial Rover Skin | 249 |
| Golden Restorer Collection (bundle) | 399 |
| Arctic Expedition Collection (bundle) | 599 |
| Founder Suit | 799 |
| Supporter Collection (bundle) | 999 |

Earnable cosmetics (free): Leaf Trail (M05), Rookie title, Meadow Colour Set (M07), EDEN Ranger Suit (complete EDEN). Planned: one earnable item per region at 100%.

## Architecture
Developer products for one-time cosmetic unlocks (bundles grant several). `ProcessReceipt` is idempotent via the PurchaseId ledger and only returns PurchaseGranted after the profile save succeeds. Ownership is persistent in the profile; "restore purchases" is automatic because ownership lives in the save. Game passes are not used in v1 (simpler; avoids cross-store ownership checks). Before launch: re-read Roblox's current ProcessReceipt and policy docs (RELEASE_CHECKLIST).

## Measured later (ANALYTICS)
Cosmetic shop opens, previews, prompts, completes, cancels → conversion and revenue per active player, aggregated only. No targeting of individual or "high-spending" players.
