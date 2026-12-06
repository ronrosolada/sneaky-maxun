# QA — Milestone 1 (vertical slice)

Date: 2026-12-06
Engine: Godot 4.7.2.stable.official.ed1daf0bf
Host: AIWorkstationV2 (Ubuntu 24.04)

## Automated gameplay checks

Command:

```bash
godot --headless --path . -- --selftest
```

Result: **PASS — 11 checks, 0 failures.**

Covered: player spawn and group membership, two rangers, six acorns, acorn pickup count, gate arming at 6/6, escape phase, bush cover true inside a bush, open ground not cover, detection fills to caught, respawn position, alert cleared after respawn.

## Original art pass

The park itself is dressed from the same pack: `fence_h.png` and `fence_v.png` replace the procedural rail rectangles, `park_sign.png` marks the spawn clearing, and benches, lamp posts, a picnic table with radio, basket and cooler, plus rock, stump and log break up the lawn. `grass_02.png` and `grass_03.png` are scattered as 64 px tile variants to break the repeating base grass. All static props are drawn before trees and bushes, so vegetation layers over them naturally; they are decorative and do not add collision.



- All 57 pilot PNGs live under `assets/pilot/`; loading is centralised in `scripts/art.gd`.
- Maxun, both rangers, acorns, bushes, trees, gate, joystick and SNEAK button now use the original vector-art pack.
- Title card (`scripts/title_screen.gd`) uses the park key art, a bold system font, an outlined subtitle and a bordered **TAP TO START** pill. It pauses the world and unfreezes on tap/key.
- Acorns were rescaled to sit believably against the 107×125 px player content.
- HUD detection track uses the same rounded-pill language as the other HUD panels.
- SNEAK caption sits on the button's lower rim; holding SNEAK adds a bright green outer ring.
- Desktop captures: `docs/screenshots/desktop-title.png`, `desktop-spawn.png`, `desktop-picnic.png`, `desktop-sign.png`, `desktop-ranger.png`.

## Desktop render

Captured with `xvfb-run` at 1280×720:

- `docs/screenshots/desktop-title.png` — title card, subtitle and CTA fully inside frame.
- `docs/screenshots/desktop-spawn.png` — player centred, HUD and touch controls legible, dressed fence and park sign visible.
- `docs/screenshots/desktop-picnic.png` — picnic table, radio, basket, cooler and lamp post grounded in the north-east corner.
- `docs/screenshots/desktop-sign.png` — park sign, bench and lamp post near the spawn clearing.
- `docs/screenshots/desktop-ranger.png` — ranger cone visible, player distinct.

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
