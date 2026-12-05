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

## Desktop render

Captured with `xvfb-run` at 1280×720:

- `docs/screenshots/desktop-spawn.png` — player centred, HUD and touch controls legible.
- `docs/screenshots/desktop-ranger.png` — ranger cone visible, player distinct.

## Android emulator

Device: `emulator-5556`, Android API 35, 3048×2032 landscape, ANGLE/Mesa (llvmpipe) GLES 3.1.

- Debug APK installed and launched through the launcher activity.
- Godot viewport reported `1280 × 853` (canvas_items / expand); touch coordinates map correctly.
- Physical SNEAK tap (2788, 1751) reached the control at logical (1170.8, 735.0); button within hit radius.
- Held joystick right for 2.2 s: scene translated, player remained framed by the camera; stop returned to idle.
- Held SNEAK for 6 s: button turned green, HUD status read **SNEAKING**; release returned to idle.
- No script errors in logcat. Only a benign first-run “Failed to load cached shader, recompiling” warning.
- Screenshot: `docs/screenshots/android-sneak.png`.

## APK facts

- Package: `com.ron.sneakymaxun`
- Label: `Sneaky Maxun`
- versionCode 1 / versionName 1.0
- minSdk 24, targetSdk 36, landscape
- ABIs: arm64-v8a, armeabi-v7a, x86_64
- No Android permissions declared (offline)
- Size: 83 MB (debug, three ABIs, Godot template)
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