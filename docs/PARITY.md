# Parity audit — Sneaky Sasquatch systems vs Sneaky Maxun

Date: 2026-12-07. Reference build: iOS 2.2.2 (2026-11-05). Sources imported verbatim:

- `docs/reference/sneaky-sasquatch-gameplay-research.md` (reference survey, 24.7 KB)
- `docs/reference/sneaky-maxun-implementation-guide.md` (proposed arc + architecture, 28.5 KB)

Both were produced 2026-12-06 and lived outside the repo until this import. This file is the
honest answer to "have we incorporated that?"

**Short answer: no.** Only the stealth loop of Milestone 1 is built. None of the reference's
story structure, economy, jobs, licences, disguises, collections, clock or badges exist yet —
and the imported guide deliberately proposes a smaller original arc instead of parity (§1, §47).

## 1. What is actually built

| System | State | Evidence |
|---|---|---|
| Walk / sneak / eight-direction movement | BUILT | `player.gd`, speeds 235 / 110 px/s |
| Bush concealment | BUILT | `player.gd`, 85% radius, hidden rules |
| Ranger patrol, vision cone, shared detection meter | BUILT | `guard.gd`, 300 px / 72°, ramp + decay |
| Caught → respawn with grace, acorns kept | BUILT | `game.gd` phase machine |
| Six-acorn collect → glowing exit gate → win | BUILT | `game.gd`, `ACORN_TOTAL = 6` |
| Title screen, HUD, touch stick + sneak button | BUILT | `title_screen.gd`, `hud.gd`, `touch_controls.gd` |
| Illustrated launch hub | BUILT; independent visual review pending | Original park art and wordmark, live PLAY, best time, lifetime acorns and badge count. [720p](screenshots/desktop-hub-720.png) · [854p](screenshots/desktop-hub.png). This is a presentation change, not a new progression system or a parity approval. |
| Time trial timer, best time | BUILT | best time now persists through `SaveStore` (R0) |
| Park dressing: lawn, path, verge, benches, picnic clearing | BUILT | art commits through `f803111` |

Everything else below is **not started**.

## 2. Reference scope (from the survey)

| Group | Count | What it is |
|---|---|---|
| Story chapters | 4 | Campground rescue → corporate spy → polluted lake → election/investigation/rescue |
| Core loops | 5 | Sneak, pass as human (disguise), keep a day going (clock/hunger), make money, choose an outing |
| Regions | 9 | Campground, lake/maze/caves/golf, highway/racetrack/sawmill, ski mountain, town/strip mall, sewer/port, marina/ocean/island, farm valley, bird sanctuary |
| Activity families | 21 | Jobs (R Corp, police, scuba, port), transport work, hospital, fire, driving licences, racing, golf, skiing, water sports, arcade, two fishing logs, photo club, birdwatching, dog/museum, mushrooms, caches/tapes, fox mischief, friendships, home/vehicle ownership, businesses, holidays, club badges |
| Progression tracks | ~15 | Licences, job ranks, badges, two fish logs, 33-species bird log, museum, tapes, caches, outfits, vehicles, bank, friendships, construction, stats book, platform achievements |

## 3. Disposition per activity family

The third column follows the imported guide's transfer matrix (§47) — it is the guide's
judgement, not a claim about the reference game.

| Reference family | Maxun disposition | Instance that would exist |
|---|---|---|
| Food and animal requests | ADOPT (smallest form) | One quest parcel + optional snack; no hunger tax |
| Job ladder (R Corp / police / port) | ADOPT one ladder | Helper → badge → staff lane |
| Transport work (taxi/ferry/bus) | DEFER | — |
| Hospital / fire station | CUT | medical and fire roleplay are out of scope |
| Driving licences and racing | DEFER | — |
| Golf, skiing, running, snowballs | DEFER (at most one sport pack) | — |
| Water sports | DEFER | — |
| Arcade / VR | CUT | — |
| Fishing | ADOPT one instance | Catch-and-release pond fish in a job |
| Photo club / newspaper | DEFER (merge into wildlife journal) | — |
| Birdwatching (33 species) | ADOPT the *category*, original list | Small sighting journal, 3 species first |
| Dog and museum | CUT | — |
| Mushrooms and demolition | CUT | — |
| Secret caches, dig spots, tapes | ADOPT as journal collectibles | A handful of marked caches |
| Fox mischief and heists | CUT | no heists |
| Friendships (election threshold) | CUT at launch | — |
| Home and vehicle ownership | DEFER | — |
| Businesses and civic projects | DEFER | — |
| Holidays / platform goals | DEFER to release | achievements only |
| Raccoon Club badges | ADOPT the category | Journal badges, no club |

## 4. What "same modes, rewards, progression" can mean

Three readings, in increasing cost. Only one is recommended by the imported guide.

