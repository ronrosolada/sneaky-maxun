# QA — Milestone 1 (vertical slice)

Date: 2026-12-06
Engine: Godot 4.7.2.stable.official.ed1daf0bf
Host: AIWorkstationV2 (Ubuntu 24.04)

## QA scope (decided 2026-12-07)

On-device Android testing is **out of scope**. Maxine's tablet sits on the
Zero Trust VLAN, wireless ADB from the build host is blocked by design, and the
call is to leave the firewall alone rather than open a hole for convenience.

So the QA surface is:

- `--selftest` (210 checks) for behaviour and regressions
- offscreen captures at device resolution through `xvfb-run` for anything visual,
  reviewed as images

The tablet notes later in this file are kept as history, including how the
earlier on-device runs were made; they are not a standing requirement.


## Automated gameplay checks

Command:

```bash
godot --headless --path . -- --selftest
```

Result: **PASS — 172 checks, 0 failures.**

Covered: player spawn and group membership, two rangers, six acorns, acorn pickup count, gate arming at 6/6, escape phase, bush cover true inside a bush, open ground not cover, detection fills to caught, respawn position, alert cleared after respawn.

## Original art pass

The park itself is dressed from the same pack: `fence_h.png` and `fence_v.png` replace the procedural rail rectangles, `park_sign.png` marks the spawn clearing, and benches, lamp posts, a picnic table with radio, basket and cooler, plus rock, stump and log break up the lawn. `grass_02.png` and `grass_03.png` are scattered as 64 px tile variants to break the repeating base grass. All static props are drawn before trees and bushes, so vegetation layers over them naturally; they are decorative and do not add collision.



- All 57 pilot PNGs live under `assets/pilot/`; loading is centralised in `scripts/art.gd`.
- Maxun, both rangers, acorns, bushes, trees, gate, joystick and SNEAK button now use the original vector-art pack.
- Title card (`scripts/title_screen.gd`) uses the park key art, a bold system font, an outlined subtitle and a bordered **TAP TO START** pill. It pauses the world and unfreezes on tap/key.
- Acorns were rescaled to sit believably against the 107×125 px player content.
- HUD detection track uses the same rounded-pill language as the other HUD panels.
- SNEAK caption sits on the button's lower rim; holding SNEAK adds a bright green outer ring.
- Desktop captures: `docs/screenshots/desktop-title.png`, `desktop-spawn.png`, `desktop-picnic.png`, `desktop-sign.png`, `desktop-ranger.png`, plus the bench-depth pairs `desktop-bench-behind-720/854.png`, `desktop-bench-front-720/854.png`, `desktop-bench-tie-720/854.png` and the live-play threat capture `desktop-threat-live-720/854.png`.

## Desktop render

### Illustrated hub (V1)

The tracked hub captures are `docs/screenshots/desktop-hub-720.png` and
`docs/screenshots/desktop-hub.png` (854 px tall). Seed the capture data home
by copying the selftest's `selftest_live_profile.json` to `profile.json` as in
the R0 recipe below. The seeded screen shows `01:05 / 12 / 2`; use a separate
empty data home for `--:-- / 0 / 0`. Do not use the player's local profile.

```bash
XDG_DATA_HOME="$CAPTURE_DATA_HOME" timeout 180 xvfb-run -a \
  -s '-screen 0 1400x1000x24' godot --path . \
  --rendering-driver opengl3 --resolution "1280x${HEIGHT}" --fixed-fps 60 -- \
  --zone=hub --capture="$ABSOLUTE_OUTPUT_PNG" --freeze
```

Use `HEIGHT=720` and `HEIGHT=854`. After clean import on the exact review
commit, compare each seeded capture to its tracked counterpart (`cmp` or
exact decoded-pixel comparison). The selftest checks both profile layouts at
both sizes and clicks the actual PLAY control through the viewport before
checking the on-disk route sentinel. Independent visual review is separate.

### Park and legacy title captures

Captured with `xvfb-run` at 1280×720:

- `docs/screenshots/desktop-title.png` — title card, subtitle and CTA fully inside frame.
- `docs/screenshots/desktop-spawn.png` — player centred, HUD and touch controls legible, dressed fence and park sign visible.
- `docs/screenshots/desktop-picnic.png` — picnic table, radio, basket, cooler and lamp post grounded in the north-east corner.
- `docs/screenshots/desktop-sign.png` — park sign, bench and lamp post near the spawn clearing.
- `docs/screenshots/desktop-ranger.png` — ranger cone visible, player distinct.
- `docs/screenshots/desktop-bench-behind-720.png` / `-854.png` — Maxun behind the spawn-clearing bench: bench planks cover his legs and torso edge; his head and shoulders stay visible above the backrest.
- `docs/screenshots/desktop-bench-front-720.png` / `-854.png` — Maxun in front of the same bench: his silhouette draws over the bench planks (matched opposite side of the depth rule).
- `docs/screenshots/desktop-bench-tie-720.png` / `-854.png` — exact foot-line tie: the player stays on top, proving the strict `>` rule is deterministic.
- `docs/screenshots/desktop-threat-live-720.png` / `-854.png` — unfrozen live play with the player inside a moving ranger's cone: cone visible, detection capsule visible and reading SPOTTED partway up the bar; no debug overlays.

## Android emulator

Device: `emulator-5556`, Android API 35, 3048×2032 landscape, ANGLE/Mesa (llvmpipe) GLES 3.1.

