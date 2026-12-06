extends Node2D
## Scenery that must draw above the characters.
##
## The park is one canvas item, so the player (z_index 6) always drew on top of
## every tree and bush: walking behind a trunk looked like walking over it, and
## crouching inside cover left Maxun fully visible on top of the leaves. This
## layer sits above the characters and repaints only what is in front of them.

const BUSH_COVER := 0.85
const BUSH_ALPHA := 0.92

var trees: Array[Dictionary] = []
var bushes: Array[Dictionary] = []
var player_position := Vector2.ZERO
var _tree_tex: Texture2D = null
var _bush_tex: Texture2D = null


## Greater y is nearer the camera, so only these trees can hide Maxun.
static func occludes(tree_y: float, player_y: float) -> bool:
	return tree_y > player_y


## A bush covers the character once he is inside it, which is what makes
## crouching in cover read as hiding rather than standing in the foliage.
static func covers(bush_position: Vector2, bush_radius: float, player: Vector2) -> bool:
	return player.distance_to(bush_position) <= bush_radius * BUSH_COVER


func refresh(tree_list: Array[Dictionary], bush_list: Array[Dictionary], player_at: Vector2) -> void:
	trees = tree_list
	bushes = bush_list
	player_position = player_at
	_tree_tex = Art.tex("environment/tree_large.png")
	_bush_tex = Art.tex("environment/bush_large.png")
	queue_redraw()


func _draw() -> void:
	if _tree_tex == null or _bush_tex == null:
		return
	for t in trees:
		var pos: Vector2 = t["pos"]
		if not occludes(pos.y, player_position.y):
			continue
		var r: float = t["radius"]
		var ts := clampf(r / 70.0, 0.45, 0.70)
		draw_texture_rect(_tree_tex, Rect2(pos - Vector2(96, 175) * ts, Vector2(192, 192) * ts), false)
	for b in bushes:
		var bush_pos: Vector2 = b["pos"]
		var radius: float = b["radius"]
		if not covers(bush_pos, radius, player_position):
			continue
		var bs := clampf(radius / 78.0, 0.9, 1.15)
		var rect := Rect2(bush_pos - Vector2(72, 104) * bs, Vector2(144, 128) * bs)
		draw_texture_rect(_bush_tex, rect, false, Color(1, 1, 1, BUSH_ALPHA))
