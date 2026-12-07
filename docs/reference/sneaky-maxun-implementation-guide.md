# Sneaky Maxun — Sandbox Progression Implementation Guide

> **For Irene:** Proposed architectural handoff, not an approved change or an instruction to build every milestone at once. Once the design is approved, use `superpowers:subagent-driven-development` or `superpowers:executing-plans` on one milestone at a time. Start with P0–P2; everything later depends on real touch playtests.

**Goal:** Turn a good 60–90-second stealth run into a park where Maxun has short, forgiving adventures, earns things that change what can be done, and keeps worthwhile progress across sessions.

**Architecture:** Preserve the existing Time Trial as a baseline. Add a campaign shell with a versioned, transaction-based progression model, small hand-authored zones and data-driven jobs; share the current movement, detection, art and touch controls. Milestones below are independently shippable cuts, not a mandate to build a general-purpose engine.

**Tech stack:** Existing Godot 4.7.2, GDScript, 2D/GL Compatibility, Android landscape, existing original asset pipeline and prebuilt Android template. **Spec/reference:** [Sneaky Sasquatch research](sneaky-sasquatch-gameplay-research.md), plus live `docs/GAME_DESIGN.md` in the Maxun checkout. Feature details and balance values below are proposals for Maxun, not observed in the Apple game.

## 1. Baseline and constraints

- Checkout observed: `~/projects/sneaky-maxun`, `main` at `21a574d`, clean on final verification. `godot --headless --path . -- --selftest` passed **28 checks, 0 failures**. README and early QA record 11 from an older build; use live output.
- `scenes/main.tscn` runs `scripts/game.gd` (procedural world, spawns, alert decay/caught/respawn, gate result, title/HUD). `game.gd::_ready()` calls `Globals.reset()` and a Time Trial replay reloads the scene. That makes `Globals` unsuitable for durable campaign progress. Preserve the current pickup/gate flow and keep the Time Trial isolated from campaign rewards.
- `scripts/player.gd` owns movement/concealment; `scripts/guard.gd` owns sight, patrol and pursuit. Guard drawing and detection already share `drawn_half_angle()`; preserve that honesty. `scripts/touch_controls.gd::_gui_input()` currently treats a touch in neither the joystick nor SNEAK zone as `touch_interact`; `game.gd::_process()` consumes/clears it. Replace blanket campaign interaction with an explicit, separately owned action button; preserve trial tap-to-replay. `scripts/hud.gd` already converts safe-area inset into HUD space; reuse the mapping rather than applying raw display pixels.
- No combat, real-money purchases, ads, account dependency, game-data extraction or network permissions for the proposed offline campaign. No changes to signing or Play Games until separately approved. New assets conform to `assets/manifest.json`, `assets/source/` and `docs/ASSET_LICENSES.md`; use originals only. Keep the under-30-MB arm64 release size as the repo’s target, not a verified outcome. Require actual-device proof before claiming 60 FPS.
- Preserve `com.ron.sneakymaxun`, title-to-trial compatibility, controller-independent keyboard fallback, landscape, suspend/resume and safe inset behavior. Build and verify on a real Android device before declaring a milestone finished.

### Scope options

| Option | Benefit | Cost | Decision |
|---|---|---|---|
| More timed levels only | Fast extension | Still no durable reason to return; does not capture the reference's best loop | Keep as Time Trial, not the campaign design |
| Small hub + connected destinations + reusable jobs | Natural fit for the existing slice; validates rewards and access early | A save seam and clear state ownership are needed | **Recommend** |
| Full world simulation / parity | Many activities | Vehicles, economies, schedules and persistency multiply risks before touch loop is proven | Not approved; avoid parity roadmap |

## 2. Original progression design: Lantern Night

The park is preparing a lantern festival. Maxun helps different park regulars by recovering supplies, fixing trail markers and opening a quiet wildlife route. The park crew learns to trust Maxun’s help; there is no election, corporate spy plot, polluted lake, kidnapping or combat finale. Proposed districts use new layouts built around Maxun’s existing picnic corner and concealment, not traced geometry. Names below are working names for original content.