| Option | What ships | Cost | Risk |
|---|---|---|---|
| **A. Original arc (guide's proposal)** | Lantern Night P0–P5: persistent profile, hub + 2 zones, picnic parcel, one job with three contributions, dusk finale, one optional journal track | Weeks, staged | Smallest; may feel thin next to the reference |
| **B. Category parity (recommended reading of Ron's ask)** | Every *kind* of system present once: economy, permission/credential, one job ladder, one collection, one day phase, one repeat activity, journal badges — each with original content | ~2–3× option A | Content treadmill; needs the persistence seam first |
| **C. Full parity** | All 21 activity families, 9 regions, 4 chapters | Months; multiple content packs | Direct conflict with the imported guide and with §7 of the research ("do not copy the nine-part hunt… exact economy"); also reads as a clone rather than an homage |

## 5. Blocking prerequisite for any option

Nothing durable exists yet: no `user://` file is written anywhere in the project. Every richer
system (tokens, journal, badges, unlocks, checkpoints) requires the versioned progression store
from the guide's P0 before it can be built honestly. That is the first task under every option.

## 6. Decision log

| Date | Decision | By |
|---|---|---|
| 2026-12-07 | Docs imported into the repo; parity audited | Irene |
| 2026-12-07 | **Option C chosen: full parity** — all 21 activity families, 9 regions, 4 chapters. Guidance conflict noted (the imported guide advises against parity); overriding it is the owner's call. Boundary: system-for-system equivalence with original names, art, audio, level data and economy values — no copied content. Build order in `docs/ROADMAP.md`. | Ron |
| 2026-12-07 | R0-E: journal + badge registry UI shells delivered and capture/OCR-verified — six-shot matrix at 1280x720/1280x854, locked-badge name secrecy, no clipping, no profile writes, bare park capture intact, isolated selftest 323/0/0 — **shell-only**: display shells over the Progress read models; no journal/badge content systems and no overall R0 gate claimed | qwenie |
| 2026-12-08 | V2 park polish: warm acorn pickup halo plus cone draw-envelope, acorn-radius, tree-variant and prop foot-depth contract probes; park references refreshed at 720/854. Iteration 2 rebased onto the integration line `c72fe3f` (V1 + R0 union); park-only diff for Cody + Irene review. | Qwenie |
| 2026-12-08 | V2 park polish iteration 2 landed: rotated magnified grass overlay passes removed and a second off-grid soft-stamp tier added (tone/variation preserved — 8-bin colour count 71→71, 7.2% of ground-sample pixels restructured, not blurred); frozen ranger cone fill pinned to honest player distance in both freeze modes (regular capture no longer draws the wedge at its 15% floor); Maxun sprite scale 0.85→0.90 with feet pivot and collider untouched; detection meter capsule 260×14 px, 26 px eye, explicit WARY/SEEN/SPOTTED state word. +9 contract probes → selftest 346/0/0, 0 ERROR lines. Park references refreshed at 720/854. | Qwenie |
| 2026-12-08 | V2b HUD panels, safe area and log/fence dressing: bottom hint becomes a shadowed cream paper card centred clear of the joystick/sneak zones and tracking the safe inset (clock/timer/day cluster likewise); detection meter card aligned to the same cream/ink; standalone rock dressing moved clear of the joystick's default-capture halo (decorative only, no collider); log end grain gets a dark pith + secondary bark grain, fence rails get an underside shadow + a grounded post stub (tile ports preserved). +2 contract probes → selftest 348/0/0, 0 ERROR lines. Park references refreshed at 720/854 plus 50% phone-scale previews. | Qwenie |
| 2026-12-08 | V2b gate follow-up: the rock-clearance probe first-matched `rock_01` in sort order — a bed-scatter rock ~500 px away, not the moved standalone — so it stayed green even with the standalone reverted; it now checks every `rock_01` against the joystick halo (red-negative demonstrated: old position 54 px < 160 → TEST FAIL, exit 1). Tracked park refs proved stale (captured mid-flow before the final #8/#9/#12 polish; old→tracked→clean-checkout triangulation) and were re-captured from a clean checkout with the documented xvfb-run recipe — byte-identical across repeated runs and isolated/empty XDG states. Chrome-probe red-negative demonstrated by pushing the hint into the joystick zone (overlap + safe-view violation caught at both sizes). | Qwenie |
| 2026-12-08 | V2 HOLD fixes (Cody `t_d12f0fa8`): actor/bench depth is real — benches repaint in a foreground pass (z7, between player 6 and canopy 8) while their foot line is nearer than the player's, strict `>` so an exact tie keeps the player on top; prop bodies split from contact shadows so shadows stay on the lawn; canopy/HUD/colliders/gameplay untouched. +7 runtime probes through the real sync path → selftest 355/0/0. Matched behind/front/tie refs byte-identical at 720/854; a live unfrozen capture at both sizes shows the walking ranger's cone and a SPOTTED meter, so #13 is evidence from shipping play, not a debug-freeze pin. ART_DIRECTION now says the state word is inside the capsule. Branch `visual/v2-hold-fixes`, base `801b958`. | Irene |
| 2026-12-08 | Bench crossing invalidation (Cody P1 on `1591795`): the park's cached `_draw()` canvas is now invalidated exactly when the foreground-bench mask changes, not on every move. `BenchLayer.foreground_mask()` is the single classification source; `game.sync_bench_layer()` compares it to the last drawn mask and `queue_redraw()`s once per crossing. Fixes the behind→front bench disappearance and the reverse double-composite; moving within one side leaves the park canvas untouched. +4 runtime probes (both crossings, tie, no-repaint-within-side) → selftest 360/0/0; a dev-only `--capture-move=x,y` probe plus direct-placement controls prove the bench body is rendered after behind→front and occlusion after front→behind at 720. Branch `visual/v2-bench-invalidation`, base `1591795`. | Irene |
