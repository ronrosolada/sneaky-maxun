# Roadmap — full parity (Ron's call, 2026-12-07)

Sneaky Maxun aims to have the same *kinds of systems* as the reference game: four story
chapters, nine regions, and all twenty-one activity families — implemented with original
names, art, audio, level data and economy values. Parity of **structure**, not of content.

Basis: `docs/PARITY.md` (audit + dispositions) over `docs/reference/` (Planie's survey and
guide). The imported guide recommends a smaller original arc; that recommendation was
considered and overridden. Its architectural advice is still followed where it is about
engineering: persistent profile first, zones as data, one job ladder that generalises.

## Order of work

Packs are dependency-ordered, not importance-ordered. Each pack is a separate PR series and
must keep the suite green plus its own gate before the next opens.

### R0 — Foundations (in progress)
- Versioned crash-safe profile store — **done** (`scripts/save_store.gd`, 223 checks)
- Profile schema v2 — **done**: counters + badges + slot journal, migrated from v1,
  junk healed on load; pickups persist immediately (tools/progress rules)
- Day clock (morning/day/dusk) — **done**: 120 s outing, dusk widens ranger sight 18%,
  HUD names the phase, world wash warms at dusk, `--daytime=` pins it for captures
- Zone router: hub scene ↔ zone scenes, save on transition, resume where you left off — **done**
  (`data/zones.tres` catalogs hub and park; PLAY and BACK TO HUB commit the destination and
  profile before changing scenes. A normal launch resumes the saved zone without writing again.)
- Journal + badge registry UI shells — **done** (R0-E: hub Journal / Badge-Registry display shells over the Progress read models with locked-badge masking; six-shot capture matrix + OCR verified at 1280x720 and 1280x854; shell-only — no journal/badge content systems, no overall R0 gate claimed)
- Gate: suite ≥ 250 checks; kill mid-write leaves a loadable profile; two zones load from data
  (`bash tests/run-r0-probes.sh /absolute/path/to/evidence`, Linux with `godot`, `strace`, `python3`)

### R1 — Park and campground (chapter 1: save the campground)
- Campground region, park hub, first job ladder (helper → badge → staff)
- Picnic parcel requests, snack quests, three caches/tapes, first badge set
  - First snack rung: show the Helper Pass, read the Reedbed Lookout's snack notice,
    then bring the Oat Crunch Tin to the trailhead steward for the Reedbed Runner badge.
  - After Staff recognition, follow the three landmark clues in any order to collect
    the campground tapes. The hub Journal tracks tapes separately from acorns.
- Unlock: at dusk, Staff with all three tapes can take the Lantern Check. Lighting
  both posts and reporting to the steward saves the hub's Lake Road unlock.
  The open gate marks the R1 boundary; it does not load a lake zone.
- Gate: chapter 1 completable in one sitting with no dead ends

### R2 — Lake district (chapter 3: the polluted lake)
- Lake, marina, island, caves; swimming and a dive cache
- Fresh-water fishing log (original species list), boat licence
- One environmental objective that gates the chapter
- Gate: two activities and one licence track reachable from the hub

### R3 — Town and strip mall (chapter 2: the corporate spy)
- Town, strip mall, sewer, port; driving school + licence, taxi and ferry work
- Shops, outfits, arcade, photo club folded into the wildlife journal
- Hospital and fire station job variants (Ron's full list) as short ladders
- Disguise/permission system, first used for the spy thread
- Gate: money sinks and sources balanced; three concurrent jobs; disguise resets clean

### R4 — Mountain and highway (activities pack)
- Ski mountain, racetrack, sawmill; skiing, racing, snowball fights
- Vehicle handling on the tablet at 60 fps; licence gates races
- Gate: no physics regression on the target device; 60 fps floor

### R5 — Coast and farm valley (chapter 4: investigation and rescue)
- Ocean/island, farm valley, bird sanctuary, dog and museum, mushrooms, fox mischief
- Friendships, home/vehicle ownership, businesses and civic projects, holidays
- Full wildlife journal (original count), full badge set, achievements
- Gate: story completable end to end; every region reachable; save round-trips all fields

### R6 — Release hardening
- Achievements surfaced, controller support, accessibility pass, content freeze
- Performance budget on the tablet, signed release, store copy
- Gate: release candidate passes the full suite and a 30-minute soak

## Release discipline

- Every system lands with tests that fail first, then pass; art lands with visual review.
- Original content only: no copied level data, text, economy values, names or audio.
- Each pack updates `docs/PARITY.md` statuses and this file's checkboxes.