| Release | Where and objective | Required path | Reward and optional loop |
|---|---|---|---|
| P0–P1 foundation | Trailhead / existing Time Trial preserved | Mode select, persistent campaign slot, safe interactions; no new story dependency | Existing six-acorn run remains playable independently |
| P2 **The Picnic Mix-Up** | Trailhead → original picnic clearing → trail steward → lake boardwalk | Recover one marked food parcel from either of two signposted baskets; deliver it to steward | **4 tokens + boardwalk access**; a snack at the steward teaches preparation, while one repeat litter-return route pays **2** per outing |
| P3 **Mark the Safe Route** | Boardwalk and small lakeside lookout | Complete any **two of three** contributions: return a tagged lost item, catch and release a pond fish, or recover practice balls along a patrol route. Contribution choice demonstrates different skills; no minigame mastery. | **Trail Helper badge** opens steward-only marked lanes; tokens can buy optional comfort/convenience, never core access |
| P4 **Light the Lookout** | Lookout trail at daylight/dusk and closing festival | Practice a clearly telegraphed sweep, then restore three lantern markers or use the assisted path. Two practice jobs teach the same moves used in the finale. The day clock is introduced only after the player can see what it does. | Lantern event, visible world change, **Lookout Bench** shortcut after discovery, continued free roam and journal badge |
| P5 optional mastery | Reused zones and at most one new micro-zone per pack | Wildlife spotting, more catch-and-release records, route mastery, community jobs and cosmetic sets. Each track has a finite counter and journal affordance. | Choices about which hobby to pursue. Useful sidegrades and ornamentation, not obligatory XP grind. |

### Designs to preserve the appeal without the friction

- **Risk and recovery:** route reading, concealment and timing still matter. Catch returns to the same zone checkpoint, clears transient detection and leaves this slice’s durable repeatable pickups intact. If a later job adds a clearly labeled perfect-run bonus, a catch may forfeit that bonus only. Never take tokens, gear, story parcel, finished objectives or unlocks. Do not double-apply a catch if the player crosses a portal in the same frame; catch wins until a valid transition is committed. Two catches on an objective may surface a quiet-route hint; optional assist is always available before that.
- **Clothes and permissions:** expose one job credential only when there are two meaningful contexts to contrast. Trail Helper badge lets Maxun use the marked staff lane during daylight; it does not authorize a closed enclosure, override a witnessed restricted action or reduce visibility in every context. Later a rain cape can unlock a comfort or wet-trail affordance, not become a universal invisibility item. Draw the same allowed/blocked state you enforce.
- **Food without nagging:** P2 food parcel is a protected quest item; snack is distinct. Snacks are optional, not survival tax. No hunger depletion or starvation. If snack help is included, it grants one next-attempt grace bonus (+1 s after respawn) and is spent only when that bonus is used, not during a load/menu. Balance optional assistance separately from story rewards.
- **Clock without busywork:** P2 uses fixed daylight. P4 starts with explicit `DAYLIGHT` and `DUSK` state, switched at a safe sign by player choice; only introduce continuously ticking time if real playtests show value. No schedules based on wall-clock time, no reset because the app was backgrounded and no pressure to wait for the story. A locked sign states the place and action that will solve it.
- **Currency**: integer Park Tokens, nonnegative, cap `9999`; grant actual clamped delta (show the cap, never promise an excess award). One-shot story awards use unique claim IDs. Optional repeat payout keyed to outing ID; next outing begins only via explicit “Start another outing” at the home sign after a successful previous return, not by rebooting. One initial convenience purchase at P3 (e.g., 6 tokens for a bench ornament); no story-required purchase. Preserve the original Time Trial timer/score outside the wallet.
- **Goals and rewards:** show one main objective and one optional prompt at most. Show progress in words plus icon, not only color. Every required turning point grants changed access, functionality or a world reaction. Badge journal unlocks at the first badge, no account. Let player mark a single journal goal and remove the marker when complete.
- **Transfer matrix:** take tool/access gating as boards, roles and gates rather than keycards everywhere; timed events as optional dusk scenes; job ranks as useful earned permission rather than four ladders at launch; encyclopedias as a small journal; businesses as optional park stewardship later. Defer city simulation, cars, medical roleplay, farming economy, competitive multiplayer, port heists, daily streaks and licensed crossovers indefinitely. Consider farm plots, transport or heavier simulation only after two packs show a repeatable content pipeline and steady framing/performance on tablet.

