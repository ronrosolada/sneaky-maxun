# Sneaky Maxun — pilot asset pack

## Pipeline and visual review

**Vector-first.** Python authors SVG paths and layered shapes, librsvg/Cairo rasterizes, and Pillow builds the registered sheets at fixed sizes and writes straight-alpha sRGB RGBA PNGs. One rig per character makes the facings and poses reproducible without image-to-image drift. The path/fence exports use native-resolution rasterization so matching edges remain pixel-identical. Key art adds vector lighting and stipple. Grass and the two full-bleed marketing images have intentionally opaque content; the contact sheet also has deliberate opaque backgrounds. No baked checkerboards. No discretionary image generation: **0 generations, 0 estimated image-generation credits**.

Before batch production, the three-piece pilot rendered Maxun front idle, ranger front idle, and a kit of lawn, dirt path, tree, bush and rock. A visual reviewer compared those renders with the existing desktop and Android procedural captures. The new layered silhouettes and exposed roots improved the park read; contrast needed work at phone scale. Two refinements strengthened the sprout and ranger collar, then clarified Maxun's brow, subdued foliage flecks and composed the elbow/vision-cone game-scale proof. Reproduce that proof with `python -B assets/source/proof.py /absolute/path/to/proof.png`.

- **Visual pass (pilot still):** Independent pixel review of the revised proof saw distinct characters at about 64 px body height: Maxun's sprout, shaggy shape and pale face versus the ranger's broad brim and boots. The visible dirt elbow read as a continuous trail.
- **Visual limitation:** The ranger's cool neckerchief reads more as collar trim than a knot at 64 px, and disappears at the smallest test size. Fine face detail is crowded there. Only the visible elbow was visually reviewed; all modular joins were checked by pixel profiles instead.
- **Pending:** Full contact sheet, all facings in motion, key art/store mask and in-game HUD/touch on a 6-inch phone. Direct final-board visual analysis was blocked by a vision model/provider mismatch. Headless texture creation is not a screen or APK test. The final reviewer should open `assets/pilot/contact_sheet.png` plus both key-art PNGs at native size before approving.

## Inventory and status

| Group | Delivered | Status |
| --- | --- | --- |
| Characters | Maxun four-view turnaround, walk, sneak, idle; ranger four-view turnaround, walk, alert; shared soft contact shadow. | 72 tested frame cells. Turnarounds are 1280×400, left to right down, left, right, up. |
| Terrain and park | Three grass tiles; dirt horizontal/vertical straight, NE corner, T junction, end cap, cross; H/V/corner fence; large tree and bush, rock, flowers, stump, log, picnic table, basket, cooler, radio, bench, lamp, park sign, exit gate. | Tests pass for alpha, dimensions and all matching tile ports. Furniture and gate are static; gate status still comes from game state. |
| Food | Acorn, sandwich, apple, cake slice, soda can, chips bag, picnic basket. | All seven exported at 64×64 with bottom anchors. Only acorn has gameplay today. |
| UI | Stick base/knob, sneak/interact with pressed swaps, acorn/eye/clock/hand/alert icons, panel and button nine-slice. | Texture/state checks pass; real phone legibility and multitouch still to verify. |
| Review and launch | 1024×1024 icon, 1920×1080 key art, two-background contact sheet. | Files verified; marketing composition and icon mask approval pending. |

`assets/manifest.json` is the exact file inventory, dimensions, pixel pivots (cell-local on sheets), frame grids, row/facing order, timing and provenance. Contact sheet is intentionally text-free; use its `layout.row_major_paths` index (left to right, top to bottom, four paired entries per row). Green and cream swatches show the same asset. All requested files were delivered. The four-frame ranger walk follows the explicit deliverable grid at 10 fps; Maxun's walk is six frames at 10 fps. No stretch items were required for this batch.

## Godot integration map (not applied)

