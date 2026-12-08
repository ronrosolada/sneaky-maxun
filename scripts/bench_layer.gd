extends Node2D
class_name BenchLayer
## Foreground bench pass.
##
## The park is one canvas item, so every prop - benches included - drew below
## the player (z_index 6) and Maxun always stood "on top" of a bench even when
## his feet were behind it. The canopy layer solved the same problem for trees
## by repainting only what is in front of the character; this layer does it for
## benches (z_index 7: above the player, below the canopy at 8).
##
## Depth rule: a bench is in front of an actor when its foot line is nearer the
## camera, i.e. bench foot Y > actor foot Y. The tie is deterministic and keeps
## the actor on top (strict >), so two runs at identical feet always agree.
## The contact shadow never moves here: the base pass keeps it on the ground.

var benches: Array[Dictionary] = []
var player_foot := -INF
## Bitmask of which benches are currently in the foreground pass. The base
## canvas draws the complement, so a mask change is the only moment its cached
## `_draw()` output must be invalidated. Kept here so the park and this layer
## share one classification source.
var _mask := 0


static func in_front(bench_y: float, foot_y: float) -> bool:
	return bench_y > foot_y


func set_benches(list: Array[Dictionary]) -> void:
	benches = []
	for d in list:
		benches.append({
			"name": String(d.get("name", "bench")),
			"pos": d.get("pos", Vector2.ZERO),
			"anchor": d.get("anchor", Vector2.ZERO),
			"scale": float(d.get("scale", 1.0)),
			"sort_y": float(d.get("sort_y", 0.0)),
		})
	_mask = -1
	queue_redraw()


func refresh(foot_y: float) -> void:
	player_foot = foot_y
	var m := foreground_mask()
	if m != _mask:
		_mask = m
		queue_redraw()


## Which benches must repaint above the actor, one bit per entry in `benches`.
## The base pass uses this to decide what it omits, and the park compares the
## value before/after a sync to know whether its cached canvas went stale.
func foreground_mask() -> int:
	var m := 0
	for i in benches.size():
		if is_foreground(float(benches[i]["sort_y"])):
			m |= 1 << i
	return m


func is_foreground(bench_y: float) -> bool:
	return in_front(bench_y, player_foot)


func foreground_count() -> int:
	var n := 0
	for b in benches:
		if is_foreground(float(b["sort_y"])):
			n += 1
	return n


func _draw() -> void:
	for b in benches:
		if not is_foreground(float(b["sort_y"])):
			continue
		var tex := Art.tex("environment/%s.png" % String(b["name"]))
		if tex == null:
			continue
		var scale := float(b["scale"])
		var size := Vector2(tex.get_width(), tex.get_height()) * scale
		draw_texture_rect(tex, Rect2(Vector2(b["pos"]) - Vector2(b["anchor"]) * scale, size), false)
