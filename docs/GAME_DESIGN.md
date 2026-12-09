# Sneaky Maxun — Game Design

## One-line pitch

A gentle stealth playground where a hungry, lovable forest creature sneaks through a national park, swipes snacks, hides in bushes and dodges rangers — built for touch.

## Design pillars

1. **Sneak, don't fight.** No combat. Tension comes from sight lines, timing and funny near-misses.
2. **A park that rewards nosiness.** Picnic baskets, lost acorns, back gates and suspiciously unattended sandwiches.
3. **Readable on a phone.** Big silhouettes, clear cones, thumb-friendly controls, short runs.
4. **Kind humour.** Rangers are grumpy, not cruel. Getting caught is a slapstick reset, never a punishment.

## Reference and originality

*Sneaky Sasquatch* (RAC7 / Apple Arcade) is the design reference: a sasquatch in a park, disguises, ranger evasion, odd jobs. **Sneaky Maxun is an original work.** All code, art, names, level layout and writing here are made for this project. We do not extract, trace, decompile or redistribute any asset from the reference game, and we will not use its name or characters in store listings.

## Core loop (current slice)

1. Spawn at the trailhead.
2. Find six acorns hidden around the park — most sit in bush cover.
3. Rangers patrol with yellow vision cones. Standing in a cone fills the DETECTION meter.
4. Sneaking narrows the cone against you; standing still inside a bush makes you hidden unless a ranger is very close.
5. Full meter → spotted → reset to the trailhead (acorns already collected stay collected).
6. All six acorns → the EXIT gate glows; reach it to finish the run.

Short-term goal: 60–90 second runs, replayable for a better time.

### Campground tapes (R1)

Once the steward recognizes Maxun as Campground Staff, the objective card offers
three clues: the loose rock by the park sign, the reed marker beyond the east
boardwalk shortcut, and the radio in the eastern picnic clearing. Search a marked
case with the on-screen action or **E**. Each gives one named tape in any order;
the unsolved clues stay on the card until found. The hub Journal shows the tapes
on their own shelf, separate from acorns and badges. A catch or relaunch does not
undo a tape, and a failed save leaves the case available to search again.

### Lantern Check and Lake Road (R1)

With Staff recognition and all three tapes, wait for the park clock to reach
dusk and talk to the trailhead steward. Light the Meadow Lantern by the bushes
northeast of the trailhead. Wait there in cover while the ranger turns north,
then head northwest to the Ridge Lantern. Report back to the steward.
Getting spotted resets both posts, but you can retry at dusk after respawning.
Leaving the park or quitting also resets the attempt, not your earlier rewards.
If the report cannot save, report again while still in the park. A successful
report opens Lake Road at the hub once; the gate marks the campground chapter
boundary and has no playable destination in this slice.

## Systems

### Movement
- Walk speed 235 px/s; sneak 110 px/s.
- Eight-direction input, slide collision against fences/trees.
- Facing follows movement; the player's face patch and leaf sprig sell direction.

### Concealment
- Each bush has a centre and radius. Inside 85% of the radius counts as cover.
- Hidden = in cover **and** (sneaking or standing still).
- Hidden players are invisible beyond 65 px, and sneaking narrows the guard's effective cone by 25%.

### Detection
- Guard view range 300 px, 72° cone, line-of-sight ray blocked by fences and tree trunks.
- One shared meter fills at up to ~1.3/s when seen, decays at 0.38/s when nobody sees the player.
- At 100% the player is caught: short beat, then respawn with 2 s of grace.
- Multiple guards contribute fill; decay is applied once per frame, so a single watcher can always finish the job.

### Rangers
- Waypoint patrol at 82 px/s with a 1.1 s pause at each point.
- Once the meter passes 30%, a ranger stops and stares; at higher alert they close in.
- Vision cone colour tracks the shared meter (yellow → red).

## World (current)

2200 × 1500 px park. Perimeter fence, three interior fence runs, 16 trees, 10 bushes, two ranger routes, one gate. Hand-placed for sight-line variety: a central lawn, a north-east picnic corner and a south bush maze.

## Content roadmap

The roadmap below was written before the reference survey and implementation guide existed.
`docs/PARITY.md` audits it against both, and the scope question (original arc vs category
parity vs full parity) is open. Treat these milestones as provisional until that is decided.

### Milestone 2 — The picnic problem
- Picnic baskets with food pickups (sandwich, apple, cake) that raise a "suspicion" score.
- One ranger with a flashlight sweep at dusk.
- A second, larger park map with a lake and a jetty.

### Milestone 3 — Disguises and odd jobs
- Ranger hat, sunglasses and a tourist shirt as disguise pieces; each reduces detection in specific contexts.
- Three short jobs (lost-and-found, fishing, golf ball retrieval) as quest chains.
- Simple dialogue with portraits and two-choice responses.

### Milestone 4 — A day in the park
- Day/night cycle, campers and a shop.
- Save slots, collectible album, accessibility options.
- Play Games achievements, cloud save, release build with AAB.

## Touch UX rules

- Left thumb: virtual stick, 100 px base, 58 px knob travel, always visible at a fixed spot.
- Right thumb: hold-to-sneak button, 58 px radius, near the bottom-right corner.
- No tap-to-move, no tiny hit targets, no controls over the centre of the screen.
- All HUD text sits inside a dark top scrim; the player is always framed near screen centre.
- Pause when the app loses focus; keep the screen awake during a run.

## Technical targets

- Godot 4.7.2, GL Compatibility renderer, no Gradle custom build (prebuilt Android template).
- 60 fps on a mid-range 2022 phone at 1080p; current slice draws everything with a handful of `_draw` calls and no textures.
- Debug QA APK currently ~88 MB with three ABIs; release target is an arm64-only APK/AAB under 30 MB.
- Zero network permissions for the vertical slice; offline by default.

## Art direction

Flat, chunky vector shapes with a warm park palette: moss greens, trail browns, butter yellow cones, dusty blue uniforms. Characters read by silhouette first: Maxun is a round brown blob with a leaf; rangers are blue capsules with a wide hat. Future art can replace the primitives without changing collision or gameplay code.