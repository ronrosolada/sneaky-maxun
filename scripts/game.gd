extends Node2D
## Sneaky Maxun — vertical slice.
## A hand-built park: sneak, collect six acorns, then reach the gate.

const PlayerScript := preload("res://scripts/player.gd")
const GuardScript := preload("res://scripts/guard.gd")
const AcornScript := preload("res://scripts/acorn.gd")
const HudScript := preload("res://scripts/hud.gd")
const TouchScript := preload("res://scripts/touch_controls.gd")

const WORLD := Rect2(0, 0, 2200, 1500)
const SPAWN := Vector2(720, 1160)
const GATE_POS := Vector2(2070, 175)
const ACORN_TOTAL := 6

var player
var bushes: Array[Dictionary] = []
var walls: Array[Rect2] = []
var trees: Array[Dictionary] = []

var _rng := RandomNumberGenerator.new()
var _speckles := PackedVector2Array()
var _caught_timer := 0.0
var _gate_armed := false
var _phase_seen := ""


func _ready() -> void:
	Globals.reset()
	Globals.acorns_total = ACORN_TOTAL
	_rng.seed = 20261206

	_make_ground_detail()
	_build_walls()
	_build_trees()
	_build_bushes()
	_spawn_acorns()
	_spawn_player()
	_spawn_guards()
	_build_gate()
	_add_touch_controls()
	_add_hud()
	queue_redraw()


func _process(delta: float) -> void:
	if Globals.message_timer > 0.0:
		Globals.message_timer -= delta
		if Globals.message_timer <= 0.0:
			Globals.message = ""

	match Globals.phase:
		"collect", "escape":
			var any_seen := false
			for guard in get_tree().get_nodes_in_group("guards"):
				if guard.seen:
					any_seen = true
					break
			if not any_seen:
				Globals.alert = maxf(0.0, Globals.alert - delta * 0.38)
			if Globals.alert >= 1.0:
				_catch_player()
		"caught":
			_caught_timer -= delta
			if _caught_timer <= 0.0:
				_respawn()
		"won":
			if Globals.touch_interact or Input.is_key_pressed(KEY_R) or Input.is_key_pressed(KEY_ENTER):
				Globals.touch_interact = false
				get_tree().reload_current_scene()

	Globals.touch_interact = false

	if Globals.phase != _phase_seen:
		_phase_seen = Globals.phase
		queue_redraw()


func _catch_player() -> void:
	Globals.phase = "caught"
	Globals.message = ""
	_caught_timer = 1.25


func _respawn() -> void:
	Globals.alert = 0.0
	Globals.phase = "escape" if Globals.acorns >= ACORN_TOTAL else "collect"
	player.global_position = SPAWN
	player.invuln = 2.0
	Globals.message = ""
	_phase_seen = Globals.phase
	queue_redraw()


func _on_acorn_collected(_acorn: Node) -> void:
	Globals.acorns += 1
	if Globals.acorns >= ACORN_TOTAL and Globals.phase != "won":
		Globals.phase = "escape"
		Globals.message = "All six acorns! The gate is open."
		Globals.message_timer = 4.0
		_gate_armed = true
	queue_redraw()


func _on_gate_entered(body: Node2D) -> void:
	if body.is_in_group("player") and Globals.acorns >= ACORN_TOTAL and Globals.phase != "won":
		Globals.phase = "won"
		Globals.alert = 0.0
		Globals.message = ""
		queue_redraw()


func is_in_bush(pos: Vector2) -> bool:
	for bush in bushes:
		if pos.distance_to(bush["pos"]) <= float(bush["radius"]) * 0.85:
			return true
	return false


# --- world construction -------------------------------------------------

func _make_ground_detail() -> void:
	_speckles.clear()
	for i in 520:
		_speckles.append(Vector2(_rng.randf_range(20.0, WORLD.size.x - 20.0),
			_rng.randf_range(20.0, WORLD.size.y - 20.0)))


