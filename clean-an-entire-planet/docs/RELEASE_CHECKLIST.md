# RELEASE CHECKLIST (+ analytics and marketing plan)

## Before any public release — all need owner approval
- [ ] QA-01 full loop passes, incl. leave/rejoin and server shutdown save
- [ ] 2+ player test, phone test (real device), MicroProfiler numbers recorded
- [ ] Re-read current Roblox docs: ProcessReceipt, DataStore limits, AnalyticsService, policy/monetization guidelines, age/experience questionnaire
- [ ] Real product ids created **with owner approval**, entered in Config/Monetization, test updated deliberately
- [ ] Previews exist for every paid cosmetic; prices shown match Roblox product pages
- [ ] Name "Clean an Entire Planet!" availability/branding checked
- [ ] Thumbnails/trailer show only implemented features
- [ ] Private playtest + funnel review
- [ ] Owner approves publish

## Analytics (implemented events: AnalyticsService.luau)
Onboarding funnel: Joined → FirstCollect → FirstRecycle → FirstUpgrade → BiggerBag → RegionStage1 → TutorialDone.
Custom: MissionComplete_<id>, TutorialSkipped, ReturningSession, PlanetComplete_<id>, CosmeticPrompted, PurchaseCompleted, PurchaseCancelled.
Economy: every source/sink with balance.
Still to add: shop opened, cosmetic previewed, session length buckets.
Review after launch (Creator Dashboard): tutorial completion, D1/D7/D30, session length, funnel drop step, upgrade timing vs model, conversion, ARPDAU, crash/perf exits. Aggregates only; no personal data; no targeting of individuals.

## Marketing concepts (make from real gameplay — REL-01)
1. Polluted vs restored planet split. 2. Tiny vacuum, huge rubbish field. 3. Rover cleaning a region (after VEH-01). 4. Friends cleaning a sphere. 5. 0% → 100% progress strip.
Draft description: "A whole planet needs your help! Collect rubbish, recycle materials, upgrade your cleaning equipment and watch entire worlds turn green again. Clean with friends and restore the galaxy one planet at a time." (Mention vehicles/discoveries only once they exist.)
