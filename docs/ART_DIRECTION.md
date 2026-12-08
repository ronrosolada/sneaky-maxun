# Sneaky Maxun — art direction

Status: v1, 2026-12-06. This is the style target for original assets. It is derived from a written analysis of the genre reference; no reference asset is copied, traced, or shipped.

## 1. Target feel

A handcrafted, cozy 2D park adventure with a mischievous creature at the centre. Bright, readable, softly humorous. The player should smile at the silhouette before reading a single word of UI.

The camera is **high three-quarter top-down** (about 60–70°), not a flat map view. We see the tops of hats, tables and bushes, and the front of faces at the same time. There is no vanishing-point perspective; the world stays parallel and readable.

## 2. Shape language

- Chunky, rounded, generous curves. Nothing sharp unless it is a hazard or a sign.
- Characters are compact: oversized head, short limbs, big hands and feet, a silhouette that reads at 64 px tall.
- Maxun: a shaggy brown forest creature, not a generic blob. A large fur mass around the head and shoulders, a lighter tan face, two small eyes, a soft muzzle, and a single green leaf sprout on the crown. The leaf is the signature; keep it in every direction and animation.
- Rangers: stocky, khaki-green uniform, wide brim hat, round badge, moustache, heavy boots. Read as friendly-authority, never military.
- Props are iconic silhouettes first: a picnic basket must read as a basket at 48 px; an acorn must read as an acorn at 24 px.

## 3. Line, fill and texture

- No heavy global outlines. Define form with colour blocking and value contrast, then use a thin, darker edge only where a shape would otherwise merge with the background.
- Flat base colour plus one darker shade and one lighter highlight per material. No gradients on characters except a subtle cheek blush.
- Environmental surfaces carry a light grain/speckle: short grass strokes, small dirt flecks, a few leaf shapes. Never photographic noise.
- Soft elliptical contact shadows under every grounded object. No long directional cast shadows.
- Light direction is diffuse, slightly from the upper left. Highlights sit on the upper-left of rounded forms.

## 4. Palette

Use these as the base ramp. Small variations are encouraged; do not introduce neon or pure black.

| Role | Hex | Use |
|---|---|---|
| Grass light | `#66C94F` | sunlit grass patches |
| Grass base | `#48A73F` | main lawn |
| Grass deep | `#38622D` | bush shadow, tree base |
| Dirt light | `#C79A5B` | path highlight |
| Dirt base | `#AA7A41` | paths, picnic clearings |
| Bark | `#7A5233` | trunks, fences, baskets |
| Cream | `#F9DCA8` | faces, paper, UI panels |
| Fur | `#6B4A36` | Maxun body |
| Fur light | `#8A6247` | Maxun highlights |
| Leaf | `#7FAE4A` | Maxun sprout, foliage accents |
| Water | `#63BFC6` | lake, pond edge |
| Sky/UI blue | `#95CAC0` | cool UI accents |
| Amber | `#E3A33B` | acorns, interact highlights |
| Alert coral | `#D95B45` | detection, danger |
| Ink | `#26331F` | text, deep UI |
| Paper | `#FFF4D6` | panels, buttons |

Reference screenshots use a brighter, more saturated green than the earlier procedural baseline. The new assets should move the game toward that sunlit lawn feel while keeping the contrast needed for the detection meter and yellow vision cones.

## 5. Character specs

- Frame size: **160 × 160 px**, transparent, feet anchor at **(80, 150)**.
- Rendered body height: about **118 px** for Maxun, **108 px** for a ranger. Head is roughly 40% of total height.
- Directions: `down`, `left`, `right`, `up` (rows). Left/right may be mirrored only if the design has no asymmetric detail; Maxun's leaf and ranger's badge should stay on the correct side, so draw both.
- Walk: 6 frames, 10 fps. Contact → down → passing → up → passing → contact. Stable foot plant; no vertical jitter beyond a 2 px bob.
- Sneak: 4 frames, 8 fps. Lower body, shorter stride, shoulders raised.
- Idle: 2 frames, 4 fps. A small breath, not a bounce.
- Alert: 2 frames, 6 fps. Exclamation mark and a lean toward the player.
- Caught: 2 frames, 6 fps. Arms up, comic surprise.
- Every frame must keep the same anchor and silhouette centre. A frame sheet is preferred; layered parts with pivot data are acceptable if documented in the manifest.

## 6. Environment specs

- Tile grid: **64 × 64 px**. Export seamless tiles where tiling is expected.
- Large props are rendered at 2× or 3× the tile grid and placed with a bottom-centre anchor: trees, picnic tables, lamp posts, signs, gate.
- Required park vocabulary: grass (3 variants), dirt path (straight, corner, T, end), fence (horizontal, vertical, corner), large leafy tree, bush, rock, flowers, stump, log, picnic table, basket, cooler, radio, bench, lamp post, park sign, exit gate.
- The gate is the level goal; it should have a warm amber glow and a readable **EXIT** sign without relying on text alone (an arrow or open-path shape).
- Bushes are cover: draw a rounded mass with a darker interior and a few leaf highlights. The player can hide behind/inside it, so it must have a believable depth layer.
- Ground cover is deterministic scatter, not tiled overlays: feathered grass stamps land off-grid in two size tiers from a fixed seed, so the lawn reads as one continuous tone with natural variation and no tile-aligned rectangle or outline around a stamp. The 64 px grid stays for exportable seamless tiles only.
- Wood dressing (V2b): cut log ends and stump tops carry a dark pith at the centre of the growth rings so the end grain reads clearly, and the log body gets thin secondary grain lines to break up the flat bark fill. Fence rails carry a 2 px underside shadow for depth, and horizontal segments get a short post stub under the cap so the post meets the ground. Every tile port edge stays transparent or continuous, so seamless tiling is preserved.

