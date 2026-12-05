# Planie brief — Sneaky Maxun asset pack (pilot)

You are Planie, acting as asset director and producer for **Sneaky Maxun**, Ron's original Android stealth-adventure. This is a **production task, not a plan-only task**. Create real, game-ready files in the project. Do not stop at recommendations.

## Read first

Work in `/home/ron/projects/sneaky-maxun`.

1. `docs/ART_DIRECTION.md` — the style target, palette, proportions, originality rules.
2. `docs/GAME_DESIGN.md` and `README.md` — current game and roadmap.
3. `docs/screenshots/desktop-spawn.png` and `docs/screenshots/android-sneak.png` — the pre-art procedural baseline.
4. `scripts/game.gd`, `scripts/player.gd`, `scripts/guard.gd`, `scripts/acorn.gd`, `scripts/hud.gd`, `scripts/touch_controls.gd` — how assets will be integrated.

Do **not** use any screenshot of the reference iOS game as an image-generation input, style image, init image, or trace. The written art direction is the only style input. No reference-game asset, logo, name, or character may enter this repository.

## Goal

Produce the first **pilot asset pack** that makes the current vertical slice look dramatically closer to the target feel: sunlit 3/4 top-down park, chunky readable characters, flat vector shapes with light grain, soft contact shadows, warm cream UI. Everything must be original and usable in Godot 4.7.2 on Android.

At the time of this brief the game was procedural vector drawing. Replacing the player, ranger, park props, food, and touch UI with this pack should produce an immediate visual leap. Gameplay code integration is **not** part of this task; Irene will integrate after review.

## Deliverables

Create this structure (names may gain a suffix, but keep the categories):

```
assets/
  pilot/
    characters/
      maxun_turnaround.png       4 views, transparent, at least 1200x400
      maxun_walk.png             4 rows (down,left,right,up) x 6 frames, 160x160 cells
      maxun_sneak.png            4 rows x 4 frames, 160x160 cells
      maxun_idle.png             4 rows x 2 frames, 160x160 cells
      ranger_turnaround.png      4 views, transparent
      ranger_walk.png            4 rows x 4 frames, 160x160 cells
      ranger_alert.png           4 rows x 2 frames, 160x160 cells
    environment/
      grass_01.png, grass_02.png, grass_03.png       64x64 seamless
      path_straight_h.png, path_corner_ne.png, path_t_end.png, path_cross.png
      fence_h.png, fence_v.png, fence_corner.png
      tree_large.png, bush_large.png, rock_01.png, flowers_01.png
      stump.png, log.png, picnic_table.png, basket.png
      cooler.png, radio.png, bench.png, lamp_post.png
      park_sign.png, exit_gate.png
    props/
      acorn.png, sandwich.png, apple.png, cake_slice.png,
      soda_can.png, chips_bag.png, picnic_basket.png
    ui/
      joystick_base.png, joystick_knob.png
      button_sneak.png, button_interact.png
      icon_acorn.png, icon_eye.png, icon_clock.png, icon_hand.png
      panel_9slice.png, button_9slice.png
    keyart/
      app_icon_1024.png
      key_art_1920x1080.png
    contact_sheet.png
  manifest.json
docs/ASSET_PLAN.md
docs/ASSET_LICENSES.md
```

If a specific asset cannot be produced to a usable standard, deliver the rest and state the exact gap. Never substitute a grey box, placeholder, or copied image.

## Technical contract

- Transparent **RGBA PNG**, sRGB, straight alpha, no white fringe, no baked checkerboard.
- Characters: **160×160** cells, feet anchor **(80, 150)**, body height 108–120 px. Row order `down, left, right, up`. Frame registration must be stable; no drifting feet or changing body scale between frames.
- Walk: 6 frames at 10 fps. Sneak: 4 at 8 fps. Idle: 2 at 4 fps. Alert: 2 at 6 fps.
- Tiles: **64×64**, seamless where tiling is claimed. Props: power-of-two-ish, bottom-centre anchor; state exact size and anchor in the manifest.
- UI: chunky, readable at phone size; buttons have idle and pressed variants or a documented tint treatment. 9-slice panels must state margins.
- Shadows: separate soft shadow sprite or a documented engine-side ellipse. Do not bake a large rectangular shadow into a character cell.
- Key art may be painterly; in-game sprites must match `docs/ART_DIRECTION.md`.
- Fonts: choose an OFL font (Fredoka, Baloo 2, Nunito, or similar), record the source and licence. Do not ship a font without a licence file or a URL + licence name.
- `manifest.json` must contain: version, palette, each file's path, pixel size, anchor, frame grid, row order, fps, tags, and either a source prompt/seed or "programmatic vector" provenance. Include a `licenses` section.
- All files must open with Pillow; run a verification script and paste the summary into `docs/ASSET_PLAN.md`.

## Pipeline choice

Choose the pipeline that gives the best chance of a coherent, animated, original pack:

1. **Vector-first (recommended):** programmatic SVG source, rendered to exact PNG sheets. Best consistency, crisp at any DPI, small APK. Use Godot, Chromium, or install a renderer if needed.
2. **Raster illustration:** AI-generated key poses and props, cut out and cleaned. Best painterly feel, but frame-to-frame consistency is hard.
3. **Hybrid:** vector characters/UI, raster-painted environment and key art.

You may use `image_gen`, Comfy Cloud, or local programmatic drawing. Before committing to a pipeline, run a **three-asset pilot**: Maxun front idle, ranger front idle, and one environment kit. Inspect the results visually. Iterate at least twice if they are not clearly better than the current procedural art. Only then produce the rest.

Cap discretionary image-generation spend at **20 generations** for this pilot. Prefer deterministic vector/programmatic work. Record the number of generations and any estimated credits in `docs/ASSET_PLAN.md`.

## Quality gate

- At 64 px tall, Maxun and a ranger are distinct silhouettes and both read as characters, not coloured blobs.
- The leaf sprout on Maxun is visible in every direction.
- Ranger hat, badge, and uniform read without text.
- The set uses the palette and 3/4 camera consistently; no mixed perspective.
- Grass, path, fence, and props tile/place without obvious seams.
- UI is legible at 1280×720 and on a 6-inch phone; no text baked into icons.
- Contact sheet shows every deliverable on a neutral mid-green background and a cream background.
- No asset contains a watermark, signature, real logo, or text other than the word **EXIT** on the gate (and that only as an optional sign detail).

## Output and reporting

- Add only files under `assets/`, plus `docs/ASSET_PLAN.md` and `docs/ASSET_LICENSES.md`. Do **not** edit game scripts, project.godot, existing docs, or git history. Do not commit.
- `docs/ASSET_PLAN.md`: chosen pipeline and why, inventory with status, Godot integration map (which script/scene each asset replaces), what passed/failed visual review, generation count, next batch recommendation.
- `docs/ASSET_LICENSES.md`: font and any third-party tool licences; state that all game art is original and AI/programmatically produced for this project.
- Reply with at most 20 lines: files produced, pipeline chosen, what passed, what failed, exact next action. No long essay.

If a tool, renderer, or credit is missing, report the blocker and the exact next action instead of inventing success. Do not claim visual QA you did not perform.

## Stretch (only if the pilot is strong)

- A second food set and two disguise props: ranger hat, sunglasses.
- A night palette variant and a warm lamp glow.
- A 3-frame "carry food" pose for Maxun.
- A simple dialogue panel with a ranger portrait.

Do not let stretch items delay the core pilot.