## 3. Architecture and contracts

### State ownership

| Owner | Persists? | Responsibility |
|---|---|---|
| Existing `Globals` | No | Trial state and current movement/sneak/HUD values. Do not move campaign wallet into this autoload. Mode entry clears residual touch, alert, phase and time. |
| Campaign shell | Node lifetime | Active slot, scene transition state and checkpoint selection. Owns one player, one camera rig and one HUD; zones unload and load under `ZoneHost`. It provides `is_in_bush(pos: Vector2) -> bool` or injects a cover query when reusing the player. |
| Progression store | Yes | Versioned progression data. Only accepts validated commands; writes a complete candidate revision before publishing to UI/world. Never mutated directly by pickups or UI. |
| Zone scenes | Local | Markers, props, zone ID, portal markers, guard patrols, static collisions, cover. Guards and sensors operate only in the active zone. Preserve trial `game.gd` as entry/oracle until sharing pays for itself. |
| Interactions | Local | Select in-range target, gate input/context, submit command, display result. Cannot grant tokens or unlock anything itself. |

### Proposed files and interfaces

| Cut | Add | Modify / keep stable |
|---|---|---|
| P0 | `scripts/campaign/campaign_profile.gd`, `campaign_store.gd`, `campaign_rules.gd`, `tests/campaign/test_campaign_state.gd` | No trial gameplay change. Scope imports under `scripts/campaign/`. |
| P1 | `scenes/campaign/campaign.tscn`, `scripts/campaign/campaign.gd`, `interaction_controller.gd`, `interactable.gd`, `scenes/campaign/zones/trailhead.tscn`, `tests/campaign/test_campaign_integration.gd` | `scripts/title_screen.gd`, `scripts/game.gd` for mode selection/return; `scripts/player.gd`, `guard.gd`, `touch_controls.gd`, `hud.gd` only at tested seams; preserve `scripts/dev_selftest.gd`. Keep main as default app entry. Headless campaign fixtures should load directly. |
| P2 | `scenes/campaign/zones/picnic_clearing.tscn`, `lake_boardwalk.tscn`, `scripts/campaign/content/picnic.gd`, `tests/campaign/test_picnic_arc.gd` | Extend store/rules, HUD contextual prompt, original asset manifest if new assets needed. |
| P3 | `scenes/campaign/zones/lookout.tscn`, `scripts/campaign/content/trail_jobs.gd`, `scripts/campaign/journal.gd`, `tests/campaign/test_trail_jobs.gd` | Add role/quest/rules definitions, prompts and journal. |
| P4 | `scripts/campaign/time_of_day.gd`, `scripts/campaign/content/lantern_night.gd`, `tests/campaign/test_lantern_night.gd` | Add lantern and sweep variants to existing routes; reuse current vision logic. Update `docs/GAME_DESIGN.md`, `docs/QA.md`, `README.md`. |
| P5 | `scripts/campaign/content/field_journal.gd`, `tests/campaign/test_field_journal.gd` | Layer one optional track at a time. No network dependency. |

### Contract details