| Location | Replace / wire | Preserve |
| --- | --- | --- |
| `scenes/main.tscn`, `scripts/game.gd:263` | Move lawn/dirt to ordered 64×64 tile layers. Use `path_t_end` as the E/S/W T; `path_end` is the N-only cap. Other ports are in the manifest. Build a fence art layer alongside the walls; the corner joins S/W. Try native oriented straight tiles before rotated ones. | World extents, world coordinates and sight-line collision rects. Fit the modular layout to existing path waypoints; no art-driven collision. |
| `scripts/game.gd:156`, `:180`, `:235` | Place tree/bush and exit visuals using manifest bottom pivots; compare scale against the existing trunk radius and bush radius. Put foreground bush/trees and actors in a shared y-sort band, ground shadows below and floor underneath. Add other scenery selectively around the picnic. For the gate, use the amber arch and animate its tint/glow from the existing gate state. Park/gate signage uses pictograms; keep any dynamic EXIT text in-engine. | Tree bodies, concealment checks and exit trigger. Existing hard actor z-indices need harmonizing if y-sorting. Keep acorns discoverable at bush edges or via an above-cover hint. |
| `scripts/player.gd:93` | Use Maxun 160×160 sheets. Map facing by dominant axis while retaining previous facing near ties; select idle/sneak/walk from movement and sneak state. Try 0.34–0.55 sprite scale in the scene; review at play cadence. With a non-centered sprite, offset by `(-80,-150)` sprite pixels. | Radius, movement, camera, concealment opacity, and invulnerability. Place the soft shadow at the feet independently of the sprite animation. |
| `scripts/guard.gd:102` | Use ranger walk and alert sheets; use a turnaround-independent still from the walk sheet for patrol waits. Counter-rotate the art child or separate it from the rotating cone so the four sprites stay upright. Use `icon_alert` over the alert pose; keep the exclamation out of the animation cells. | Facing vectors, patrol logic, vision geometry, cone/arc visibility and detection. |
| `scripts/acorn.gd:30` | Replace nut/shine drawing with `props/acorn.png`; scale to roughly the existing visual footprint first. Offset texture by its bottom pivot; bob only the nut and keep the ground shadow fixed. Other foods are ready for future pickup/interaction scenes. | Existing Area2D, signal, radius and collection rules. |
| `scripts/hud.gd:13` | Use `panel_9slice` for compact cream backing and the acorn/clock/eye icons for objective/timer/detection; set `StyleBoxTexture` texture margins L/T/R/B = 28 px. Use Fredoka only with its licence, and keep text localized/live. | Timer, objective, alert, feedback and existing layout constraints. |
| `scripts/touch_controls.gd:61` | Draw the base/knob centered at the existing control positions and switch the sneak art using the existing hold state. Interact has art, not a new touch target in this pilot. Generic `button_9slice` uses 28 px margins and the manifest's tint/inset treatment. | Raw multi-touch finger ownership, stick dead zone and travel, sneak affordance; confirm hit targets at least 56 dp after viewport scaling. Keep a live label if paw-only discoverability is weak. |
| App packaging (later) | Deploy the square full-bleed app icon after checking Android adaptive-icon masking; use the landscape art as review/store artwork. Exclude source, turnarounds, contact sheet and marketing textures from the game payload unless used. | No project/export edits made in this handoff. |

Import sprites losslessly to start. Disable mipmaps for initial native/near-native UI; use linear filtering on sprites and test on the device at the actual scale. For animated sheets prefer `AtlasTexture` regions with filter clipping enabled. Start with the anchor positions in the manifest, not the transparent canvas center.

## Reproduction and verification

The authoring tools are in `assets/source/`. Linux requirements: Python 3 + Pillow 13, cairo, librsvg-2 and GObject. Build: `python -B assets/source/build.py`. Verify: `python -B assets/source/verify.py`. Optional Godot smoke test: from an isolated project directory, call `godot --headless --path /absolute/path/to/isolated/project --script /absolute/path/to/repo/assets/source/verify_godot.gd -- /absolute/path/to/repo`.

```text
PASS: 57 RGBA/sRGB PNGs, 51 requested files, manifest and contact-sheet index agree.
PASS: 72 unique-in-row, shadow-free registered animation cells; planted feet at y=150 (±1 px).
PASS: silhouette heights (px) maxun_walk 118–120, maxun_sneak 112–113, maxun_idle 118–119, ranger_walk 111–112, ranger_alert 110–112.
PASS: 3 grass variants, 14 path ports and 6 fence ports match pixel profiles.
PASS: pressed states, nine-slice margins, alpha/matte spot checks and key-art dimensions.
PASS: Godot 4.7.2-stable (official) decoded and created 57 RGBA8 ImageTextures (headless).
PASS: byte-identical rebuild for 58 files (57 PNGs and manifest).
```

**Next batch:** Irene should check the contact sheet, wire one trailhead screen (characters, acorn, an elbow/fence join and both visible controls), then capture a 1280×720 still plus a real-phone sneak/patrol clip. Confirm the sprout in all facings, canopy/feet ordering and hidden indicators, visibility of the ranger in foliage/cone overlap, and simultaneous stick+sneak. Adjust scale and control labels before dressing the full park. Do dusk variants and disguise/carry assets only after that test.
