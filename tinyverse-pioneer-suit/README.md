# TINYVERSE — Pioneer Explorer Suit (Tier 1) kit

A standalone build of the first Explorer Suit for TINYVERSE: procedural Blender source, exported
meshes and PBR textures, five R15 animations, and the Roblox (Luau) systems that dress the player,
save their look and run the customization bay.

The kit was built **outside** the TINYVERSE place file. The game repository, Roblox Studio and the
LihFolk Vault were not reachable from the build environment. Nothing here has been imported into
Studio yet: see [Status](#status).

![Hero](renders/01_hero_three_quarter.png)

## What is in the box

| Path | What |
| --- | --- |
| `blender/` | Python sources (Blender 5.1 `bpy`): `textures.py` (procedural PBR), `geo.py` (mesh toolkit), `suit.py` (every suit piece), `build.py` (export), `rig.py` (R15 joints), `anims.py` (animations), `render.py` (look-dev renders) |
| `assets/meshes/` | One FBX + GLB per item (9 items, 93 meshes, 54,614 triangles in total) |
| `assets/textures/` | 1024² tileable PBR sets (Color / Normal (OpenGL) / Roughness / Metalness): Fabric, Panel matte/satin/gloss, Accent, Titanium, Aluminum, Composite, Rubber. RGBA decals: three emblems, Pioneer markings |
| `assets/manifest.json` | Per-mesh body part, material, tint slot, offset, size, triangle count; attachments |
| `assets/PioneerSuit.blend` | The assembled source scene |
| `roblox/src/` | Luau, Rojo layout (`roblox/default.project.json`) |
| `roblox/animations/` | `TV_Idle`, `TV_Walk`, `TV_Run`, `TV_WristCheck`, `TV_VisorToggle` as `KeyframeSequence` `.rbxmx` |
| `roblox/studio/StudioSetup.luau` | One-time command-bar script: builds the asset folders and SurfaceAppearance templates |
| `roblox/tests/` | Pure-logic tests for the catalog and appearance schema |
| `renders/` | Blender Cycles look-dev renders (not Studio screenshots) |
| `docs/INTEGRATION.md` | Contracts, import steps, performance, known limits |
| `docs/COLLABORATION.md` | Notes for other agents and developers working on TINYVERSE |

## The suit

- **Helmet:** composite shell, titanium frame, separate hinged visor (`TV_VisorHinge`), seal, lock ring, ear modules, dorsal sensor spine, status LEDs, helmet lamp attachment.
- **Suit:** ripstop pressure garment with folds. Shaped pec plates, a yoke, flex side ribs, a collar ring, elbow and knee bellows, knee pads and shin guards, a belt with buckle and pouches, a chest emblem and stripes.
- **Gloves:** shaped palms, articulated fingers and thumb, knuckle plates, rubber grip, tinted cuffs.
- **Boots:** fabric uppers, rubber tread sole, toe and heel caps, straps, ankle ring and buckles.
- **Backpack:** chassis and lid, aluminium frame, two titanium tanks, valves, vents, a status light, a pouch, and hoses into the yoke ports.
- **Wrist computer:** left forearm. Bezel, live `SurfaceGui` screen (mission, planet, objective, temperature, O₂, battery, hazard), buttons and dial.
- **Accessories:** shoulder lamp (a real `SpotLight`), antenna, thigh pouch.
- **Mount points:** back, pack side, both hips, chest, shoulder light, wrist screen, visor pivot, helmet lamp, backpack status, dust emitter.

Colour is data, not texture. Every hard and soft surface has a tint slot (primary, secondary or
accent) driven through `SurfaceAppearance.Color`, so the six presets and the 19-colour palette need
no extra textures.

| Preset | Primary / Secondary / Accent / Visor |
| --- | --- |
| Expedition | Expedition White / Graphite / Safety Orange / Gold |
| Survey Slate | Survey Slate / Deep Slate / Signal Cyan / Teal |
| Highland Sand | Highland Sand / Umber / Ochre / Gold |
| Glacier | Glacier / Steel Blue / Rescue Red / Frost |
| Night Shift | Gunmetal / Carbon / Amber / Smoke |
| Field Olive | Field Olive / Moss / Ember / Gold |

![Palettes](renders/03_palettes_six.png)

## Regenerating

```bash
python -m venv bvenv && bvenv/bin/pip install bpy==5.1.2 numpy pillow   # Python 3.13
# decal text uses the Inter font (/usr/share/fonts/opentype/inter, falls back to DejaVu Sans)
cd blender
../bvenv/bin/python textures.py      # assets/textures
../bvenv/bin/python build.py         # meshes, manifest, .blend, PioneerManifest.luau
python3 anims.py                     # roblox/animations/*.rbxmx (plain Python, no bpy)
../bvenv/bin/python render.py        # renders/ (add --quick for fast low-sample previews)
```

Tests and checks (no Studio needed):

```bash
python3 roblox/tests/run.py /path/to/luau          # 48 schema/catalog checks
luau-lsp analyze --platform=roblox --definitions=@roblox=globalTypes.d.luau \
  --sourcemap=sourcemap.json roblox/src/**/*.luau   # strict type check
```

## Status

Done and verified in this environment:

- Meshes, textures, manifest, FBX and GLB are generated. The build is deterministic.
- All 18 Luau files (16 runtime, the Studio setup script and the test spec) are `--!strict` and pass strict type checking with the Roblox type definitions (luau-lsp, 0 errors, 0 warnings). They also compile.
- 48 behaviour tests pass: sanitize rejects locked, unknown and roadmap items; all six presets are valid and distinct; randomize stays within owned items; the serialize round trip holds; nothing is sold.
- The five animations are exported as `KeyframeSequence` files, and their poses were checked in contact-sheet renders (`renders/20`–`24`).
- Blender look-dev renders: hero, turnaround, six palettes, close-ups, and daylight, night, cave and research-station scenes.

**Not done**, because Studio and the game are not reachable from here:

- Importing into Studio, uploading the textures and animations, and taking real Studio screenshots.
- In-game tests on the home planet, in caves, the research station, the rover and the cockpit. The renders are lighting studies, not gameplay tests.
- Wiring into TINYVERSE's own inventory, unlocks, data and movement systems. The kit exposes hooks for these instead of replacing anything (see `docs/INTEGRATION.md`).
- Tiers 2–5 exist only as catalog roadmap entries marked "In development".
- The first-expedition cinematic: the kit only fires the `ExpeditionBegin` signal for the game to hook.
