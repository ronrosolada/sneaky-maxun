extends Node2D
## Soft contact shadow under a character's feet.
##
## This deliberately copies the recipe the park already uses for trees, props and
## benches in `Game._draw_shadow`: a dark core circle plus two passes of
## `characters/contact_shadow.png`. A single sprite of that texture at any alpha
## reads as a pale smudge and barely clears the diff threshold, because the
## texture is mostly falloff — stacking is what makes contact read.
##
## The two alpha constants are the same numbers as game.gd's SHADOW_CORE_A and
## SHADOW_PASS_A; the selftest asserts they have not drifted apart.

const TEX := "characters/contact_shadow.png"
const CORE_A := 0.12
const PASS_A := 0.38
const PASSES := 2

var size := Vector2(40, 12)


## Builds a shadow `width` x `height` world pixels, and does nothing at all when
## the texture is missing so callers can add it unconditionally.
static func make(width: float, height: float, alpha_mul := 1.0) -> Node2D:
	if Art.tex(TEX) == null:
		return null
	var s = load("res://scripts/contact_shadow.gd").new()
	s.name = "ContactShadow"
	s.size = Vector2(width, height)
	s.modulate = Color(1, 1, 1, alpha_mul)
	return s


## A character is wider than it is tall on the ground; a shadow narrower than the
## body keeps the silhouette readable while still planting the feet.
static func size_for(sprite_px: Vector2) -> Vector2:
	return Vector2(sprite_px.x * 0.54, maxf(7.0, sprite_px.y * 0.16))


func _draw() -> void:
	var tex := Art.tex(TEX)
	draw_circle(Vector2.ZERO, size.y * 0.46, Color(0.06, 0.14, 0.05, CORE_A))
	if tex == null:
		return
	var rect := Rect2(-size * 0.5, size)
	for _i in PASSES:
		draw_texture_rect(tex, rect, false, Color(1, 1, 1, PASS_A))
