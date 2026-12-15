# VISUAL DESIGN BIBLE (v1, from the Claude Design canvas)

Canvas: https://claude.ai/artifact/EDWed1HX2c32m78R7jS44B · source `design/claude-design/`.

**Idea:** the world is muted, the rubbish and UI are bright. Restoration = saturation returning.

## Palette
UI: Ink `#0E2026`, Panel `#10262E` (line `#407878`), Text `#F0FAF5`, Muted `#A0BEB9`, Eco green `#2ECC71` (earn/restore), Sun `#FFCA28` (goals/missions), Sky `#4FC3F7` (storage), Alert `#FF7043` (the only warning colour).
World stages: polluted `#5E5240` → `#6F6A48` → `#5C7A45` → `#3C8A48` → `#237A5A` → restored `#1A6A8A` sky/water.
Rubbish keeps one hue per category across planets (Config/Rubbish `CategoryColors`).

## Type
Roblox: Builder Sans ExtraBold (numbers, titles), Builder Sans Medium (lines). Concept stand-ins: Baloo 2 / Nunito. Min 14 px on phone; 4.5:1 contrast.

## HUD layout (landscape)
Credits pill top-left · restoration card top-centre (region, stage, %, planet %) · mission card left · storage bar bottom-centre with "+N" burst above · Upgrades + Auto buttons right · COLLECT hold button bottom-right (touch only) · one world waypoint (RECYCLE / UPGRADE) at a time. The planet stays the focus: no permanent shop ads.

## Avoid
Neon everywhere (only recycler signs), gradient washes, dark gameplay, emoji in final UI (toasts use a few in greybox — replace with icons in UI-01), random blocks, recoloured duplicate planets.