- **`CampaignRules.apply(profile: Dictionary, command: Dictionary) -> Dictionary`**: pure reducer; return `{ok: bool, reason: String, next: Dictionary}`. On rejection or repeat of an already processed one-off command, `next` stays unchanged and no revision advances. Rule checks are authoritative even if the HUD still has a stale prompt. Live command IDs derive from stable source IDs and state, not current milliseconds. Content definitions use stable snake-case IDs (`picnic_parcel`, `trail_helper`, `boardwalk`); localization keys, sprites and node names are not IDs.
- **`CampaignStore.submit(command: Dictionary) -> Dictionary`**: validate command against current profile, obtain candidate `next`, verify and commit, then update memory and emit `profile_changed(revision: int)` exactly once on success. Return `{ok, reason, revision}`; render inventory/toasts/gates **after** this result. Configuration errors, write errors and missing IDs reject without consuming pick-ups or mutating wallet. Dispatch stays synchronous until profiling justifies asynchronous writes.
- **Profile v1:** `{schema_version: 1, revision: 0, outing_id: 1, zone_id: "trailhead", checkpoint_id: "home", tokens: 0, inventory: {}, quest_states: {"picnic": "available"}, claims: {}, unlocks: {"trailhead": true}, journal: {}, settings: {"sneak_toggle": false, "reduced_motion": false}}`. All IDs referenced by resume state must resolve; fallback to `trailhead/home` for missing location while retaining sound progress. Use nonnegative integers and reject invalid shapes and out-of-range values. When decoding JSON, accept only exact finite whole numbers within bounds before converting to GDScript `int` (Godot can decode JSON numbers as floats). On unknown newer schema, preserve files and present readable incompatibility instead of overwriting.
- **Disk:** two alternating records `user://campaign_a.json` and `user://campaign_b.json`; write an adjacent temp record on the inactive side, check open/write/flush/parse+schema validation/rename return codes, then publish the committed revision. Never remove the newest valid record while staging. If replacing an inactive target is not supported, remove only inactive and retry the same-directory rename, retaining active. Ignore leftover temps on reopen; select the highest valid committed revision. If both files are present but invalid, show recovery rather than auto-reset; if both absent, create new profile. Save after durable commands, not frames. Pause/background clears touch; any operation already reported successful must reload even after immediate process death. Claim only process-kill recovery covered by tests, not hardware fsync/power-loss guarantees.
- **Zone interface:** `Campaign.request_portal(portal_id: String) -> bool`; validate active zone, target, permission, catch state and destination spawn *before* committing destination checkpoint. Stage destination scene first with processing disabled; verify markers, then persist transition; on commit swap zones and clear alert/input. On error retain current zone and remain interactive. Not all gated passages are portals; short guard-permission checks are separate.
- **Interaction interface:** `InteractionController.try_action() -> void`, called from a dedicated UI press and `campaign_interact` action (E on desktop). Candidate resolution uses priority, then distance within `88` world px, then stable ID; reject blocked line of sight, blocked phase, disabled zone, active modal or ongoing press. Hold, release, cancellation and drag are not new presses. UI consumes the pointer it owns and never steals joystick or SNEAK finger indexes. The dedicated control displays e.g. “Open basket”, “Talk”, or “Locked: return parcel”.
- **Content validation:** register each zone, unlock ID, spawn, target and quest in one local catalog; notify missing/duplicate references in editor/headless checks. Reject self-unlock cycles and verify at least one path from new profile to required objectives and back home. GDScript definitions are sufficient for P2–P4; convert to custom resources only if nonprogrammers need authoring.

### P2 state machine and transaction examples

| Current state | Command and preconditions | Mutation (one durable revision) | Result |
|---|---|---|---|
| `available` | `start_picnic` at steward | `quest_states.picnic = seeking` | Stewards points to two marked options. |
| `seeking` | `claim_parcel` from either registered picnic basket | `inventory.picnic_parcel = 1`; `quest_states.picnic = carrying`; record claim | Second basket cannot create a second story parcel. Both prompt states update. |
| `carrying` | `deliver_parcel` at steward and parcel held | Erase parcel; mark `done`; claim `picnic_completion`; grant 4 tokens; set boardwalk unlocked | UI says “Boardwalk open” and shows actual reward. |
| `done` | `start_litter_route` at steward | Create active optional route for current outing, once | Collect three marked litter items in any order, stable IDs. |
| Active optional route | `return_litter` at steward with all three unique pickups | Clear repeat pickups; `claims["litter:<outing_id>"]=true`; award 2 tokens | Replay or reload cannot pay again for this outing. |
| Optional route returned | `start_next_outing` at home sign | Increment `outing_id`, clean per-outing state | No automatic payout or reset of story. |

Transactional pseudocode (illustrative, not checked-in GDScript):

```text
submit(command):
    outcome = rules.apply(current_profile, command)
    if not outcome.ok: return rejected(outcome.reason, current_revision)
    candidate = outcome.next          # deep copy, not alias of current state
    candidate.revision = current_revision + 1
    if not disk.commit_inactive_record(candidate):
        return rejected("save_failed", current_revision)
    current_profile = candidate
    emit profile_changed(candidate.revision)
    return accepted(candidate.revision)
```

## 4. Irene’s build sequence (red → green → evidence)