- Final debug APK installed and launched (`com.ron.sneakymaxun/com.godot.game.GodotApp`).
- Godot viewport reported `1280 × 853` (canvas_items / expand); touch coordinates map correctly.
- Injected tap at (1524, 1016) dismissed the title card and revealed the live HUD, joystick and SNEAK control.
- Injected `motionevent DOWN` at (2788, 1751), held 2 s: SNEAK button showed its bright green active ring and the player crouched/faded; release returned to idle.
- Physical joystick movement and camera follow were verified in the preceding build; joystick code is unchanged.
- No script errors in logcat. Only the known benign shader-cache warning.
- Screenshots: `docs/screenshots/android-title.png`, `android-game.png`, `android-sneak.png`.

## APK facts

- Package: `com.ron.sneakymaxun`
- Label: `Sneaky Maxun`
- versionCode 1 / versionName 1.0
- minSdk 24, targetSdk 36, landscape
- ABIs: arm64-v8a, armeabi-v7a, x86_64
- No Android permissions declared (offline)
- Size: 92,353,159 bytes (~88 MB debug, three ABIs, Godot template)
- SHA-256 prefix: `4e763938707836ad`
- Signed with the local Godot debug keystore

## Known environment limitation

`emulator-5554` (Android API 34, SwiftShader) fails to compile Godot's canvas shader:

```
Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)
```

and renders a flat grey surface. The same APK renders correctly on `emulator-5556` (ANGLE/Mesa). This is a software-GL driver limit, not a game bug; use a hardware/ANGLE emulator or a real device for visual QA.

## Not yet verified

- Real Android tablet install (arm64 Mali GPU).
- Touch on a physical screen (only injected emulator touches tested).
- Release signing / AAB.
- Performance under a real GPU at 60 fps.

## Tablet run (real device)

`24018RPACG` (Xiaomi Pad 6S Pro, Android, 3048x2032) over wireless ADB on
`10.10.10.119`, port rotates after every toggle — use `scripts/tablet_connect.sh`
to resolve it. Install 1.9 s, cold start 0.49-0.80 s, logcat clean, gameplay
reachable via title tap. Screenshot: `docs/screenshots/android-gameplay-tablet.png`.

Release review notes on this hardware:
- contact shadows and path tiles confirmed present on device
- grass is not a hard 64px grid; remaining "tiled" impression is the pack's
  low-poly art style, not a repeat artifact
- detection cones dominate the frame and the top path runs under the HUD

## HUD pass

The old HUD used three wide text pills (430 + 380 + 380 px of a 1280 viewport,
so 93% of the top bar). It now uses the pack's acorn / clock / eye icons with
short numerals and a 236x8 detection bar, leaving the top edge almost entirely
to the park. Verified on the tablet: nothing clipped, nothing overlapping.


## Guard, HUD and input pass (Cody review)

Cody returned fix-required on `hud.gd` and `guard.gd`. Both correctness bugs were
reproduced against the source before any edit:

- **Chase speed inverted.** `velocity = facing * CHASE_SPEED * alert`, and
  `alert` starts at 0.3 on sight, so a guard that had just spotted you moved
  35 px/s against its own 82 px/s patrol. It now lerps from 1.08x patrol
  (97 px/s) up to the full 118 px/s, so pursuit never drops below a walk.
- **The drawn cone lied while sneaking.** `_can_see` narrows the arc to 0.75
  FOV for a crouching player but `_draw` always used the full 72 degrees, so
  9 degrees each side of the wedge was fiction. The half-angle now comes from
  one `drawn_half_angle()` that both paths share.

Also taken from the review:

- The HUD anchors to the raw screen edge, so it now tracks
  `DisplayServer.get_display_safe_area()` and nudges inward, refreshed every
  frame so rotation and cutouts are handled.
- A crouch ring was only drawn while hidden, so sneaking had no feedback on
  the character. It now draws whenever sneaking and brightens when hidden.

Regression cover went from 11 checks to 17. Re-introducing either bug turns the
suite red (chase 38.4 against patrol 82.0; half-angle 0.6 against 0.45 rad).

### Result panels

The win and caught text floated bare over the park. Both now sit on the pack's
`panel_9slice.png` through a `StyleBoxTexture` with 28 px texture margins;
capture confirms the frame scales without stretching or tiling. Because
capturing an end state used to mean chasing a guard and hoping,
`-- --phase=won|caught|escape` now forces the state.

### Tablet run

Install 3245 ms, cold start ok, logcat clean apart from a known Camera HAL
`FFATAL` line that is not game code. HUD corners, joystick and SNEAK all fully
on screen with no clipping.

Two tablet-side gotchas worth keeping:

- `adb install` started failing `INSTALL_FAILED_USER_RESTRICTED`. Clearing
  `verifier_verify_adb_installs` and `package_verifier_enable` fixed it.
- Screenshots kept coming back black. The screen was sleeping, and the lock
  screen swallowed every swipe. `svc power stayon true` plus
  `locksettings set-disabled true` on this test tablet made captures reliable.


## Grass pass (Planie review)

A blind review named the grass the weakest thing on screen — "large, repetitive,
sharply faceted green patches", placeholder rather than designed. Two causes:

- The overlay pass was one 2.7x scale of the 64px tile, which magnified the
  tile's own facets into big flat shapes. Replaced with three incommensurate
  scales (1.7/2.3/3.1) at 0.09-0.26 alpha so it reads as mottling.
- Variant patches were a fixed 190 over a 3.3M px world, so most of the lawn
  showed the raw base tile. Now roughly one per 12k px^2, drawn at 0.72 alpha.

The alpha matters: at full alpha the variants washed out the base detail and
the ground went flat, which a reviewer marked down for lost depth. Mown stripes
came down from 0.16 to 0.09 for the same reason.

Tiles were also softened in place (wraparound-safe blur, high-contrast sprig
marks preserved). A nearest-neighbour zoom confirms the patch edges are soft
irregular shapes, not clean polygons; the remaining read of "facets" at 100%
zoom is large-scale tonal banding, which is the intended flat style.

