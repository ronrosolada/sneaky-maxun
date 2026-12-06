extends Node2D
## Foliage of trees that stand in front of the player.
##
## The park scenery is one canvas item, so the player (z_index 6) always drew on
## top of every tree and walking behind a trunk looked like walking over it. This
## layer sits above the characters and repaints only the trees whose base is
## nearer the camera than the player, which restores the depth order the
## reference art has without splitting scenery into per-object nodes.

var trees: Array[Dictionary] = []
var player_y := 0.0
var _tex: Texture2D = null


## Greater y is nearer the camera, so only these trees can hide Maxun.
static func occludes(tree_y: float, player_position_y: float) -> bool:
	return tree_y > player_position_y


func refresh(tree_list: Array[Dictionary], player_position_y: float) -> void:
	trees = tree_list
	player_y = player_position_y
	_tex = Art.tex("environment/tree_large.png")
	queue_redraw()


func _draw() -> void:
	if _tex == null:
		return
	for t in trees:
		var pos: Vector2 = t["pos"]
		if not occludes(pos.y, player_y):
			continue
		var r: float = t["radius"]
		var ts := clampf(r / 70.0, 0.45, 0.70)
		draw_texture_rect(_tex, Rect2(pos - Vector2(96, 175) * ts, Vector2(192, 192) * ts), false)