func _build_walls() -> void:
	_add_wall(Rect2(0, 0, WORLD.size.x, 40))
	_add_wall(Rect2(0, WORLD.size.y - 40, WORLD.size.x, 40))
	_add_wall(Rect2(0, 0, 40, WORLD.size.y))
	_add_wall(Rect2(WORLD.size.x - 40, 0, 40, WORLD.size.y))

	# Park furniture that also blocks sight lines.
	_add_wall(Rect2(620, 300, 36, 260))
	_add_wall(Rect2(1120, 760, 360, 36))
	_add_wall(Rect2(1500, 1080, 36, 300))
	_add_wall(Rect2(1700, 300, 300, 36))


func _add_wall(rect: Rect2) -> void:
	walls.append(rect)
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.position + rect.size * 0.5
	body.add_child(shape)
	add_child(body)


func _build_trees() -> void:
	var spots := [
		Vector2(320, 920), Vector2(950, 1250), Vector2(1080, 1040),
		Vector2(760, 360), Vector2(500, 180), Vector2(1180, 240),
		Vector2(1700, 800), Vector2(1900, 980), Vector2(1500, 1360),
		Vector2(400, 600), Vector2(860, 170), Vector2(1980, 500),
		Vector2(1300, 1200), Vector2(250, 300), Vector2(2050, 900),
		Vector2(880, 700),
	]
	for pos in spots:
		var radius := _rng.randf_range(34.0, 46.0)
		trees.append({"pos": pos, "radius": radius})
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 22.0
		shape.shape = circle
		shape.position = pos
		body.add_child(shape)
		add_child(body)


func _build_bushes() -> void:
	var spots := [
		{"pos": Vector2(430, 1210), "radius": 85.0},
		{"pos": Vector2(560, 1030), "radius": 78.0},
		{"pos": Vector2(900, 840), "radius": 92.0},
		{"pos": Vector2(1050, 1040), "radius": 78.0},
		{"pos": Vector2(1330, 720), "radius": 82.0},
		{"pos": Vector2(1545, 500), "radius": 78.0},
		{"pos": Vector2(1880, 1120), "radius": 90.0},
		{"pos": Vector2(1965, 760), "radius": 82.0},
		{"pos": Vector2(1265, 1370), "radius": 78.0},
		{"pos": Vector2(760, 1280), "radius": 78.0},
	]
	for b in spots:
		bushes.append(b)


func _spawn_acorns() -> void:
	var spots := [
		Vector2(430, 1210), Vector2(900, 840), Vector2(1050, 1040),
		Vector2(1545, 500), Vector2(1880, 1120), Vector2(1965, 760),
	]
	for pos in spots:
		var acorn := AcornScript.new()
		acorn.position = pos
		acorn.collected.connect(_on_acorn_collected)
		add_child(acorn)


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.global_position = SPAWN
	add_child(player)
	player.setup_camera(WORLD)

	# Dev/testing convenience: --player=x,y drops Maxun at a coordinate.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--player="):
			var parts: PackedStringArray = arg.trim_prefix("--player=").split(",")
			if parts.size() == 2:
				player.global_position = Vector2(float(parts[0]), float(parts[1]))


func _spawn_guards() -> void:
	var guard_a := GuardScript.new()
	guard_a.waypoints = [Vector2(700, 900), Vector2(1060, 900), Vector2(1060, 600), Vector2(700, 600)]
	guard_a.position = guard_a.waypoints[0]
	add_child(guard_a)

	var guard_b := GuardScript.new()
	guard_b.waypoints = [Vector2(1550, 760), Vector2(2000, 760), Vector2(2000, 380), Vector2(1550, 380)]
	guard_b.position = guard_b.waypoints[0]
	add_child(guard_b)


func _build_gate() -> void:
	var area := Area2D.new()
	area.position = GATE_POS
	area.collision_layer = 16
	area.collision_mask = 2
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 62.0
	shape.shape = circle
	area.add_child(shape)
	area.body_entered.connect(_on_gate_entered)
	add_child(area)


func _add_touch_controls() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 5
	add_child(canvas)
	var controls := TouchScript.new()
	canvas.add_child(controls)


func _add_hud() -> void:
	add_child(HudScript.new())