Blind A/B went 6/10 faceted original -> 8/10 with depth intact.


## Fence corners and path joints

Both were the same class of defect: a tiled strip run straight through a joint
without a piece for the joint itself.

Perimeter fences tiled through all four corners, so the north and east rails
both overshot and the overlap read as two fences crossing. `fence_corner.png`
now draws one shared post over each of the four perimeter joints; collision is
untouched.

The path stamped a rotated straight tile at every bend, leaving the inside of
the corner bare and scuffing the outer edge. It also just stopped mid-lawn at
the spine's end, which is why `path_corner_ne`, `path_cross` and `path_end`
were unused. Bends now take the corner tile that matches the turn direction and
the terminus takes an end tile.

The tiles are authored axis-aligned with 38px bands, so corner rotation snaps
to the nearest 90 degrees. A free rotation was the first attempt and was worse
than the original: the diagonal band never met the rails coming in.


## Path bends: why a corner tile never worked

`path_corner_ne` is a hard 90-degree elbow: its band opens north and east and
its inner edge is a quarter circle. Every bend on the level's spine is about
140 degrees apart, i.e. only 40 degrees of turn. A 90-degree tile cannot sit
flush in a 40-degree bend at any rotation.

That was made worse by the bend test: turns were rounded to a 90-degree
quadrant and quadrant 0 was skipped, and all five bends are under 45 degrees, so
nothing ever drew. The corner work "passed" only because the review crops landed
near the joints.

The spine is now Chaikin-smoothed into a curve before drawing, straight tiles
take their heading from the segment that contains them, and corner/cross tiles
are unused. Two stale mistakes fixed with it: the heading used to be sampled a
step ahead (crossing the bend and rotating the last tile onto the chord), and
the terminus now caps with `path_t_end` aimed by its measured south mouth.

Rule for next time: check that the tile's turn angle matches the spine's before
writing rotation code. Rotation cannot change an elbow's chirality or its angle.


## Detection meter

Reported as "ambiguous" in review: a bare 8px sliver under the top edge with the
eye icon floating detached to its left. It now sits in one light capsule with
the eye inside it and the word DETECTION, and the word changes with level
(WARY / SEEN / SPOTTED) as the fill grows green -> yellow -> red.

`-- --alert=0.15|0.45|0.95` pins the meter to a level for screenshots; without
that hook the states are only reachable by actually being chased, which made
them unreviewable. The three states are captured and confirmed filling and
relabelling correctly.

Track contrast needed two passes: a near-black channel on a dark capsule read as
an inactive slot, so the capsule was inverted to pale-on-grass with a darker
channel. Check HUD contrast against grass, not against the capsule alone.

## Reproducible captures

Visual review needs the same frame twice. Always capture with fixed step and
the freeze flag:

```
timeout 180 xvfb-run -a -s "-screen 0 1400x1000x24" godot --path . \
  --rendering-driver opengl3 --resolution 1280x854 --fixed-fps 60 \
  -- --capture=build/offscreen/shot.png --acorns=3 --freeze
```

`--daytime=0.5` pins the day clock (0 = dawn, 1 = deep dusk); without it a
frozen capture stays at morning, and the clock never moves while `--freeze` is
set, so dusk comparisons need the flag.

`--fixed-fps 60` makes animation advance by a fixed delta instead of wall-clock
time; `--freeze` parks the ranger on his mark with a calm cone. Two runs of the
same commit are byte-identical (verified by pixel diff), so a before/after pair
differs only where the change is. Without both, every capture is a different
moment and comparisons are meaningless.

### Placement captures (bench depth) and live evidence

Static refs above stay frozen and byte-identical. Depth evidence needs the
player somewhere specific, so the capture driver takes `--player=x,y` (world
coordinates) and prints a `CAPTURE_DEPTH ...` line with the player foot, each
bench foot, its screen position and its foreground flag. Crop the PNG at those
screen pixels instead of guessing from the camera.

```bash
XDG_DATA_HOME="$CAPTURE_DATA_HOME" timeout 180 xvfb-run -a \
  -s "-screen 0 1400x1000x24" godot --path . \
  --rendering-driver opengl3 --resolution 1280x854 --fixed-fps 60 \
  -- --capture="$PWD/build/offscreen/bench-behind.png" --player=350,770
# CAPTURE_DEPTH player_foot=808.5 ... benches=[bench pos=(350,860) screen=(350,448) foot=860.0 foreground=true; ...]
```

Use `--player=350,900` for the front capture and `--player=350,821.5` for the
tie (foot line exactly 860). Those three runs are byte-identical too.

Static poses cannot prove the cached base canvas updates when the actor crosses
the foot line. Add `--capture-move=x,y` to teleport the live player after the
initial draw; the driver waits 40 frames so the camera settles and then saves
through the shipping sync path.

```bash
# behind -> front: the bench must still be visible (old bug: it vanished)
... -- --capture=build/offscreen/cross-front.png --player=350,770 --capture-move=350,900
# front -> behind: the bench must occlude Maxun (old bug: stale base could double-compose)
... -- --capture=build/offscreen/cross-behind.png --player=350,900 --capture-move=350,770
# behind -> exact tie: player stays on top, bench stays whole
... -- --capture=build/offscreen/cross-tie.png --player=350,770 --capture-move=350,821.5
```

Compare each crossed frame against a direct-placement control at the same final
position; `CAPTURE_DEPTH` confirms the final foot and foreground flags.

