class_name GroundShadow
## One contact-shadow recipe for every figure in the park.
##
## Three rules earn their place here. The sun is upper left, so a shadow falls to
## the LOWER RIGHT: a centred disc under the feet reads as a sticker, because
## nothing in the scene is lit from directly overhead. A shadow must squash wider
## than it is tall, or it reads as a painted ring rather than ground. And it is
## built from a few concentric ellipses whose alpha rises toward the middle,
## because draw_colored_polygon has no antialiasing and one hard polygon reads as
## a cut-out.
##
## The offset is expressed in world space and un-rotated per figure, so a ranger
## turning to look around never drags his shadow around with him.

const DROP := Vector2(9.0, 6.0)
## Feet sit this far below a body's origin.
const FEET := Vector2(0, 30)
const TINT := Color(0.05, 0.09, 0.06)
## Outermost first: radii shrink and alpha climbs, so the edge fades out.
const STEPS := [
	{"r": Vector2(26.0, 20.0), "a": 0.07},
	{"r": Vector2(22.0, 17.0), "a": 0.10},
	{"r": Vector2(18.0, 13.0), "a": 0.14},
]


## Centre of the shadow in a figure's local space, given its rotation.
static func centre(rot: float) -> Vector2:
	return (FEET + DROP).rotated(-rot)


static func ellipse(at: Vector2, radii: Vector2, steps := 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps:
		var a := TAU * float(i) / float(steps)
		pts.append(at + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	return pts


## Alpha where all layers overlap. Kept under 0.34: heavier than that and the
## shade reads as a hole punched in the lawn.
static func centre_alpha() -> float:
	var left := 1.0
	for step in STEPS:
		left *= 1.0 - float(step["a"])
	return 1.0 - left


static func draw_on(item: CanvasItem, rot: float) -> void:
	var c := centre(rot)
	for step in STEPS:
		var col := Color(TINT.r, TINT.g, TINT.b, float(step["a"]))
		item.draw_colored_polygon(ellipse(c, step["r"]), col)