# --- ground and prop painting ------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, WORLD.size), Color(0.34, 0.49, 0.28))

	# Mown stripes.
	var stripe := 0
	var x := 40.0
	while x < WORLD.size.x - 40.0:
		if stripe % 2 == 0:
			draw_rect(Rect2(x, 40.0, 96.0, WORLD.size.y - 80.0), Color(0.36, 0.52, 0.30, 0.55))
		x += 96.0
		stripe += 1

	# Dirt path from spawn toward the gate.
	var path := PackedVector2Array([
		SPAWN, Vector2(640, 1020), Vector2(980, 930), Vector2(1140, 700),
		Vector2(1450, 640), Vector2(1620, 420), Vector2(1910, 300),
		Vector2(2070, 190),
	])
	draw_polyline(path, Color(0.43, 0.34, 0.22), 76.0, true)
	draw_polyline(path, Color(0.62, 0.50, 0.33), 62.0, true)
	for p in path:
		draw_circle(p, 31.0, Color(0.62, 0.50, 0.33))
		draw_circle(p, 24.0, Color(0.65, 0.53, 0.35, 0.65))

	# Grass speckles.
	for p in _speckles:
		draw_circle(p, 2.0, Color(0.28, 0.42, 0.22, 0.45))

	# Walls / fences.
	for rect in walls:
		draw_rect(rect, Color(0.28, 0.19, 0.11))
		draw_rect(rect.grow(-3.0), Color(0.52, 0.37, 0.21))
		if rect.size.x > rect.size.y:
			var px := rect.position.x + 12.0
			while px < rect.end.x - 6.0:
				draw_rect(Rect2(px, rect.position.y - 6.0, 6.0, rect.size.y + 12.0), Color(0.35, 0.24, 0.14))
				px += 44.0

	# Trees.
	for t in trees:
		var pos: Vector2 = t["pos"]
		var r: float = t["radius"]
		draw_circle(pos + Vector2(6, 10), r * 0.9, Color(0.08, 0.15, 0.07, 0.28))
		draw_circle(pos, r, Color(0.16, 0.36, 0.16))
		draw_circle(pos + Vector2(-r * 0.2, -r * 0.2), r * 0.72, Color(0.20, 0.44, 0.20))
		draw_circle(pos + Vector2(-r * 0.35, -r * 0.3), r * 0.45, Color(0.26, 0.52, 0.24))

	# Bushes (cover).
	for b in bushes:
		var pos: Vector2 = b["pos"]
		var r: float = b["radius"]
		draw_circle(pos + Vector2(4, 8), r, Color(0.07, 0.15, 0.07, 0.30))
		draw_circle(pos, r, Color(0.16, 0.34, 0.15, 0.94))
		draw_circle(pos + Vector2(-r * 0.30, -r * 0.18), r * 0.66, Color(0.20, 0.42, 0.19, 0.95))
		draw_circle(pos + Vector2(r * 0.28, -r * 0.12), r * 0.55, Color(0.18, 0.39, 0.17, 0.95))
		for i in 5:
			var a := TAU * float(i) / 5.0 + 0.4
			draw_circle(pos + Vector2(cos(a), sin(a)) * r * 0.55, 2.4, Color(0.33, 0.55, 0.26, 0.7))

	# Gate.
	var can_escape := Globals.acorns >= ACORN_TOTAL
	var glow := Color(0.35, 0.95, 0.45, 0.22) if can_escape else Color(0.9, 0.85, 0.45, 0.10)
	draw_circle(GATE_POS + Vector2(0, 20), 78.0, glow)
	draw_rect(Rect2(GATE_POS.x - 58, GATE_POS.y - 54, 14, 96), Color(0.34, 0.23, 0.13))
	draw_rect(Rect2(GATE_POS.x + 44, GATE_POS.y - 54, 14, 96), Color(0.34, 0.23, 0.13))
	draw_rect(Rect2(GATE_POS.x - 64, GATE_POS.y - 62, 128, 14), Color(0.42, 0.29, 0.16))
	for i in 4:
		draw_rect(Rect2(GATE_POS.x - 42 + i * 22, GATE_POS.y - 40, 8, 76), Color(0.50, 0.36, 0.20))
	draw_string(ThemeDB.fallback_font, GATE_POS + Vector2(-55, -74), "EXIT",
		HORIZONTAL_ALIGNMENT_CENTER, 110, 22, Color(1.0, 0.95, 0.75))