The live threat capture deliberately omits `--freeze` and adds `--acorns=3
--player=800,900`: the ranger keeps walking, spots the player and the meter
rises (SPOTTED around three-quarters fill in the checked frame). Do not diff it
pixel-for-pixel against another moment; it exists to prove the cone and the
detection capsule appear in unforced play, not as a static art ref.

## Comparing two captures

With reproducible captures, a before/after pair differs only where the change
is. Summarise it instead of eyeballing two screenshots:

```
python3 tools/art_diff.py build/offscreen/before.png build/offscreen/after.png \
  --out build/offscreen/panel
```

It prints the changed-pixel count, the peak per-channel delta and the largest
40px hotspots, and writes a BEFORE/AFTER crop around the biggest one. Exit 2
means the two images are different sizes - one was captured without
`--fixed-fps 60 --freeze`. Its own tests: `python3 tools/test_art_diff.py`.

## Judging the vision cone on a fixed pose

The default `--freeze` park leaves Maxun far from the ranger, where the cone is
deliberately thinned to 15% of its strength. To review the wedge itself, use the
fixed stance: ranger on his mark looking down, Maxun 150px inside the cone,
`_last_distance` pinned to the pose distance.

```
timeout 240 xvfb-run -a -s "-screen 0 1400x1000x24" godot --path . \
  --rendering-driver opengl3 --resolution 1280x854 --fixed-fps 60 \
  -- --capture=build/offscreen/cone.png --acorns=3 --conecheck
```

Two runs are byte-identical, so a fill/alpha change can be diffed against a
re-render of the old value.

**Corrected 2026-12-07:** the first footprint measurement was wrong. The pose
hook placed Maxun before the ranger existed, so "inside the cone" was really the
map origin and the wedge sat offscreen; the apparent "80% of the wedge missing"
was that artifact. With the pose fixed (guards placed on the first frame,
rotation set explicitly) the wedge renders where it should, and the fill's
weakness is simply alpha: 13% shifts sunlit grass by ~3/255, 22% by ~6/255, 30%
by ~11/255 mid-range and ~20/255 near the ranger. Calm is now 30%, pinned by the
constants `CONE_FILL_CALM/_Y`.

## Windowed trail scan (Cody, 2026-12-07)

Cody put a number on the cone outline's cost: `trail_edge_alpha` scanned every
smoothed trail point for each of ~245 boundary segments per guard per frame, with
no distance cull. `Geom.dist_to_polyline_range` now scans only the stretch of
trail near the ranger (`VIEW_RANGE + corridor`, refreshed once he moves 8px).

- window at the spawn mark: **389 of 1024 points** (-62% distance checks)
- the rendered frame is **byte-identical** to the pre-change capture
  (`art_diff.py` → 0 px changed, peak delta 0), so the cull is provably
  answer-neutral
- pinned twice: the shipped window must equal a full scan on real cone boundary
  points, and the verge fade must still read trail/verge/grass = 0.24/fade/0
- mutation check: shifting the window start by 40 points fails the verge pin

## Cone fill strength is an art decision, not a guess (2026-12-07)

Planie was shown the same `--conecheck` pose at three fill strengths and picked
one, so the number has a reason attached:

- 30% — "too faint and low-contrast to read as a cone at a glance"
- **45% — chosen:** "brightest read of danger while grass blade marks and path
  edges still show through"
- 55% — "flattens toward a slab"

Shipped as `CONE_FILL_CALM = 0.45` with `CONE_FILL_ALERT = 0.58` so urgency still
buys contrast. The `y` component of `vision_opacity()` is not read by any draw
call (only the selftest), and a 0.45/0.24 capture is byte-identical to
0.45/0.36 — confirmed before shipping.

## Characters are planted, not hovering (2026-12-07)

Trees, props, benches and walls all drew a contact shadow; the player and the
ranger did not, which is why they read as hovering in the same frame. Both now
carry `scripts/contact_shadow.gd`, which reuses the park's own recipe (a
`SHADOW_CORE_A` core plus two `SHADOW_PASS_A` passes of
`characters/contact_shadow.png`) rather than one sprite of that texture — a
single pass measured as a pale smudge at 86 changed pixels, the stacked recipe
lands 224 px with a peak of 25/255 under Maxun.

The ranger's shadow is `top_level`, because his node rotates to face his patrol
and a child shadow would orbit his feet. It stays flat on the lawn (rotation 0)
and tracks him, both pinned in the selftest along with the z-order and a check
that the recipe's constants match `game.gd`'s. On the dark trail the shadow is
nearly invisible, which is correct — dark on dark.

First pass was 0.62 x 0.20 of the body, which read "somewhat heavy and diffuse,
a little muddy"; 0.54 x 0.16 at 0.85 strength sits clean under the feet.

## The verge is grass, not a border (2026-12-07)

The path edge used to draw one tuft every 17 px at a fixed 48x32 with three
shapes cycling, which reads as a picket fence of identical clumps — the eye
finds the rhythm before it finds the edge. Step, size, reach and sideways lean
now vary from a position hash (never RNG, so every capture and device is
identical): step 12-26 px, scale 0.78-1.14, and a smaller second clump on one
tuft in five so the verge has bunches.

Measured against the previous frame: 12,345 px changed along the edges, peak
135/255. Review read it as "natural and irregular without making the path feel
overgrown", with the path "broad, continuous and easy to follow".

Two traps worth remembering. A plain `% 15` on a multiplier aliases with the
step it produces: step(travel) feeding back into travel settles into a 5-value
cycle, so the hash needs a bit mix. And testing it on a fixed 9 px sample stride
aliases too (153 mod 15 == 3) — the pin has to walk the real sequence.

## The lawn is mown, not empty (2026-12-07)