Run from the actual verified checkout. Expected fixture paths listed here are proposed new files. `tests/campaign/test_*.gd` should extend `SceneTree` and exit nonzero on assertion failure; stage a scene under the root for integration tests. Example invocation: `godot --headless --path . --script res://tests/campaign/test_campaign_state.gd`. Run the existing `godot --headless --path . -- --selftest` after every cut. Do not reuse `user://` production paths in headless tests: inject a unique fixture path and a file-ops fake for failure injection.

### P0 — Progression and safe commit

- [ ] Pin current source and baseline, then test candidate flow: accept `start_picnic`; accept once for either basket; reject other basket if carrying; grant precisely 4 once; reject replay; state/backpack remain correct after reconstructing store from disk.
- [ ] Add tests for interrupted replacement before publication, denied write, valid old plus corrupt new, both corrupt, and unknown schema. Kill simulation: construct a fresh store after every phase and check previous valid or new valid, never hybrid. Add bad-ID, negative/overlarge quantity and cap tests; verify exact delta for a balance of `9998`.
- [ ] Implement reducer and two-record store. Use fake commit failure to assert no `profile_changed`, no vanished parcel and no opened gate. Keep production persistence out of `Globals.reset()`.
- [ ] Run P0 fixture and legacy self-test. Commit the persistence seam without changing trial input.

### P1 — Shared shell, explicit action and travel

- [ ] Author trailhead, a test-only second zone, and markers with valid/stale/locked variants. Red assertions: no portal before permission; bad spawn returns false without changing save; catch+portal resolves to catch; two overlapping interactables resolve deterministically; modal blocks action; free screen taps do not trigger a command; one key press does.
- [ ] Add title choices “Explore” and “Time Trial”, Continue for an existing slot, and returning to title. Restore title-to-trial controls, replay, acorn memory after catch, original geometry and guard FOV checks. Refactor common cover/input seams only where the campaign adapter requires it; no mass scene rewrite.
- [ ] Share gameplay controls carefully: right action separate from SNEAK, maintain stable ownership per touch index, clear on app focus loss and after modal/transition, map safe area into canvas coordinates. Test dispatch order with screen-touch + keyboard events; real tablet must prove simultaneous stick+sneak and stick+action, travel while holding, release outside control and resume after background.
- [ ] Add a still and video of Time Trial and Explore entry; keep the test-only zone out of release navigation. Commit independently.

### P2 — Picnic-to-lake release slice

- [ ] Implement two paths to the same goal: short route across an exposed sight line and longer route using the existing bush cues; both baskets contain one equivalent marked parcel, not two objectives. Make the NPC's instruction local: “Bring the picnic parcel back to me to open the boardwalk.” Add a minimap only if testers cannot orient using gates, signposts and objectives.
- [ ] Write a fresh-profile walkthrough test: talk → either basket → caught → parcel still held and alert cleared → deliver → Boardwalk opens → cross → kill/reopen → Boardwalk checkpoint and 4 tokens. Run for each basket. Duplicate prompt and repeat payout tests simulate button mash and reload at delivery.
- [ ] Add one optional litter return with 3 distinct targets, 2 tokens, one payout per outing, no penalty for ignoring it. Save each accepted pickup if it represents visible durable progress; test dropped command and retries. Add return path from Boardwalk without requiring new unlock or purchase.
- [ ] Verify physically on Android, launch in airplane mode, finish by both routes, prove no softlock when caught at the gate, explicitly close/relaunch after earning access, and make one successful optional payout. Target: an uncoached new player can understand and reach the lake in one short sitting; use **3–8 minutes** as the initial P2 playtest band, not an enforced timer. Produce QA checklist and short capture, then commit.

### P3 — Jobs, permission, and journal

- [ ] Unit-test all three unordered pairs of contribution completions; each awards Trail Helper once. Reject duplicate contribution and wrong location/time. Show beginner fish success without a precision-only timing check; offer practice or substitute lost-item route. Balls/lost item are scene objects, no open-world item simulation.
- [ ] Enable contextual permission table: `open → allow`; `helper_lane + daylight + trail_helper + no active alarm → allow`; `closed_area → deny`; `active_alarm → standard detection response`. Make lane marked, allow baseline route around it and verify clothing changes cannot cancel alarm. Tests check equality between displayed access and actual access.
- [ ] Add journal with three visible contribution choices and earned badge; print count “2 of 3 needed” with an “optional” state after two. Add a single optional token sink; test cannot overspend and cannot double-purchase. Add reduce-motion and toggle-sneak options; avoid color-only cues; fish timeout does not lose inventory.
- [ ] Compare first-run and returning-player comprehension on phone and tablet and capture touch screens before committing.

