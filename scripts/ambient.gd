class_name Ambient
extends Node2D
## Butterflies over the park: scenery that moves.
##
## They exist for one reason - a still park reads as a diorama, and the game this
## one is measured against is never still. They are strictly harmless: the layer
## sits below the player, the guards and every pickup, and nothing in the run
## reads them.

const COUNT := 9
## Kept well inside the wall ring so a butterfly never flits over the gate frame
## or the fence line, where it would read as a misplaced prop.
const FLIT := Rect2(180, 220, 1560, 860)
const STEP := 2.2
## Half the widest butterfly, so the clamp bounds the drawn sprite and not just
## its centre: a wing must not hang past the flit rectangle.
const MARGIN := 24.0
## The sheet is 24 px wide; a butterfly has to be big enough to read as a wing
## shape and not as a flower. 1.7 lands around 34-45 px on the tablet.
const SIZE := 1.7

var _motes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = 2
	add_to_group("ambient")
	var tex := Art.tex("props/butterfly.png")
	if tex == null:
		return
	_rng.seed = 7717
	for i in COUNT:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.position = FLIT.position + Vector2(
			_rng.randf() * FLIT.size.x, _rng.randf() * FLIT.size.y)
		# Slight size spread keeps five of them from reading as one stamp.
		var base := _rng.randf_range(0.8, 1.15) * SIZE
		spr.scale = Vector2(base, base)
		spr.z_index = 2
		add_child(spr)
		_motes.append({
			"node": spr,
			"phase": _rng.randf() * TAU,
			"speed": _rng.randf_range(0.5, 0.9),
			"amp": _rng.randf_range(10.0, 22.0),
			"base": base,
		})


func _process(delta: float) -> void:
	# Positions advance with real frame time, so two captures of the same park
	# will not match frame for frame. Only the starting layout is seeded.
	var edge: Rect2 = FLIT.grow(-MARGIN)
	for m in _motes:
		m["phase"] += delta * m["speed"]
		var spr: Sprite2D = m["node"]
		var phase: float = m["phase"]
		var amp: float = m["amp"]
		var step := amp * STEP * delta
		var nx := clampf(spr.position.x + cos(phase * 1.7) * step, edge.position.x, edge.end.x)
		var ny := clampf(spr.position.y + sin(phase * 2.3) * step * 0.6, edge.position.y, edge.end.y)
		spr.position = Vector2(nx, ny)
		# Wings fold and open; at 24 px a horizontal squash is the whole flap.
		spr.scale.x = float(m["base"]) * (0.55 + 0.45 * absf(sin(phase * 7.0)))