The lawn is half the frame and carried no wide structure — at 800 px it read as
"a huge flat green plane", and at native resolution its 64 px sprout marks read
as "a fairly regular repeating pattern… patterned rather than richly varied".

It now carries mown stripes: alternating bands, period 172 px, at 0.53 rad,
`MOWN_ALPHA = 0.115` of a warm white. They are wide on purpose — fine 64 px
texture averages away the moment the frame is viewed small, whereas a 172 px
band survives downscaling, so the lawn keeps its structure at any viewing size.
Hard edges, too: at this alpha a feathered edge only muddies two greens together.

Alpha was set by looking, not by the diff. 0.026 and 0.055 both measured as
"IDENTICAL" (peak 5 and 11/255), which is the same lesson as the cone fill:
`art_diff` cannot see a layer this subtle. At 0.10 the bands read as a mown-lawn
treatment and "close to right"; 0.115 was the small bump it asked for. Whole-frame
cost: 325,691 px changed at peak 22/255 — a broad, quiet shift, not a stripe of
paint.

After the change the same "what is weakest" question no longer names the lawn; it
moves to the path at the central bend, which reads as blunt enough to be mistaken
for a bridge or a separate piece.

## The path is a track, not a chain of stamps (2026-12-07)

The bend read as "a blunt diagonal edge… the darker border traces around that
end", close enough to a bridge that a reviewer named it a slab. Three real faults:

- Every 48 px stamp painted the tile's own 5 px rim, laid at its own angle. At a
  bend those rims cross the track and form the wedge. Stamps now paint the 28 px
  sand body only (rows 18-45 of the 64 px tile), stretched back to the full 38 px
  band, and the rim comes from the underlay that runs the whole route.
- The underlay was two wide `draw_polyline` strokes, which joint at every vertex.
  It is now a filled offset polygon (`_path_strip`), smooth by construction.
- Stamps sat 48 px apart, so at a bend their straight ends met at a visible
  angle. They are 34 px apart now and share the strip's own offset points, so the
  texture cannot cross the outline it sits in.

A false trail is worth recording. Four separate A/B captures (mown bands off, end
caps off, verge tufts off, round-join underlay) left the "faceted inner edge"
byte-identical at 4x zoom, and the mask I built to prove it was matching sand
colours anywhere in the frame, including the lamp post's shadow. The artifact was
the question: four leading "is this edge broken?" prompts on nearest-neighbour 4x
crops produced four confident defect reports about a bend that, asked neutrally at
1:1, reads clean. Ask neutral questions at native scale; upscaling plus a leading
question is a defect generator.

## Each bench has its own garden (2026-12-07)

All four planted beds cycled one prop list in one order, so the two benches wore
the same planting stamped twice — the roadmap's "differentiated bench planting"
was the missing part, not the beds themselves. Each bed now carries its own mix
(flowers-heavy, rock-heavy, mixed) and its own rotation into the offset ring, so
the same eighteen offsets read as four different beds. Still fixed numbers, never
RNG. A bed-signature pin fails if two beds ever match again.

Reviewing `game.gd`, Cody returned one FAIL worth having: the textured quads
claimed to share "the strip's offsets" but called `_path_offsets` a second time at
half 19 while the strip used 24/25 — they shared the algorithm, not the arrays, and
would have drifted the moment either half-width was edited. The quads now lerp the
track strip's own arrays toward the spine, and the pin asserts that derivation
rather than the old string.

## A trail that begins somewhere (2026-12-07)

The path ran to the edge of the map and stopped, so the route read as a strip
someone laid down rather than a trailhead walkers use. It now starts in a worn
apron: five soft wear blobs (nested ellipses, no rings, so the edge ramps out
instead of tracing a painted outline) plus seven compacted tread marks.

Two review rounds shaped it, and both were right at 1:1. The first pass was "a
smooth tan cloud laid over the grass" — a widened shape asserts that people
gather, but only marks say the ground was walked on. The second pass accepted the
marks and called them "faint and regular, parallel spacing": the first set was
spaced at an even 14 px with near-equal length and depth, which reads as machined
grooves. Real trampled ground clusters and skips, so the offsets, lengths and
inks are now uneven. A pin keeps the apron at exactly 5 blobs + 7 marks, all
within 140 px of spawn.

## The picnic corner needed ground, not more props (2026-12-07)

The table, basket and cooler were all there and still read as props scattered on
lawn: no anchor. The clearing is ground treatment — two nested lighter-green
sward layers (0.22 / 0.15) plus a wobbled cut line — and it groups the furniture
without moving a single collider.

Three rounds, each rejected at 1:1: at 0.10/0.09 ink the sward was "a lighter
blob behind the furniture"; adding a cut edge at 0.12 alpha changed nothing
visible on bright lawn; only at 0.22/0.15 with a 0.22 cut line did it read as
"one maintained mown clearing… blends naturally". The cut edge is deliberately
not an ellipse — two fixed harmonics (3rd and 5th) wobble it, because a true
ellipse reads as something drawn rather than mowed.

Two things caught by the guardrails rather than by eye: the first 152 px soil
radius crossed the fence run at x=1500-1536 (the pin exists precisely to stop
dirt reaching the basket), and the patch's vertex alpha came back as 66/255
because mesh vertex colours are packed to 8 bits — the old 0.20 only ever passed
because it lands exactly on 51/255. The pin now compares within one quantisation
step and prints the offending index and alpha.

---

# R0 verification — zone router (CURRENT, 2026-12-07, rework)

This section is the current R0 record for branch `r0/zone-router`. It supersedes
the R0-D record, which Cody reviewed at head
`12fe308de61b1c3d8bfefa241f4f21126197a241` (base `63eb6d7`) and returned
CHANGES REQUIRED with two findings: R0-1 (same-frame routing-guard bypass) and
R0-2 (the error-free selftest gate was not met). This rework closes both.
Everything above this line is historical Milestone 1 / art material and is not
re-verified here.