### P4 — Dusk and finale

- [ ] Red tests: phase change only through a safe sign; background/resume does not change phase; sweep visible cone matches query; any lantern order works; assist route can finish; repeated finale does not replay reward or break free roam. Check accepted same-frame lantern interact and guard catch follow the documented ordering.
- [ ] Use two safe-area/contrast checked render states; no full-world clock simulation. Route finale uses existing concealment and contextual interactions, then swaps the world dressing to festival state. Avoid mandatory fast taps; prompt exit and journal mark remain actionable after credits/dialogue.
- [ ] Verify full start-to-festival play on real screen, then reopen and continue exploring with no separate unlock login. Capture screenshots of both lighting states and post-finale scene. Preserve headless fixture coverage and the trial.

### P5 — Optional mastery, not parity

- [ ] Release one activity pack at a time. First candidate: spot three original local wildlife subjects in defined zone/time windows with a binocular-style focus action; records show species/location and first sighting. Reuse map/art; no imitation of the reference’s 33-species list or precise camera scoring. Add zone/phase, duplicate entry, set complete and save migration tests.
- [ ] Follow only if observed players return for it. Consider time-trial medals, more jobs or a small garden; stick to one additional concept per pack, finite collection counters and avoid exclusive timed rewards. Do not tie release to adding online service or expanding map size.

## 5. Review focus and release evidence

| Failure class | Gate and owning cut |
|---|---|
| Partial save / replay duplicates currency | P0–P2: restart with old valid/invalid temp, restore latest; interrupt before/after commit; replay parcel, litter, purchase and finale IDs. |
| Clock or transition strands a player | P1, P4: validate destination before save, safe checkpoint recovery, both-way portal, app resume, no wait-only story objective. |
| Detection display and actual safety disagree | P1, P3, P4: existing FOV tests plus outfit/permission and dusk sweep visible/detected equivalence; caught clears input and retains permanent state. |
| Touch loses responsiveness or causes accidental interaction | P1/P3: separate touch owners, cancellation, foreground/background, multi-touch, larger hit targets, text/icon cues and no center-screen overlap. |
| Child hits required difficulty or resource wall | P2–P4: no mandatory coin spend, two distinct paths or assist, retries do not burn essentials, quest UI states what to do and where. |

**Release commands** (use connected, approved device and do not change global device settings):

```bash
godot --headless --path . -- --selftest
godot --headless --path . --script res://tests/campaign/test_campaign_state.gd
godot --headless --path . --script res://tests/campaign/test_campaign_integration.gd
godot --headless --path . --script res://tests/campaign/test_picnic_arc.gd
./scripts/build_android.sh
~/android-sdk/platform-tools/adb devices -l
# After selecting one target, add -s SERIAL to each actual adb command.
~/android-sdk/platform-tools/adb install -r build/sneaky-maxun.apk
~/android-sdk/platform-tools/adb shell am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p com.ron.sneakymaxun
```

Record exact commit, Godot version, APK checksum/ABIs/permissions, target model/orientation and Godot/logcat errors for a fresh install **and** upgrade over the last campaign build. Verify viewport scaling at wide phone and tablet aspect ratios. Profile a 60-second run on physical Android with the two rangers plus max practical props; for 60 FPS the nominal frame budget is ~16.7 ms. Log frame time distribution (including p95) and worst repeatable spikes during save and zone change; compare against P0 baseline on the same device. Keep no telemetry requirement; capture timings during local QA. Measure package size rather than expecting debug and release to match. Do not loosen device security settings to force an install; use approved QA device flow.

**First review boundary:** approve the proposed Lantern Night direction, then build and review **P0–P2 only**. Stop if a new player cannot independently answer “What should I do now?”, “Why did I get caught?” and “What did I unlock?” Fix these before authoring more jobs or maps. No implementation, publication, or agent dispatch is implied by this document.