## 7. Food and pickups

- Acorn: amber body, dark cap, tiny highlight. Recognizable at 24 px; world sprite at 64 px.
- Sandbox food set: sandwich, apple, cake slice, soda can, bag of chips, picnic basket. These are the first "steal food" props.
- Each pickup has a subtle idle shimmer or bob, drawn as a separate effect in Godot, not baked into the sprite.
- The acorn carries a warm amber pickup halo so it stays readable on bright lawn. It is additive art only: the pickup collision radius and run counters are unchanged, and the halo never reads as a hard outline.
- No branded packaging, no real-world logos.

## 8. UI

- Rounded sans-serif with a friendly, slightly condensed feel. Use an OFL font (Fredoka, Baloo 2, or Nunito); record the licence.
- Panels: cream `#FFF4D6` at 92–96% opacity, 2 px warm-brown border, 16–24 px corner radius, soft drop shadow. Nine-slice friendly.
- Primary text: ink `#26331F`. Secondary text: `#5B6648`. Highlight: amber `#E3A33B`. Danger: coral `#D95B45`.
- Buttons: chunky, 56 dp minimum touch target, clear pressed state (darken + 2 px inset). The joystick and SNEAK button are the primary controls; an interact button is the next addition.
- Icons: solid fills, no outline-only icons. Acorn, eye/detection, clock, hand/interact, exclamation, check, lock, arrow.
- HUD: minimal. Top-left objective, top-right timer, centre detection meter only when alert is rising. Do not cover the play field with permanent panels.

### Detection meter (V2)

The centre detection meter is a capsule: a 26 px eye icon, a 260×14 px fill bar on a dark high-contrast track, and an explicit state word (WARY / SEEN / SPOTTED) that carries the meaning without relying on colour. The state word lives inside the capsule, left of the fill bar, so the meter itself never depends on colour alone. The separate status line (ESCAPE! and the parked-ranger note) sits at least 8 px below the capsule and never overlaps another HUD widget at either capture size.

### HUD panels and bottom hint (V2b)

The bottom control hint is a cream paper card like every other panel: 96% opacity
cream, a 2 px warm-brown ink edge and the same soft drop shadow, so it lifts off busy
grass instead of dissolving into it. It centres in the clear band between the touch
joystick and the sneak button rather than hugging the bottom-left corner, and it tracks
the display safe inset like the clock, timer and day cluster, so a notch never clips it.
The detection meter's cream card is aligned to the same opacity and ink edge. The
standalone rock dressing sits clear of the joystick's default-capture halo. No new fonts
or dependencies; readability is proven at a 50% linear (phone-scale) preview.

### Actor/bench depth (V2b)

Park props draw on one canvas, so a bench used to sit below Maxun no matter where his feet were. Benches now repaint in a dedicated foreground pass (`scripts/bench_layer.gd`, z 7) while his feet are behind the bench's foot line, and return to the base pass when he stands in front. The rule is strict: bench foot Y > player foot Y puts the bench in front; an exact tie keeps the player on top, so runs always agree. The contact shadow never joins the foreground pass - it stays on the lawn in the base pass. The pass sits between the player (6) and the canopy (8), so tree layering is untouched, and the ranger stays above props by design so his cone and stance cue remain legible.

Godot caches the park's `_draw()` output, so the base pass must be invalidated when the classification changes, not merely when the player moves. `BenchLayer.foreground_mask()` reports which benches are foreground; `game.sync_bench_layer()` compares it with the mask used for the last base draw and calls `queue_redraw()` once per crossing. Moving within one side of a foot line leaves the park canvas untouched, and the foreground layer also repaints only when its mask changes. Without this, a bench that left the foreground pass vanished (its body was omitted from a stale base canvas) and one that entered could double-composite.

### Illustrated trailhead (V1)

The hub is an exception to the cream-panel treatment. Use the original title-free
park key art, scaled to cover with a center crop: at 1280×720 it shows the full
composition; at 1280×854 it trims the sides rather than stretching the art.
Keep Maxun and the acorn in the bright clearing on the left. The right-side
forest-green shade reduces competition from scenery without darkening Maxun.

The cream-and-gold **SNEAKY MAXUN** mark is original hand-drawn vector lettering
from `assets/source/promotional.py`, not an embedded font. The graphic carries
the accessible title. Opaque evergreen holds the three live cream stat labels;
the existing clock and acorn sit alongside an original ribbon-and-rosette badge.
PLAY is a real gold button with a darker inset press and cream focus outline.
The art and shade don't take pointer input. No reference artwork is included.

Seeded desktop captures: [1280×720](screenshots/desktop-hub-720.png) and
[1280×854](screenshots/desktop-hub.png). Capture recipes are in [QA](QA.md).

## 9. Animation and effects

- Walk cycles are the main motion. Add a small dust puff on sprint/step, a leaf rustle when entering a bush, and a ripple when crossing water.
- Pickup: a 0.15 s scale pop and a small sparkle. Alert: a coral exclamation bubble over the ranger, then a pulse on the detection meter. Caught: a quick comic freeze, then fade to respawn.
- Keep effects vector-drawn or tiny PNGs; do not bake them into character frames.

## 10. Originality rule

The target is **style and feel**, not asset reuse. Do not copy, trace, recolour, or image-to-image any screenshot, character, logo, icon, or UI from the reference game. Do not use its name, character names, or store assets. Maxun is our character: brown fur, leaf sprout, our palette, our proportions. The park is our park.

Reference screenshots may be viewed for written analysis only. They must never be fed to an image generator as a style or init image, and must never enter the repository.