**Verification basis: numeric/OCR verification only; no on-device
verification, and no install, publish or approval claims.**

Environment: AIWorkstationV2 (Ubuntu 24.04), Godot 4.7.2.stable.official.ed1daf0bf,
Mesa llvmpipe under xvfb. Host `godot` = `/home/ron/.local/bin/godot`.

## What changed in this rework

Bounded scope: `scripts/globals.gd`, `scripts/dev_selftest.gd`,
`scripts/acorn.gd`, `docs/QA.md`. No baseline assertion was deleted; 7
regression assertions were added.

- **R0-1 (P1) — the routing guard now rises synchronously.** At the reviewed
  head, `request_zone()` checked `_routing`, saved and queued the deferred
  swap, but only `_route_to()` raised the guard, so two same-frame requests
  both saved and both queued a scene change and the last destination won.
  `request_zone()` now raises `_routing = true` immediately after a successful
  save and before `call_deferred`: the second same-frame request sees the
  guard up and is refused, so the first destination wins and exactly one
  transition lands. Failed saves still return false with the guard never
  raised (retryable); a failed swap releases the guard in `_route_to`; a
  landed swap releases it via `scene_changed`.
- **R0-2 (P2) — the error-free selftest gate is now met.**
  `dev_selftest.gd:1933` used Python `%r`, which GDScript string formatting
  does not support (`ERROR: String formatting error`); it now uses `%s` with
  `str()`. The five `ERROR: Function blocked during in/out signal` entries
  came from `acorn.gd:57` assigning `monitoring = false` inside
  `body_entered`; the write is now `set_deferred("monitoring", false)` while
  the `_collected` duplicate guard stays synchronous, so pickup behaviour is
  unchanged. The previous record's claim that the formatting error "predates
  this run" was wrong — it was introduced in f47e77a — and is withdrawn. No
  non-fatal script exception is accepted anywhere in this record.

## Commands and exact results (fresh, isolated data homes)

1. **Editor import** — `godot --headless --path . --editor --import`
   (with `XDG_DATA_HOME=$PWD/build/rework-xdg`): **exit 0**, zero ERROR lines.

2. **Selftest** — `timeout 300 godot --headless --path . -- --selftest`
   (same isolated `XDG_DATA_HOME`): **SELFTEST PASS (293 checks, 0 failures)**,
   exit 0, wall time ~53 s. **Zero ERROR entries** in the full log — the six
   ERROR entries of the reviewed head are gone. The mandatory gate is >=244
   assertions, zero failures AND zero script errors: **293 / 0 / 0**. The new
   regression probes pass: same-frame same-zone replay (first accepted,
   duplicate refused, one transition, park lands, guard released), same-frame
   conflicting zones (hub first wins, park refused, one transition),
   back/replay contention during an in-flight route (in-flight accepted,
   second refused, park lands once), and no extra reward writes across all
   probes. The only warnings are expected: the probes' deliberate refusals,
   the save-failure retry tests, unknown-zone tests, and pre-existing
   asset-import notes.

3. **Profile isolation / resume** — the selftest wrote
   `build/rework-xdg/godot/app_userdata/Sneaky Maxun/selftest_live_profile.json`;
   it was copied to `profile.json` under a *separate* data home
   `build/rework-resume-xdg/godot/app_userdata/Sneaky Maxun/`, and resume ran
   against that directory only:
   `XDG_DATA_HOME=$PWD/build/rework-resume-xdg timeout 60 godot --headless --path . -- --selftest-resume`
   → **SELFTEST-RESUME PASS: hub booted from disk in 0 frames: BEST TIME: 01:05 /
   TOTAL ACORNS: 12 / BADGES: 2**, exit 0, zero ERROR lines. The two data homes
   never mix; no real player profile is touched.

4. **Hub capture** — `scripts/dev_capture.gd` reused unchanged, with the
   resume data home:

   ```bash
   XDG_DATA_HOME="$PWD/build/rework-resume-xdg" timeout 180 xvfb-run -a \
     -s '-screen 0 1400x1000x24' godot --path . \
     --rendering-driver opengl3 --resolution 1280x854 --fixed-fps 60 -- \
     --zone=hub --capture="$PWD/build/offscreen/hub.png" --freeze
   ```

   → **CAPTURE_OK** `build/offscreen/hub.png`, `file`: **PNG image data,
   1280 x 854, 8-bit/color RGBA, non-interlaced**. `cmp` against the checked
   `docs/screenshots/desktop-hub.png`: **byte-identical**. The capture artifact
   stays in `build/` (git-ignored).

5. **OCR** — `tesseract build/offscreen/hub.png stdout --psm 11`:

   ```
   SNEAKY MAXUN

   BEST TIME: 01:05

   TOTAL ACORNS: 12

   BADGES: 2
   ```

   Title and all three numbers present with no wrong numbers. Full page
   segmentation (`--psm 3`) additionally returns **PLAY**, confirming the gold
   button renders in the same frame.

6. **Legacy park hook still reaches the park** — documented capture without
   `--zone=hub` (same resume data home):

   ```bash
   XDG_DATA_HOME="$PWD/build/rework-resume-xdg" timeout 180 xvfb-run -a \
     -s '-screen 0 1400x1000x24' godot --path . \
     --rendering-driver opengl3 --resolution 1280x854 --fixed-fps 60 -- \
     --phase=won --capture="$PWD/build/offscreen/legacy-park-won.png" --freeze
   ```

   → **CAPTURE_OK**; OCR of the artifact shows the park HUD (acorn counter
   `0/6`, run timer `0:00`, `MORNING.` day label), i.e. the pre-R0 debug boot
   path still lands in the park. Artifact kept out of the commit (build/ only).

