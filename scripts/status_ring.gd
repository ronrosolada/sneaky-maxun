extends Node2D
## Stance cue (crouch / hidden ring) for the player.
##
## It lives on its own canvas instead of inside the player's _draw so that it can
## sit above the scenery overlay: hiding inside a bush now paints the foliage over
## Maxun, and the cue that says "you are hidden" must not be buried with him.

var sneak := false
var is_hidden := false
var radius := 50.0
var width := 4.0


func refresh(sneaking: bool, hidden: bool) -> void:
	if sneak == sneaking and is_hidden == hidden:
		return
	sneak = sneaking
	is_hidden = hidden
	queue_redraw()


func _draw() -> void:
	if sneak:
		var ring := Color(0.58, 0.92, 0.55, 0.85 if is_hidden else 0.70)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, ring, width)
	elif is_hidden:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.62, 0.95, 0.60, 0.60), width)
