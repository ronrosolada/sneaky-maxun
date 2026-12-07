# Sneaky Maxun

A top-down stealth-adventure for **Android**, inspired by the *Sneaky Sasquatch* formula: a lovable forest creature sneaks around a park, steals snacks, hides in bushes and outwits the rangers.

This is an original game. No art, code, audio, level data or characters are copied from *Sneaky Sasquatch*. The reference is the genre and the fantasy: sneak, scavenge, explore, get away with it. Not affiliated with or endorsed by Apple or RAC7.

![Sneaky Maxun title screen on Android](docs/screenshots/android-title.png)

![Sneaky Maxun gameplay on Android](docs/screenshots/android-game.png)

## Playable today (vertical slice)

- Original vector-art park with Maxun, two rangers, acorn props, dressed fences, park furniture, UI and a title screen.
- Maxun walks and can **hold-to-sneak** (slower, narrower guard vision cone, hides in bushes).
- Two patrolling rangers with vision cones and a shared **DETECTION** meter.
- Six acorns to collect; collecting all six opens the **EXIT gate** at the top-right.
- Getting spotted sends Maxun back to the start; the run is timed and can be replayed.
- Touch controls (virtual stick + SNEAK) for Android; keyboard fallback for desktop.

## Run on Linux (desktop)

```bash
cd ~/projects/sneaky-maxun
godot --path .
```

Controls: click/tap the title card or press any key to start; **WASD / arrows** move, **Shift** sneak, **R** restart after escaping.

## Automated checks

```bash
godot --headless --path . -- --selftest
```

The self-test exercises spawn, guard count, acorn placement, bush cover, all six pickups, the escape gate, detection → caught, and respawn. Expected last line:

```
SELFTEST PASS  (172 checks, 0 failures)
```

## Build the Android APK (debug)

```bash
./scripts/build_android.sh
```

Output: `build/sneaky-maxun.apk` (arm64-v8a, armeabi-v7a and x86_64 for emulators).

The build first checks that the committed sprites still match the committed
generator source (`tools/check_art_fresh.py`). If park art was changed, regenerate
it and commit both halves:

```bash
cd assets/source && python3 -B build.py
```

Install on a connected device or emulator:

```bash
~/android-sdk/platform-tools/adb install -r build/sneaky-maxun.apk
~/android-sdk/platform-tools/adb shell am start \
  -a android.intent.action.MAIN \
  -c android.intent.category.LAUNCHER \
  -p com.ron.sneakymaxun
```

> The debug build is signed with the Godot debug keystore. A release keystore and AAB pipeline come with the store-ready milestone. The debug APK is ~88 MB because it carries three ABIs (arm64-v8a, armeabi-v7a, x86_64); the release target is arm64-only and under 30 MB.

## Project layout

```
scenes/main.tscn        entry scene (one Node2D running game.gd)
scripts/game.gd         world construction, rules, camera
scripts/title_screen.gd title card, tap-to-start
scripts/art.gd          asset paths, atlases, directional frames
scripts/player.gd       movement, sneak, bush concealment
scripts/guard.gd        patrol, vision cone, detection
scripts/acorn.gd        pickup
scripts/hud.gd          objective, timer, detection meter, messages
scripts/touch_controls.gd   Android virtual stick + SNEAK button
scripts/dev_selftest.gd headless gameplay checks (--selftest)
scripts/dev_capture.gd  headless screenshot helper (--capture=path)
assets/pilot/           original characters, environment, props, UI, key art
docs/ART_DIRECTION.md   visual language and asset rules
docs/GAME_DESIGN.md     concept, systems and roadmap
docs/QA.md              milestone 1 test evidence
docs/screenshots/       desktop and Android captures
```

## Status

**Milestone 1 (vertical slice) is built and verified.** Self-test 11/11 passes; the debug APK renders on an Android API 35 emulator; title tap-to-start and held SNEAK were exercised on the final build, joystick movement on the preceding build; title and gameplay frames were reviewed. The original art pass (characters, environment, UI, key art) is integrated. Details in `docs/QA.md`; screenshots in `docs/screenshots/`.

Current hardening: the headless suite now passes 172 checks, including animation atlas bounds, live stance transitions, result-state stealth cleanup, HUD spacing, and guard-overlay contracts. Tablet QA has verified held/released SNEAK feedback plus caught and escape-ready text layouts. Those device observations are separate from the automated checks; source-contract tests do not prove rendered pixels.

The visual pass is not yet accepted as complete. Differentiated bench planting has shipped (each bed now carries its own mix and rotation), as has the worn trailhead verge (soft wear blobs plus varied tread marks under the path start), and the picnic corner now has its mown clearing (nested sward layers, a wobbled cut edge, and a stronger soil patch that stays clear of the fence). Larger maps, food stealing, disguises, and quests remain roadmap work, not delivered features. See `docs/GAME_DESIGN.md`.