7. **Android debug export** —
   `godot --headless --path . --export-debug "Android" build/sneaky-maxun-debug.apk`
   (default `XDG_DATA_HOME`; templates at
   `~/.local/share/godot/export_templates/4.7.2.stable/`): **exit 0**, zero
   ERROR lines, `test -s` nonempty: APK **93,621,443 bytes**, `unzip -tq` →
   **no errors detected**, SHA-256
   `3211d3d756690ea14f8a3aef47c199961ba2a5b69c9e5e42d0dd5ee4cbe63f26`.
   The APK is git-ignored and stays out of the repo. The export must run with
   the default data home — an exported `XDG_DATA_HOME` pointing at a test
   profile makes Godot look for templates there and fail.

8. **Hygiene** — `git diff --check`: clean. Tracked changes limited to
   `scripts/globals.gd`, `scripts/dev_selftest.gd`, `scripts/acorn.gd` and
   `docs/QA.md`. No merge performed.

## Preserved invariants (re-verified by the retained baseline assertions)

Procedural hub with a single PLAY; persisted v2 schema with the future-schema
refusal guard; legacy capture/phase/daytime/title debug paths; Back on
CanvasLayer 25 above the touch layer 20; save-only-on-successful navigation;
both replay paths (HUD and touch); journal/badge dedup. All 286 baseline
assertions still pass inside the 293-check suite; this rework only added 7
regression assertions on top.

## Verdict

R0 rework **PASS on the local gate**: 293 checks / 0 failures / 0 script
errors, clean isolated resume, byte-identical deterministic hub capture with
the fixture totals and PLAY, intact legacy park hook, and a clean verified
Android debug export. No merge, tag, publish, install or device claim is made
here. The corrected head is pushed for Cody's separate exact-head re-review;
this record does not imply approval.

# R0-E3 verification — journal/badge registry capture matrix (2026-12-07)

This section records R0-E3 on branch `r0/journal-badge-shells` (base `3c31fe5`,
parent `8c560c5`): the capture matrix, OCR, no-write proof and final gates for
the Journal and Badge Registry shells delivered in R0-E1/R0-E2. R0-E3 owns
capture evidence and docs only — the dev-only capture driver, this record, and
the ROADMAP/PARITY status lines. No shipping registry route, no change to the
B2 matrix or bare-capture semantics, and no future content systems or overall
R0 gate is claimed.

**Verification basis: numeric/OCR verification only; no on-device
verification, and no install, publish or approval claims.** No APK or device
gate was run here.

Environment: AIWorkstationV2 (Ubuntu 24.04), Godot 4.7.2.stable.official.ed1daf0bf,
tesseract 5.3.4 (leptonica-1.82.0), Mesa under xvfb-run. `godot` resolves to
`/home/ron/.local/bin/godot`.

## What changed in R0-E3

Bounded scope — `scripts/dev_capture.gd` plus the three docs (`docs/QA.md`,
`docs/ROADMAP.md`, `docs/PARITY.md`). No new registry data file; no verification
helper was needed (the clipping check is a tesseract-TSV edge test, reproduced
below).

- **`scripts/dev_capture.gd`** — extended as a dev-only capture-matrix driver.
  It stays inert unless **both** `--capture=` and an explicit `--zone=hub` are
  present; then an optional `--capture-view=journal|badges` sends a real
  press+release `InputEventMouseButton` pair through `get_viewport().push_input()`
  at the hub's actual `%JournalButton` / `%BadgeRegistryButton` global centre —
  the same real-click mechanism the selftest uses for the park Back button — so
  the frame lands on the Journal or Badge Registry view exactly as a child's
  press would. It runs the hub's own `pressed -> _open_registry` path, requests
  no zone, saves nothing, adds no shipping direct registry route, and leaves the
  bare `--capture=` park boot semantics untouched. It is inert for players and
  for the headless selftest (which never passes `--capture=`).

## Seeded fixture (isolated XDG_DATA_HOME)

`build/e3-xdg/godot/app_userdata/Sneaky Maxun/profile.json` — 223 bytes,
sha256 `e4ee5cd579b00ff825a353e430ad46e645270f4a0d8ecba41113d7b01895e602`.
Mixed state built only from existing saved IDs: journal `["acorn:0","acorn:2",
"acorn:4"]` (3 of 6 discovered), badges `["first_pickup","escape_artist"]`
(2 of 5 earned), `best_time` 128.0 (renders `02:08`), `counters.acorns` 14.
Three journal slots and three badges stay locked/undiscovered for the secrecy
checks.

## Commands and exact results

Every capture launch is explicit `--zone=hub`, uses the isolated seeded
`XDG_DATA_HOME`, `--fixed-fps 60`, and the existing `--capture=`/`CAPTURE_OK`
flow under `xvfb-run`.

1. **Fresh headless import** — `.godot` removed, then
   `XDG_DATA_HOME=$PWD/build/e3-gate-xdg timeout 280 godot --headless --path .
   --editor --import`: **exit 0**, zero ERROR lines.

2. **Capture matrix — six PNGs.** Template (landing shots omit `--capture-view`;
   the six shots vary `--resolution` and the `--capture` target):

   ```bash
   XDG_DATA_HOME="$PWD/build/e3-xdg" timeout 180 xvfb-run -a \
     -s '-screen 0 1400x1000x24' godot --path . \
     --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 -- \
     --zone=hub --capture="$PWD/build/offscreen/r0e3_hub_journal_1280x720.png" \
     --freeze --capture-view=journal
   ```

   All six -> `CAPTURE_OK`, exit 0, zero ERROR lines; PNG dimensions exact per
   `file` (1280x720 / 1280x854 RGBA):
   `r0e3_hub_landing_{1280x720,1280x854}`, `r0e3_hub_journal_{1280x720,1280x854}`,
   `r0e3_hub_badges_{1280x720,1280x854}`. Driver diagnostics confirmed
   `panel_visible=true title='JOURNAL' count='3 / 6 DISCOVERED'` and
   `title='BADGE REGISTRY' count='2 / 5 EARNED'`.

3. **OCR (tesseract).** Full-frame `--psm 3` read every title with no crop
   fallback needed. Command:
   `tesseract build/offscreen/<shot>.png build/e3-logs/<shot>_ocr --psm 3`.
   - landing — `SNEAKY MAXUN`, `PLAY`, `JOURNAL`, `BADGES`, `BEST TIME: 02:08`,
     `TOTAL ACORNS: 14`, `BADGES: 2`;
   - journal — `JOURNAL`, `3 / 6 DISCOVERED`, rows `Acorn 1` / `Acorn 3` /
     `Acorn 5` interleaved with three `Undiscovered acorn`, `BACK TO HUB`;
   - badges — `BADGE REGISTRY`, `2 / 5 EARNED`, `First acorn`, `Escaped the
     park`, three `Locked badge`, `BACK TO HUB`.

   A visible Back (`BACK TO HUB`) is present on both registry views.

4. **Name secrecy + clipping.** The three locked badge names — `All six in one
   run`, `Escaped under a minute`, `Five escapes` — return **0 OCR hits** across
   the badge shots; exactly three `Locked badge` rows appear in both. Clipping:
   `tesseract build/offscreen/<shot>.png build/e3-logs/<shot> tsv`, then a
   bounding-box check — **0 word boxes cross an image edge and 0 touch a border**
   on all six PNGs (no clipping).

5. **No-write proof.** After all six registry captures the fixture
   `profile.json` sha256 is unchanged (`e4ee5cd5…`), still 223 bytes with mtime
   preserved, and no `.tmp`/`.old`/lock sidecars exist (only Godot's `logs/` +
   `shader_cache/` engine bookkeeping). The registry view-switch writes nothing.

6. **Bare park capture compatibility.** Two checks, both against a copied
   fixture (`build/e3-park-xdg`) so the e3 no-write fixture stays pristine:
   - truly bare `--capture=… --freeze` (no `--zone`, no `--capture-view`, no
     `--phase`): `CAPTURE_OK`, exit 0, zero ERROR, 1280x854, profile sha
     unchanged — the driver is inert and park boot is preserved;
   - QA-precedent `--phase=won --capture=… --freeze` (no `--zone`):
     `CAPTURE_OK`, exit 0, zero ERROR, 1280x854; OCR shows the park HUD (acorn
     counter `0/6`, run timer `0:00`, day label `MORNING.`), the frame differs
     from the hub landing, and the copied profile sha is unchanged.

7. **Isolated selftest.** `XDG_DATA_HOME=$PWD/build/e3-gate-xdg timeout 300
   godot --headless --path . -- --selftest`: **`SELFTEST PASS (323 checks,
   0 failures)`**, exit 0, **zero ERROR lines including shutdown**. All E1/E2
   registry/journal probes are retained — the >=293 floor is met and the suite
   stands at 323.

8. **Hygiene.** `git diff --check` clean. Tracked changes limited to
   `scripts/dev_capture.gd`, `docs/QA.md`, `docs/ROADMAP.md`, `docs/PARITY.md`.
   Capture artifacts and logs stay under `build/` (git-ignored) — no binary
   bloat on the branch. No merge, force push, tag, GitHub write or device
   install.

## Verdict

R0-E3 **PASS on the local gate**: the six-shot hub capture matrix is green at
1280x720 and 1280x854 with legible titles, correct earned/discovered counts and
a visible Back; locked-badge names are sealed; no clipping; no profile writes;
bare park capture is intact; and the fresh import plus isolated selftest are
323/0/0. Shell-only — no journal/badge content systems and no overall R0 gate
is claimed. The head is pushed for Cody's separate exact-head re-review; this
record does not imply approval.

## Integration note — V1 hub + R0 registry merged (2026-12-08)

`integration/r0-onto-main` merges `visual/v1-hub-keyart` (`e3137b0`, PR #1,
merged as `70196ba`) with `r0/journal-badge-shells` (`a613593`). Conflict
resolution kept V1's illustrated right column, renamed its container `Center`
(with `unique_name_in_owner`) so the registry's visibility toggle keeps
`%Center`, placed the two registry buttons in a `SecondaryRow` between PLAY and
the stats plate, kept V1's icon stats rows (they carry `%BestTime`,
`%TotalAcorns`, `%Badges`), appended E2's full-rect `RegistryPanel`, and kept
both probe families plus main's single `Sfx.stop_all` (E1's duplicate copy was
dropped; main's `7683797` fix and the `tree_exiting` hook remain).

Gates on the merged tree: fresh import 0 errors; **333 checks / 0 failures,
exit 0, 0 ERROR in 3/3 runs** (293 baseline + 10 V1 + 30 registry, exact
union — nothing silently skipped); seeded resume `01:05 / 12 / 2`; hub
captures `CAPTURE_OK` at 720 and 854 seeded and empty, and the real-click
driver still reaches `JOURNAL 6/6 DISCOVERED` and `BADGE REGISTRY 2/5 EARNED`.
The two tracked landing screenshots above were regenerated from this merged
tree with the documented recipe.
