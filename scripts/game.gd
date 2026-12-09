extends Node2D
## Sneaky Maxun — vertical slice.
## A hand-built park: sneak, collect six acorns, then reach the gate.

## Contact shadows sit under the light band the art assumes: stacking a core and
## two passes at full strength read as a dark halo, not contact.
const SHADOW_CORE_A := 0.12
const SHADOW_PASS_A := 0.38

## Crown sprites: same trunk, cell and light direction, different silhouette.
const TREE_VARIANTS: Array[String] = ["tree_large", "tree_large_b", "tree_large_c"]

## Width and alpha of the ramp strokes that carry the path edge out into the
## grass. The widest band is the faintest, so the track reads as worn in.
const PATH_EDGE_RAMP := [[58.0, 0.30], [56.0, 0.52], [54.0, 0.74], [52.0, 0.90]]
## Half-widths of the track: the dark rim is one px wider than the sand, and the
## texture band (PATH_BAND_H) sits inside the sand.
const PATH_TRACK_HALF := 24.0
const PATH_RIM_HALF := 25.0
## The path tile is 64px: transparent rows 0-12, a 5px rim at 13-17 and 46-50,
## and the 28px sand body at rows 18-45. Stamps paint only the body.
const PATH_BAND_H := 38.0
const PATH_TILE_BODY_Y := 18.0
const PATH_TILE_BODY_H := 28.0
## Length of one ragged verge run, and how much of a run may fall away to lawn.
const VERGE_RUN := 26.0

## The lawn carries texture, never detail: these stay subordinate to the actors.
const LAWN_SPECK_INK := Color(0.282, 0.392, 0.220, 0.24)
const LAWN_SPECK_R := 1.4
const FLOWER_SCALE := 0.52
## Mown stripes across the lawn: wide enough to read at a glance, faint enough
## that a guard, a cone or the player always wins the contrast.
const MOWN_PERIOD := 172.0
const MOWN_ALPHA := 0.115

const PICNIC_PATCH_POS := Vector2(1680, 1200)
const PlayerScript := preload("res://scripts/player.gd")
const GuardScript := preload("res://scripts/guard.gd")
const BenchLayerScript := preload("res://scripts/bench_layer.gd")

## Where the first ranger stands; the --conecheck pose is measured from here.
var _guard_a_mark := Vector2.ZERO
## The ranger himself, kept for capture instrumentation only.
var _guard_a_ref: Node2D = null
var _conecheck_struck := false
const AcornScript := preload("res://scripts/acorn.gd")
const HudScript := preload("res://scripts/hud.gd")
const TouchScript := preload("res://scripts/touch_controls.gd")
const TitleScript := preload("res://scripts/title_screen.gd")
const CanopyScript := preload("res://scripts/canopy.gd")
const ProgressScript := preload("res://scripts/progress.gd")
const CampgroundScript := preload("res://scripts/campground_quest.gd")

const WORLD := Rect2(0, 0, 2200, 1500)
const SPAWN := Vector2(720, 1160)
const GATE_POS := Vector2(2070, 240)
## Aliased, not restated: Progress owns the park's slot count so the journal,
## the spawn loop and the HUD can never disagree about how many acorns exist.
const ACORN_TOTAL := ProgressScript.PARK_ACORN_SLOT_COUNT

var player
var _canopy
var _bench_layer
## Foreground-bench mask as of the last base-canvas draw. A change is the only
## thing that makes the park's cached `_draw()` output stale; ordinary movement
## within one side of a foot line must not repaint the whole park.
var _bench_mask := -1
## Diagnostic counter: how many times a crossing invalidated the base canvas.
var bench_base_redraws := 0
var _ambient: Ambient
var _sun: SunGrade
var _canopy_y := -1.0
var bushes: Array[Dictionary] = []
var walls: Array[Rect2] = []
var trees: Array[Dictionary] = []

var _rng := RandomNumberGenerator.new()
var _speckles := PackedVector2Array()
var _flowers := PackedVector2Array()
var _grass_tiles: Array[Dictionary] = []
var _props: Array[Dictionary] = []
var _picnic_patch: ArrayMesh

var _caught_timer := 0.0
## True when running under the screenshot hook; end states must hold still.
var _capture_mode := false
var _forced_alert := -1.0
var _sfx: Sfx
var _alert_announced := false
var _back_busy := false
var _phase_seen := ""
var _back_layer: CanvasLayer = null
var _back_button: Button = null
var _campground: Node2D
## True only for the dev-only --show-title boot. While the legacy card is up
## and unstarted, the park's own exit button stays hidden: the card owns the screen.
var _legacy_title := false


func _ready() -> void:
	# Android dims the panel after a minute of sitting still, which is exactly
	# what sneaking looks like. Hold the screen on for the whole session.
	if DisplayServer.has_method("screen_set_keep_on"):
		DisplayServer.screen_set_keep_on(true)

	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	Globals.reset()
	Globals.acorns_total = ACORN_TOTAL
	_rng.seed = 20261206

	_make_ground_detail()
	_build_walls()
	_build_trees()
	_build_bushes()
	_build_props()
	_spawn_acorns()
	# Life: the park never sits perfectly still in the game this one is measured
	# against. Butterflies are below every gameplay element, so they can only add.
	_ambient = Ambient.new()
	_ambient.name = "Ambient"
	add_child(_ambient)
	# Light from one side, or the whole park reads as an evenly lit diagram.
	# The path quads run u with distance, so the tile has to wrap rather than
	# clamp at the right edge of its cell.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_sun = SunGrade.new()
	_sun.name = "SunGrade"
	add_child(_sun)
	_spawn_player()
	_spawn_guards()
	_sfx = Sfx.new()
	add_child(_sfx)
	_build_gate()
	_add_touch_controls()
	_add_hud()
	_add_title_screen()
	# Added after the title screen so _legacy_title is known when the button
	# is created: the dev-only card stays the only thing on screen until play.
	_add_back_button()
	_campground = CampgroundScript.new()
	_campground.name = "CampgroundQuest"
	add_child(_campground)
	_campground.setup(player)
	_campground.set_park_active(not _legacy_title)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_capture_mode = true
		if arg.begins_with("--daytime="):
			Globals.debug_day_time = clampf(float(arg.trim_prefix("--daytime=")), 0.0, 1.0)
	_apply_phase_override()
	queue_redraw()


## `-- --phase=won|caught|escape` forces an end state so the result panels can be
## captured and reviewed without having to actually escape or get spotted.
func _apply_phase_override() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--phase="):
			continue
		apply_phase_state(arg.get_slice("=", 1))


## Puts the game into a named end state using the same bookkeeping as real play.
func apply_phase_state(want: String) -> void:
	match want:
		"won":
			Globals.phase = "won"
			# A preview card should look like the real one, totals included.
			if Globals.summary_line == "":
				Globals.summary_line = Globals.run_summary([])
		"caught":
			# Real capture sets this timer; leaving it at 0 respawns on frame one.
			_catch_player()
		"escape":
			# The collection handler increments once before arming the gate.
			Globals.acorns = ACORN_TOTAL - 1
			_on_acorn_collected(null)


## The --conecheck stance can only be struck once the ranger and Maxun both
## exist, which is after _ready, so it lands on the first frame instead.
func _strike_conecheck_pose() -> void:
	if not Globals.debug_conecheck or _conecheck_struck:
		return
	if _guard_a_ref == null or player == null:
		return
	_conecheck_struck = true
	player.global_position = _guard_a_ref.global_position + Vector2(0, 150)
	var xf: Transform2D = get_viewport().get_canvas_transform()
	var g: Vector2 = _guard_a_ref.global_position
	print("CONEDBG guard_world=%s guard_screen=%s inside150_screen=%s rot=%.3f" % [
		g, xf * g, xf * (g + Vector2(0, 150)), _guard_a_ref.rotation])


func _process(delta: float) -> void:
	# R0-C: the legacy card pauses the tree, so while it owns the screen this
	# never runs; the moment play starts (card tapped, or the card never
	# shown) the park's own exit button appears.
	if _legacy_title and _back_button != null:
		var card = get_tree().get_first_node_in_group("title")
		_back_button.visible = card == null or card.is_started()
		_campground.set_park_active(_back_button.visible)
	_strike_conecheck_pose()
	# The day moves only while the run is live. A capture or a test that pinned
	# the clock must render the same light on every run.
	if Globals.phase in ["collect", "escape"] or Globals.debug_day_time >= 0.0:
		Globals.advance_day(delta)
	if _sun:
		_sun.set_day(Globals.day_time)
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
			if _forced_alert >= 0.0:
				Globals.alert = _forced_alert
			# A stealth game needs to be heard as well as seen: one cue as a
			# ranger starts to notice, and it re-arms only once the alert drops.
			var alerting := Globals.alert > 0.45
			if alerting and not _alert_announced:
				_sfx.play("alert", 1.0, -7.0)
			_alert_announced = alerting
			if Globals.alert >= 1.0:
				_catch_player()
		"caught":
			_tick_caught(delta)
		"won":
			# Replay is a fresh attempt, not a completion: route it through
			# the same router as every other navigation (save first, deferred
			# swap), and keep record_run() out of it - a replayed run never
			# counts as a win.
			if Globals.touch_interact or Input.is_key_pressed(KEY_R) or Input.is_key_pressed(KEY_ENTER):
				Globals.touch_interact = false
				Globals.request_zone("park")

	Globals.touch_interact = false

	if _canopy and player:
		if absf(player.global_position.y - _canopy_y) > 0.5:
			_canopy_y = player.global_position.y
			_canopy.refresh(trees, bushes, player.global_position + Vector2(0, player.FEET_OFFSET))
	sync_bench_layer()

	if Globals.phase != _phase_seen:
		_phase_seen = Globals.phase
		queue_redraw()


## The capture harness shoots tens of frames in, which on a software renderer is
## several seconds of game time; a capture run has to hold the caught state or
## the panel is already gone when the shot lands.
func _tick_caught(delta: float) -> void:
	if _capture_mode:
		return
	_caught_timer -= delta
	if _caught_timer <= 0.0:
		_respawn()


func _catch_player() -> void:
	Globals.phase = "caught"
	_campground.cancel_lantern_attempt()
	_sfx.play("caught", 1.0, -5.0)
	if player != null:
		player.shake(6.0, 0.22)
	Globals.message = ""
	_caught_timer = 1.25


func _respawn() -> void:
	# After a respawn the alert is back at zero, so its cue must be re-armed.
	_alert_announced = false
	if _sfx != null:
		_sfx.reset()
	Globals.alert = 0.0
	Globals.phase = "escape" if Globals.acorns >= ACORN_TOTAL else "collect"
	player.global_position = SPAWN
	player.invuln = 2.0
	Globals.message = ""
	_phase_seen = Globals.phase
	queue_redraw()


func _on_acorn_collected(acorn: Node) -> void:
	Globals.acorns += 1
	if acorn != null and acorn.has_meta("slot") and Globals.phase in ["collect", "escape"]:
		Globals.note_pickup(int(acorn.get_meta("slot")))
	# Slight pitch jitter so six pickups in a row don't sound like one sample.
	_sfx.play("pickup", randf_range(0.97, 1.06))
	if Globals.acorns >= ACORN_TOTAL and Globals.phase != "won":
		Globals.phase = "escape"
		Globals.message = "All six acorns!\nThe gate is open."
		Globals.message_timer = 4.0
	queue_redraw()


## The open gate is its own sprite: the leaves swing flat back against the posts,
## so a player holding all six acorns can see the way out has actually opened
## instead of reading the same fence plus a message.
func gate_texture_path(can_escape: bool) -> String:
	return "environment/exit_gate_open.png" if can_escape else "environment/exit_gate.png"


func _on_gate_entered(body: Node2D) -> void:
	if body.is_in_group("player") and Globals.acorns >= ACORN_TOTAL and Globals.phase != "won":
		Globals.phase = "won"
		Globals.summary_line = Globals.run_summary(Globals.record_run(Globals.run_time, true))
		Globals.alert = 0.0
		Globals.message = ""
		_sfx.play("escape", 1.0, -4.0)
		queue_redraw()


func is_in_bush(pos: Vector2) -> bool:
	for bush in bushes:
		if pos.distance_to(bush["pos"]) <= float(bush["radius"]) * 0.85:
			return true
	return false


# --- world construction -------------------------------------------------

func _make_ground_detail() -> void:
	_speckles.clear()
	_flowers.clear()
	for i in 520:
		_speckles.append(Vector2(_rng.randf_range(20.0, WORLD.size.x - 20.0),
			_rng.randf_range(20.0, WORLD.size.y - 20.0)))
	for i in 34:
		_flowers.append(Vector2(_rng.randf_range(70.0, WORLD.size.x - 70.0),
			_rng.randf_range(70.0, WORLD.size.y - 70.0)))
	# Soft-edged grass variant stamps scattered off the tile grid in two size
	# tiers. The old single 0.7-1.7 tier plus the rotated magnified overlay
	# passes in _draw() is what read as tile-aligned rectangles; the stamps
	# themselves were never the problem, the fixed-size repetition was. One
	# stamp in three now lands in a 1.9-2.8 tier so the mid-scale mottling
	# breaks the 64 px rhythm, and every stamp is a feathered *_soft variant
	# with no outline. Deterministic: same seed, same frames.
	_grass_tiles.clear()
	var trng := RandomNumberGenerator.new()
	trng.seed = 7719
	# Roughly one variant patch per 12k px^2 of lawn. The old fixed 190 left the
	# 64px base tile's facet joins clearly visible between them.
	var area := WORLD.size.x * WORLD.size.y
	for i in int(area / 12000.0):
		# One stamp in three gets the large soft tier; the rest keep the
		# original size so the field holds its fine grain.
		var lo := 0.7
		var hi := 1.7
		if i % 3 == 2:
			lo = 1.9
			hi = 2.8
		_grass_tiles.append({
			"pos": Vector2(
				trng.randf_range(60.0, WORLD.size.x - 60.0),
				trng.randf_range(60.0, WORLD.size.y - 60.0)),
			"which": trng.randi_range(0, 1),
			"size": trng.randf_range(lo, hi),
			"rot": trng.randf_range(-PI, PI),
		})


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


## The four planted beds: centre, spread, spin and mix. Each carries its own mix
## and its own rotation into the offset ring — all four used to cycle one list in
## one order, so every bench wore the same planting stamped twice. A bench should
## sit in its own garden, not a copy of the last one. Fixed numbers, never RNG:
## the beds have to stay reviewable and identical in every capture.
func bed_layout() -> Array:
	return [
		[Vector2(350, 860), 1.0, 0, ["flowers_01", "flowers_01", "grass_02_soft", "rock_01"]],
		[Vector2(1440, 880), 1.0, 7, ["rock_01", "grass_02_soft", "flowers_01", "grass_02_soft"]],
		[Vector2(860, 1060), 0.9, 3, ["flowers_01", "grass_02_soft", "flowers_01", "flowers_01"]],
		[Vector2(470, 1130), 0.9, 11, ["rock_01", "rock_01", "grass_02_soft", "flowers_01"]],
	]


func _build_props() -> void:
	# Static park dressing from the pilot pack. Placed off the main path.
	_props = [
		{"name": "park_sign", "pos": Vector2(470, 1130), "anchor": Vector2(64, 120), "scale": 0.95, "sort_y": 1130.0},
		{"name": "bench", "pos": Vector2(350, 860), "anchor": Vector2(64, 93), "scale": 1.0, "sort_y": 860.0},
		{"name": "bench", "pos": Vector2(1440, 880), "anchor": Vector2(64, 93), "scale": 1.0, "sort_y": 880.0},
		{"name": "lamp_post", "pos": Vector2(860, 1060), "anchor": Vector2(32, 171), "scale": 0.95, "sort_y": 1060.0},
		{"name": "lamp_post", "pos": Vector2(1800, 640), "anchor": Vector2(32, 171), "scale": 0.95, "sort_y": 640.0},
		{"name": "picnic_table", "pos": Vector2(1650, 1180), "anchor": Vector2(96, 110), "scale": 1.0, "sort_y": 1180.0},
		{"name": "radio", "pos": Vector2(1650, 1116), "anchor": Vector2(32, 57), "scale": 0.5, "sort_y": 1180.1},
		{"name": "basket", "pos": Vector2(1492, 1210), "anchor": Vector2(32, 60), "scale": 0.9, "sort_y": 1210.0},
		{"name": "cooler", "pos": Vector2(1762, 1200), "anchor": Vector2(32, 59), "scale": 0.9, "sort_y": 1200.0},
		# V2b #10: the standalone rock used to sit at (280,1330), directly under
		# the touch joystick's default-capture halo (screen 150,H-150 r93 -> world
		# (230,1350) with the camera bottom-clamped at spawn, both 720 and 854).
		# Shifted right onto open grass: decorative art only, no collider, still
		# off the path spine and clear of the bottom fence run.
		{"name": "rock_01", "pos": Vector2(420, 1330), "anchor": Vector2(32, 56), "scale": 1.0, "sort_y": 1330.0},
		{"name": "stump", "pos": Vector2(1140, 1290), "anchor": Vector2(36, 58), "scale": 1.0, "sort_y": 1290.0},
		{"name": "log", "pos": Vector2(1870, 1300), "anchor": Vector2(64, 61), "scale": 0.9, "sort_y": 1300.0},
	]
	# The level read as scattered objects on an open lawn because props sat in
	# isolation with nothing between them. Ring each furnished spot with smaller
	# dressing so the furniture sits in a made bed instead of on bare grass. The
	# bed offsets are fixed, not random, so the layout stays reviewable.
	var beds := bed_layout()
	# grass_01 has a fully opaque 64x64 border, so at bed sizes it stamps visible
	# squares. Only soft-alpha art goes in the beds, which is why every mix above
	# is flowers, rock and grass_02_soft and nothing else.
	# Two rings: an inner scatter and a wider one, so a bed reaches out far enough
	# to read as planting instead of a handful of dots by the legs.
	var bed_offsets := [
		Vector2(-58, 18), Vector2(62, 26), Vector2(-40, -30), Vector2(48, -26),
		Vector2(-76, -8), Vector2(84, 6), Vector2(-18, 34), Vector2(22, 40),
		Vector2(-118, 42), Vector2(126, 30), Vector2(-96, -58), Vector2(104, -52),
		Vector2(-142, -12), Vector2(148, 14), Vector2(-30, 70), Vector2(44, 78),
		Vector2(-160, 48), Vector2(166, 56),
	]
	for bed in beds:
		var centre: Vector2 = bed[0]
		var spread: float = bed[1]
		var spin: int = bed[2]
		var mix: Array = bed[3]
		for i in bed_offsets.size():
			var nm: String = mix[i % mix.size()]
			var ring: Vector2 = bed_offsets[(i + spin) % bed_offsets.size()]
			var off: Vector2 = Vector2(ring.x * spread, ring.y * spread)
			# Flowers and tufts sit at 1x so the beds gain detail, not more noise.
			# Outer-ring items shrink, so the bed fades away instead of ending on a
			# hard ring of same-size props.
			var sc := (0.62 if nm.begins_with("flowers") else 0.55) * (1.0 if i < 8 else 0.72)
			_props.append({
				"name": nm, "pos": centre + off,
				"anchor": Vector2(32, 56), "scale": sc,
				"sort_y": centre.y + off.y,
			})
	_props.sort_custom(func(a, b): return float(a["sort_y"]) < float(b["sort_y"]))


func _spawn_acorns() -> void:
	var spots := [
		Vector2(430, 1210), Vector2(900, 840), Vector2(1050, 1040),
		Vector2(1545, 500), Vector2(1880, 1120), Vector2(1965, 760),
	]
	for i in spots.size():
		var acorn := AcornScript.new()
		acorn.position = spots[i]
		acorn.set_meta("slot", i)
		acorn.collected.connect(_on_acorn_collected)
		add_child(acorn)


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.global_position = SPAWN
	add_child(player)
	player.setup_camera(WORLD)

	# Dev/testing convenience: --player=x,y drops Maxun at a coordinate.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--alert="):
			_forced_alert = clampf(arg.trim_prefix("--alert=").to_float(), 0.0, 0.99)
		if arg == "--freeze":
			Globals.debug_freeze = true
		if arg == "--conecheck":
			Globals.debug_conecheck = true
			Globals.debug_freeze = true
		if arg.begins_with("--acorns="):
			Globals.acorns = clampi(arg.trim_prefix("--acorns=").to_int(), 0, ACORN_TOTAL)
		if arg.begins_with("--player="):
			var parts: PackedStringArray = arg.trim_prefix("--player=").split(",")
			if parts.size() == 2:
				player.global_position = Vector2(float(parts[0]), float(parts[1]))


	# Trees nearer the camera than Maxun repaint above him, so trunks occlude
	# the character instead of the character sliding over the canopy.
	_canopy = CanopyScript.new()
	_canopy.z_index = 8
	add_child(_canopy)
	_canopy_y = player.global_position.y
	_canopy.refresh(trees, bushes, player.global_position + Vector2(0, player.FEET_OFFSET))

	# Benches repaint above Maxun when his feet are behind theirs, so a bench
	# occludes him instead of him standing on the seat. Sits between the player
	# (6) and the canopy (8); the shadow stays in the base pass.
	_bench_layer = BenchLayerScript.new()
	_bench_layer.z_index = 7
	add_child(_bench_layer)
	_bench_layer.set_benches(_bench_props())
	_bench_layer.refresh(player.global_position.y + player.FEET_OFFSET)
	_bench_mask = _bench_layer.foreground_mask()


## Bench entries from the static prop list, shared by the base pass (which
## keeps their shadows) and the foreground pass (which repaints their bodies).
func _bench_props() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in _props:
		if String(d["name"]) == "bench":
			out.append(d)
	return out


func sync_bench_layer() -> void:
	if _bench_layer == null or player == null:
		return
	_bench_layer.refresh(player.global_position.y + player.FEET_OFFSET)
	var mask: int = _bench_layer.foreground_mask()
	if mask != _bench_mask:
		# The base pass conditionally omits foreground bench bodies. Godot
		# caches this node's _draw() commands, so when the actor crosses a
		# bench foot line the cached canvas is stale: a bench that just left
		# the foreground pass would vanish, and one that just entered could
		# double-composite. Invalidate once per classification change only.
		_bench_mask = mask
		bench_base_redraws += 1
		queue_redraw()


func _spawn_guards() -> void:
	var guard_a := GuardScript.new()
	guard_a.waypoints = [Vector2(700, 900), Vector2(1060, 900), Vector2(1060, 600), Vector2(700, 600)]
	guard_a.position = guard_a.waypoints[0]
	add_child(guard_a)
	_guard_a_mark = guard_a.position
	_guard_a_ref = guard_a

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
	canvas.layer = 20
	add_child(canvas)
	var controls := TouchScript.new()
	canvas.add_child(controls)


func _add_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)
	canvas.add_child(HudScript.new())


## The park's one visible exit. It rides its own CanvasLayer ABOVE the touch
## controls (layer 20, full-screen STOP), so the button stays tappable over
## the joystick/sneak layer; layer 25 keeps it under the legacy title card
## (30) as well. Top-right, below the clock column: clear of the HUD widgets,
## the end card and both touch zones, with a 16 px safe margin and a 52 px
## target - >= 48 logical px at 1280x720 and 1280x854.
func _add_back_button() -> void:
	_back_layer = CanvasLayer.new()
	_back_layer.name = "BackToHubLayer"
	_back_layer.layer = 25
	add_child(_back_layer)
	_back_button = Button.new()
	_back_button.name = "BackToHubButton"
	_back_button.text = "BACK TO HUB"
	_back_button.focus_mode = Control.FOCUS_NONE
	_back_button.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.97, 0.93, 0.80, 0.93)
	style.set_corner_radius_all(7)
	style.border_color = Color(0.31, 0.23, 0.15, 0.85)
	style.set_border_width_all(2)
	style.shadow_color = Color(0.10, 0.08, 0.05, 0.22)
	style.shadow_size = 3
	_back_button.add_theme_stylebox_override("normal", style)
	var hot: StyleBoxFlat = style.duplicate()
	hot.bg_color = Color(1.0, 0.96, 0.84, 1.0)
	_back_button.add_theme_stylebox_override("hover", hot)
	_back_button.add_theme_stylebox_override("pressed", hot)
	_back_button.add_theme_font_size_override("font_size", 20)
	_back_button.add_theme_color_override("font_color", Color(0.24, 0.18, 0.11, 1.0))
	_back_button.anchor_left = 1.0
	_back_button.anchor_right = 1.0
	_back_button.offset_left = -216.0
	_back_button.offset_right = -16.0
	_back_button.offset_top = 70.0
	_back_button.offset_bottom = 122.0
	_back_button.pressed.connect(_on_back_to_hub_pressed)
	_back_layer.add_child(_back_button)
	# While the legacy card (dev-only) is up and unstarted it owns the whole
	# screen; the park button only appears once play has actually started.
	_back_button.visible = not _legacy_title


## What back means now: the park is a zone you can leave, so back routes home
## through the router. The one exception is the legacy title card (dev-only
## --show-title): an UNSTARTED card still quits, exactly as it always did. A
## started card is no longer special - the run simply ends by routing home,
## and the next park _ready() resets attempt state. This replaces the old
## "mid-run back reloads the park behind the title card" behaviour: the card
## is a dev-only relic now, so back in a live park simply leaves.
func back_action() -> String:
	var card := get_tree().get_first_node_in_group("title")
	if card != null and not card.is_started():
		return "quit"
	return "hub"


## One handler for all three back inputs: the BACK TO HUB button, Esc /
## ui_cancel, and the Android go-back notification. Every live park phase
## leaves through the router (save first, then the deferred swap); back never
## quits or reloads the park outside the legacy unstarted overlay.
func _handle_back() -> void:
	# Android can deliver both the button and the key for one press; the
	# guard makes the second delivery a no-op.
	if _back_busy:
		return
	if back_action() == "quit":
		_back_busy = true
		get_tree().quit()
		return
	# A refused route (e.g. the save failed) must not clear run state or
	# advance the ledger: stay in the park, keep the button pressable, and
	# let the next press retry. The next park _ready() resets attempt state.
	if Globals.request_zone("hub"):
		_back_busy = true


func _on_back_to_hub_pressed() -> void:
	# The button joins Esc and the Android go-back in the single handler, so
	# all three exits behave identically in every live phase.
	_handle_back()


## Clear everything a fresh run owns. The suite's walk helpers call it
## directly; the back path never does - a refused route keeps every bit of
## state, and the next park _ready() runs the Globals reset for a fresh attempt.
func reset_run_state() -> void:
	Globals.acorns = 0
	Globals.alert = 0.0
	Globals.phase = "collect"
	Globals.message = ""
	_alert_announced = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_handle_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back()


func _add_title_screen() -> void:
	# R0-B: the hub is the entry screen now, so the legacy title card is no
	# longer part of a normal boot - it is reachable only when explicitly
	# asked for with --show-title. PLAY and the debug boots land straight in
	# the park with no card in between.
	if not ("--show-title" in OS.get_cmdline_user_args()):
		return
	add_child(TitleScript.new())
	# R0-C: flag the dev-only card so _add_back_button() starts the park exit
	# hidden; the _process() gate reveals it only once play has begun (the card
	# pauses the tree while it is up, so the gate cannot run until then anyway).
	_legacy_title = true


# --- ground and prop painting ------------------------------------------

## The picnic corner needs one unmistakable anchor: the table, basket and cooler
## read as scattered props on lawn until the ground says "someone maintains this
## spot". A mown sward does that — short, even grass around the furniture, the
## way a park keeps a picnic clearing cut — and it groups the props visually
## without moving a single collider. Fixed numbers, never RNG.
func picnic_clearing() -> Array:
	return [
		{"size": Vector2(560.0, 366.0), "ink": Color(0.64, 0.80, 0.38, 0.22)},
		{"size": Vector2(380.0, 236.0), "ink": Color(0.68, 0.83, 0.42, 0.15)},
	]


# One deterministic, feathered patch; shared geometry is inspectable by tests.
func picnic_patch_mesh() -> ArrayMesh:
	if _picnic_patch != null:
		return _picnic_patch
	var vertices := PackedVector3Array([Vector3.ZERO])
	var colors := PackedColorArray([Color("a28b56", 0.26)])
	var indices := PackedInt32Array()
	for ring in [0.55, 1.0]:
		for i in range(32):
			var angle := TAU * float(i) / 32.0
			var irregular := 0.97 + 0.03 * sin(angle * 3.0 + 0.4)
			vertices.append(Vector3(cos(angle) * 140.0, sin(angle) * 70.0, 0.0) * ring * irregular)
			colors.append(Color("a28b56", 0.26 if ring < 1.0 else 0.0))
	for i in range(32):
		var a := 1 + i
		var b := 1 + (i + 1) % 32
		indices.append_array(PackedInt32Array([0, a, b, a, a + 32, b + 32, a, b + 32, b]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	_picnic_patch = ArrayMesh.new()
	_picnic_patch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _picnic_patch


func path_spine() -> PackedVector2Array:
	return PackedVector2Array([
		SPAWN, Vector2(640, 1020), Vector2(980, 930), Vector2(1140, 700),
		Vector2(1450, 640), Vector2(1620, 420), Vector2(1910, 330),
		Vector2(2070, 250),
	])
	# The elbow art is a hard 90-degree square corner, but the spine's bends are
	# all much shallower (~140 degrees), so a corner tile can never sit flush in
	# one. Rounding the spine into a curve instead lets the straight tiles follow
	# the turn and drops the corner art entirely.


func path_geometry() -> PackedVector2Array:
		# 7 passes, not more: Chaikin doubles the point count each time, so 10 passes
	# lands ~8k points with sub-pixel segments whose direction is float noise —
	# the bend check reads that as a 72-degree corner.
	return _smooth(path_spine(), 7)


## Half the walkable trail width, straight from the edge ramp that draws it, so
## anything that reasons about "on the trail" cannot drift from the artwork.
## The trailhead where walkers bunch before setting off. A route that begins at
## a clean-cut edge reads as a strip someone laid down; at a real trailhead the
## dirt spreads past the path edges and the grass thins. Fixed numbers, never RNG:
## every capture has to show the same wear.
func trailhead_wear() -> Array:
	var spine := path_spine()
	var origin := spine[0]
	var along := (spine[1] - spine[0]).normalized()
	var side := Vector2(-along.y, along.x)
	var patches: Array = []
	# side offset, along offset, radius across, radius along, ink
	var specs := [
		[Vector2(0, 14), 76.0, 46.0, 0.34],
		[Vector2(38, -12), 54.0, 30.0, 0.28],
		[Vector2(-42, 20), 48.0, 27.0, 0.26],
		[Vector2(12, 44), 42.0, 24.0, 0.24],
		[Vector2(-24, -26), 34.0, 19.0, 0.21],
	]
	for sp in specs:
		var rel: Vector2 = sp[0]
		patches.append({
			"pos": origin + along * rel.y + side * rel.x,
			"rx": float(sp[1]),
			"ry": float(sp[2]),
			"ink": float(sp[3]),
			"rot": 0.0,
		})
	# Trodden marks across the apron. Without them the wear is a smooth tan
	# cloud: a widened shape says "people gather here" but only overlapping
	# compacted streaks say the ground has been walked on. Short, flat, and
	# aligned with the route so they read as traffic, not as speckle.
	# Uneven on purpose: even spacing, even length and even depth read as machined
	# grooves. Real trampled ground clusters, skips, and varies in how dark it is.
	var scuffs := [
		[-34.0, -13.0, 15.0, 0.024],
		[-19.0, 4.0, 10.0, 0.019],
		[-3.0, -8.0, 13.0, 0.026],
		[8.0, 11.0, 9.0, 0.018],
		[24.0, -3.0, 16.0, 0.023],
		[37.0, 9.0, 11.0, 0.020],
		[55.0, -15.0, 12.0, 0.025],
	]
	for sf in scuffs:
		patches.append({
			"pos": origin + along * float(sf[0]) + side * float(sf[1]),
			"rx": float(sf[2]),
			"ry": float(sf[2]) * 0.34,
			"ink": float(sf[3]),
			"rot": along.angle(),
		})
	return patches


## Closed ellipse as a polygon: a soft edge needs nested rings, and draw_circle
## only does circles.
func _ellipse(centre: Vector2, rx: float, ry: float, rot := 0.0, steps := 26) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var ex := Vector2(cos(rot), sin(rot))
	var ey := Vector2(-sin(rot), cos(rot))
	for i in steps:
		var a := TAU * float(i) / float(steps)
		pts.append(centre + ex * (cos(a) * rx) + ey * (sin(a) * ry))
	return pts


func path_corridor_half() -> float:
	return float(PATH_EDGE_RAMP[0][0])


## How strongly the ragged verge paints at `travel` along the route, as a
## fraction of the band's own alpha. Deterministic so the park looks the same in
## every frame and every capture, and 0 for roughly a quarter of the runs where
## the lawn bites in deepest.
func verge_alpha(travel: float, band: Array) -> float:
	var h := absi(int(travel / VERGE_RUN) * 37 + int(band[0]) * 11) % 100
	if h < 26:
		return 0.0
	return 0.45 + 0.55 * float(h - 26) / 74.0


## Grass tufts that bite into the dirt edge, so the trail is broken by the lawn
## instead of outlined by it. Deterministic: the same park in every capture, and
## independent of the prop RNG so dressing order cannot shift them.
func path_fringe(points: PackedVector2Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var total := 0.0
	for i in range(points.size() - 1):
		total += points[i].distance_to(points[i + 1])
	var at := 0.0
	while at < total:
		var p := _point_along(points, at)
		var ahead := _point_along(points, minf(at + 8.0, total))
		var behind := _point_along(points, maxf(at - 8.0, 0.0))
		var tangent := (ahead - behind).normalized()
		if tangent == Vector2.ZERO:
			tangent = Vector2.RIGHT
		var nrm := Vector2(-tangent.y, tangent.x)
		# Planie: the bends went busy. The inner edge compresses exactly where the
		# path turns, so thin the fringe by local curvature before anything else.
		# A short lookahead is blind to this path: it is smoothed, so the turn is
		# spread over a wide arc rather than concentrated on one vertex.
		var t_prev := _point_along(points, maxf(at - 70.0, 0.0))
		var t_next := _point_along(points, minf(at + 70.0, total))
		var turn := 0.0
		# At the very ends one sample collapses onto p; that is straight, not a turn.
		if t_prev.distance_to(p) > 0.5 and t_next.distance_to(p) > 0.5:
			turn = 1.0 - ((t_next - p).normalized().dot((p - t_prev).normalized()))
		var calm := clampf(1.0 - turn * 2.6, 0.30, 1.0)
		# Only the edge is ragged: the two body strokes keep the walkable width.
		for side in [-1.0, 1.0]:
			# Draw every value before deciding, so a skipped tuft still advances the
			# stream. Otherwise two paths of equal length sample different points and
			# no density comparison between them means anything.
			var roll := rng.randf()
			var d := rng.randf_range(21.0, 31.0)
			var r := rng.randf_range(3.5, 8.5) * (0.65 + 0.35 * calm)
			if roll < 0.62 * calm:
				var q: Vector2 = p + nrm * (d * side)
				out.append(Vector3(q.x, q.y, r * side))
		at += rng.randf_range(21.0, 34.0)
	return out


## Circles are banned in the path block on purpose: per-point disks once widened
## the track and stacked translucent wash over its texture. This is the one place
## they are allowed, and only on the fringe list, whose offsets are pinned to the
## edge by path_fringe() - never down the spine.
func _draw_path_fringe(points: PackedVector2Array) -> void:
	for tuft in path_fringe(points):
		var fr := absf(tuft.z)
		var fpos := Vector2(tuft.x, tuft.y)
		draw_circle(fpos, fr, Color(0.26, 0.38, 0.19, 0.85))
		draw_circle(fpos + Vector2(0.0, -fr * 0.35), fr * 0.62, Color(0.36, 0.50, 0.26, 0.9))


## Which side of the path gets a verge clump at `travel`: 0 for none, and the
## sign picks the side. Deterministic, so captures and the shipping park match.
## Distance to the next verge tuft. A constant step reads as a picket fence, so
## it varies from the position hash; wide enough to bunch, never so wide that a
## long stretch of the edge goes bare.
func verge_tuft_step(travel: float) -> float:
	# A plain multiplier aliases with the step itself: step(travel) feeding back
	# into travel settles into a 5-value cycle. Mix the bits instead so the
	# sequence stays irregular all the way down the path.
	var n := absi(int(travel * 64.0))
	n = (n * 2654435761) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return 11.0 + float(n % 15)


func verge_tuft_side(travel: float) -> int:
	var h := absi(int(travel * 17.0)) % 100
	if h < 38:
		return 0
	return 1 if h % 2 == 0 else -1


## Rotation for the terminus tile at one end of the route. The tile opens on its
## north edge (art faces -y), so it has to be turned until that opening points
## back down the spine - inward at the head, and inward again at the tail, which
## leaves the closed rounded end facing out of the park at both ends.
## Broad pools of warm sun and cooler shade across the lawn. Fixed seed so the
## park is identical in every capture and on every device; alphas stay under
## 0.09 so the ground never competes with a guard, a cone or the player.
func lawn_patches() -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5EED1A
	for i in 16:
		var warm := i % 2 == 0
		out.append({
			"pos": Vector2(rng.randf_range(140.0, WORLD.size.x - 140.0), rng.randf_range(140.0, WORLD.size.y - 140.0)),
			"size": Vector2(rng.randf_range(340.0, 640.0), rng.randf_range(210.0, 400.0)),
			"ink": Color(1.0, 0.95, 0.72, 0.055) if warm else Color(0.58, 0.75, 0.55, 0.05),
		})
	return out


func path_cap_rotation(points: PackedVector2Array, end_idx: int) -> float:
	var inward := 1 if end_idx == 0 else -1
	var back := _snap90((points[end_idx + inward] - points[end_idx]).normalized())
	return Vector2.UP.angle_to(back)


func _draw() -> void:
	var grass := Art.tex("environment/grass_01.png")
	if grass:
		draw_texture_rect(grass, Rect2(Vector2.ZERO, WORLD.size), true)
		# The three rotated, magnified overlay passes that used to run here were
		# the tile-aligned rectangular patches the V2 review flagged: each pass
		# re-drew this same 64px artwork rotated and scaled 1.7/2.3/3.1x, so its
		# magnified facets read as tilted rectangles over the field. They are
		# gone. Mid-scale mottling now comes from the off-grid soft variant
		# stamps in _grass_tiles (two size tiers, feathered edges, no outlines),
		# the soft lawn pools and the speckle/flower noise below: continuous
		# tone, deterministic, nothing blurred and no tile-aligned structure.
		# Slight darkening keeps the bright park green from fighting the path.
		draw_rect(Rect2(Vector2.ZERO, WORLD.size), Color(0.08, 0.16, 0.06, 0.10))
		# A kept lawn is cut in stripes. Wide, very faint bands give the empty
		# half of the frame a scale and a made-not-grown read, and because they
		# are wide they survive being viewed small — unlike the 64px sprout
		# marks, which average away. Hard-edged on purpose: at this alpha a
		# feathered edge only muddies the two greens together.
		draw_set_transform(Vector2.ZERO, 0.55, Vector2.ONE)
		var band_span := WORLD.size.length() * 1.3
		var bands := int(band_span / MOWN_PERIOD) + 2
		for i in bands:
			if i % 2 == 1:
				continue
			var bx := -band_span * 0.5 + float(i) * MOWN_PERIOD
			draw_rect(Rect2(Vector2(bx, -band_span * 0.5), Vector2(MOWN_PERIOD, band_span)),
				Color(1.0, 1.0, 0.93, MOWN_ALPHA))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_rect(Rect2(Vector2.ZERO, WORLD.size), Color(0.34, 0.49, 0.28))

	# Grass variants break up the repeating base tile at assorted sizes and angles.
	var grass2 := Art.tex("environment/grass_02_soft.png")
	var grass3 := Art.tex("environment/grass_03_soft.png")
	if grass2 and grass3:
		for t in _grass_tiles:
			var gt := grass2 if int(t["which"]) == 0 else grass3
			var gs := float(t["size"]) * 64.0
			var gpos: Vector2 = t["pos"]
			draw_set_transform(gpos, float(t["rot"]), Vector2.ONE)
			# Slightly translucent so the base tile's fine detail shows through
			# these bigger patches; full alpha makes the ground read flat.
			draw_texture_rect(gt, Rect2(Vector2(-gs, -gs) * 0.5, Vector2(gs, gs)), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Broad patches of sun and shade instead of full-height mowing stripes. Flat
	# green made the park read as props arranged on a mat; a few large, very low
	# alpha pools give the lawn depth without adding texture that competes with
	# the characters. Drawn under the path, props and figures.
	for pool in lawn_patches():
		_draw_ground_glow(pool["pos"], pool["size"], pool["ink"], 4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Mown sward first, then the soil wear on top of it: short grass is the
	# anchor, the bare patch is only what the furniture stands on.
	var clearing := picnic_clearing()
	for layer in clearing:
		_draw_ground_glow(PICNIC_PATCH_POS, Vector2(layer["size"]), layer["ink"], 6)
	# A mown sward is defined by its cut edge. Without the cut line the wash is
	# just a lighter blob behind the furniture; one thin darker ring turns it into
	# a maintained shape with a boundary you can point at.
	# The boundary is deliberately not a perfect ellipse: a true ellipse reads as
	# something drawn, a slightly wobbled one reads as something cut by a mower
	# following the furniture. Two fixed harmonics, no RNG.
	var outer_size: Vector2 = clearing[0]["size"]
	var cut := PackedVector2Array()
	for i in 44:
		var a := TAU * float(i) / 44.0
		var wobble := 1.0 + 0.055 * sin(3.0 * a + 0.7) + 0.035 * sin(5.0 * a + 2.1)
		cut.append(PICNIC_PATCH_POS + Vector2(
			cos(a) * outer_size.x * 0.5 * wobble,
			sin(a) * outer_size.y * 0.5 * wobble))
	cut.append(cut[0])
	draw_polyline(cut, Color(0.36, 0.51, 0.21, 0.22), 2.5, true)

	# Soft wear beneath the table and cooler, never across the fence to the basket.
	draw_set_transform(PICNIC_PATCH_POS)
	draw_mesh(picnic_patch_mesh(), null)
	draw_set_transform(Vector2.ZERO)

	# Grass speckles and flower clusters (under the path, where they overlap).
	for p in _speckles:
		draw_circle(p, LAWN_SPECK_R, LAWN_SPECK_INK)
	var flower_tex := Art.tex("environment/flowers_01.png")
	if flower_tex:
		var fs := FLOWER_SCALE
		for p in _flowers:
			draw_texture_rect(flower_tex, Rect2(p - Vector2(32, 56) * fs, Vector2(64, 64) * fs), false, Color(1, 1, 1, 0.85))

	# Dirt path from spawn toward the gate.
	var path := path_geometry()
	# The trailhead's worn apron, laid under the path start so the route begins
	# somewhere instead of being cut off at the edge of the map.
	for w in trailhead_wear():
		if w["rot"] != 0.0:
			# Compacted marks: a deeper, greyer brown, no rings, so they sit in
			# the dirt rather than on it.
			draw_colored_polygon(_ellipse(w["pos"], w["rx"], w["ry"], w["rot"]),
				Color(0.47, 0.37, 0.25, w["ink"]))
			continue
		for ring in 3:
			var shrink := 1.0 - 0.19 * ring
			var ink: float = w["ink"] * (0.55 + 0.22 * ring)
			draw_colored_polygon(_ellipse(w["pos"], w["rx"] * shrink, w["ry"] * shrink),
				Color(0.62, 0.50, 0.33, ink))

	# Underlay stays procedural so the path always reads even without art.
	# One wide stroke cut dead against the grass reads as a ribbon laid on top, so
	# the outer 4 px each side ramps out instead of stopping at a hard edge.
	# A constant-width outline read as a ruler line down the whole route, so the
	# two outer wash bands are laid in short runs with gaps and uneven strength:
	# the lawn bites into the dirt irregularly instead of tracing an exact verge.
	# Only the wash is ragged; both body strokes below keep the walkable width.
	var route_len := 0.0
	for i in range(path.size() - 1):
		route_len += path[i].distance_to(path[i + 1])
	var wash_bands: Array = [PATH_EDGE_RAMP[0], PATH_EDGE_RAMP[1]]
	for band in wash_bands:
		var run := 0.0
		while run < route_len:
			var ink := verge_alpha(run, band)
			if ink > 0.0:
				draw_line(_point_along(path, run), _point_along(path, minf(run + VERGE_RUN, route_len)),
					Color(0.43, 0.34, 0.22, ink * band[1]), band[0])
			run += VERGE_RUN
	for band in PATH_EDGE_RAMP.slice(2):
		draw_polyline(path, Color(0.43, 0.34, 0.22, band[1]), band[0], true)
	var rim_sides := _path_offsets(path, PATH_RIM_HALF)
	draw_colored_polygon(_strip_from(rim_sides[0], rim_sides[1]), Color(0.43, 0.34, 0.22))
	var track_sides := _path_offsets(path, PATH_TRACK_HALF)
	draw_colored_polygon(_strip_from(track_sides[0], track_sides[1]), Color(0.62, 0.50, 0.33))
	# Filled strips, not wide strokes: a wide polyline joints at every vertex,
	# and on a bend that joint is a notch no amount of stamping can cover - the
	# "blunt wedge" an art review read as a bridge. An offset polygon turns with
	# the spine instead, so the walkable width is smooth by construction.

	# The pack ships seamless path tiles; laying them along the same spine
	# gives the track texture instead of a flat brown stroke.
	# The tile art carries a 38px band inside a 64px cell, but the underlay
	# stroke was 78px wide, so the tiles painted a narrow strip down the middle
	# of a wide flat stroke. Scaling the tiles up to meet the stroke just made
	# the cell margins and seams visible, so the stroke is narrowed to the art
	# instead: 38px band + the tile's own 10px edging.
	const PATH_SCALE := 1.0
	# Three stone scatters cycled along the run; one tile repeated every 48 px
	# was the last obvious stamp in the park.
	var path_hs: Array[Texture2D] = []
	for suffix in ["", "_b", "_c"]:
		var tile := Art.tex("environment/path_straight_h%s.png" % suffix)
		if tile:
			path_hs.append(tile)
	if not path_hs.is_empty():
		# Textured quads laid on the SAME offset points as the strip, not free
		# stamps: a 64px stamp on a 48px track sticks out past the outline at
		# every bend, and those straight ends are what cut an angular step into
		# the lawn. Sharing the outline means the texture cannot cross it, while
		# u runs with distance along the spine so the tile repeats every 64px
		# instead of being squeezed per segment.
		# Derived from the track strip's own offset arrays, not recomputed: a
		# second _path_offsets call would agree only for as long as nobody edits
		# the two half-widths, and the quads have to be inside THIS outline.
		var track_l: PackedVector2Array = track_sides[0]
		var track_r: PackedVector2Array = track_sides[1]
		var band_frac := (PATH_BAND_H * 0.5) / PATH_TRACK_HALF
		var lside := PackedVector2Array()
		var rside := PackedVector2Array()
		for i in path.size():
			lside.append(path[i].lerp(track_l[i], band_frac))
			rside.append(path[i].lerp(track_r[i], band_frac))
		var v0 := PATH_TILE_BODY_Y / 64.0
		var v1 := (PATH_TILE_BODY_Y + PATH_TILE_BODY_H) / 64.0
		var travelled := 0.0
		for i in range(path.size() - 1):
			var seg := path[i].distance_to(path[i + 1])
			if seg <= 0.001:
				continue
			var tex := path_hs[int(travelled / 34.0) % path_hs.size()]
			var u0 := travelled / 64.0
			var u1 := (travelled + seg) / 64.0
			var quad := PackedVector2Array([lside[i], rside[i], rside[i + 1], lside[i + 1]])
			var uvs := PackedVector2Array([Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0)])
			draw_polygon(quad, PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), uvs, tex)
			travelled += seg
	# The track's outline used to run unbroken, which Planie read as a ribbon
	# laid over the lawn. Tufts straddle that edge so grass bites in.
	_draw_path_fringe(path)
	# Both ends. path_end is a closed rounded stub that opens on its north edge,
	# so each cap is rotated to point that opening back down the spine. Both ends
	# need one: a bare head read as a path sliced off mid-lawn, and path_t_end is
	# a T-junction, so the old tail cap left a bar sticking out sideways.
	var half := Vector2(32, 32)
	var end_tile := Art.tex("environment/path_end.png")
	if end_tile and path.size() >= 2:
		for end_idx in [0, path.size() - 1]:
			draw_set_transform(path[end_idx], path_cap_rotation(path, end_idx), Vector2.ONE)
			draw_texture_rect(end_tile, Rect2(-half, Vector2(64, 64)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Clumps of lawn leaning over the dirt give the verge an uneven edge; the
	# tile art itself is a straight 64 px band, so the bite has to sit on top.
	var tuft_texes: Array[Texture2D] = []
	for suffix in ["", "_b", "_c"]:
		var tuft := Art.tex("environment/verge_tuft%s.png" % suffix)
		if tuft:
			tuft_texes.append(tuft)
	if not tuft_texes.is_empty():
		# A tuft every 17 px at one fixed size is a picket fence of identical
		# clumps: the eye finds the rhythm before it finds the path edge. Step,
		# size, reach and sideways lean all vary from a position hash (never
		# RNG), so the verge reads as grass leaning in rather than a stamped
		# border, while every capture and device still renders it identically.
		var at := 6.0
		while at < route_len:
			var side := verge_tuft_side(at)
			if side != 0:
				var pt := _point_along(path, at)
				var tan := (_point_along(path, minf(at + 6.0, route_len)) - _point_along(path, maxf(at - 6.0, 0.0))).normalized()
				var nrm := Vector2(-tan.y, tan.x) * float(side)
				var reach := 22.0 + float(absi(int(at * 3.0)) % 13)
				var tex := tuft_texes[absi(int(at * 5.0)) % tuft_texes.size()]
				var sc := 0.78 + float(absi(int(at * 7.0)) % 9) * 0.045
				var lean := float(absi(int(at * 11.0)) % 7) - 3.0
				var tsize := Vector2(48, 32) * sc
				draw_texture_rect(tex, Rect2(pt + nrm * reach + tan * lean - Vector2(tsize.x * 0.5, tsize.y * 0.82), tsize), false)
				# Every so often a second, smaller clump overlaps the first, so
				# the verge has bunches instead of evenly spaced singles.
				if absi(int(at * 13.0)) % 5 == 0:
					var sc2 := sc * 0.62
					var size2 := Vector2(48, 32) * sc2
					draw_texture_rect(tex, Rect2(pt + nrm * (reach + 7.0) - tan * (lean + 6.0) - Vector2(size2.x * 0.5, size2.y * 0.82), size2), false)
			at += verge_tuft_step(at)


	# Walls / fences.
	var fence_h := Art.tex("environment/fence_h.png")
	var fence_v := Art.tex("environment/fence_v.png")
	if fence_h and fence_v:
		for rect in walls:
			# Contact shading under the rails. Without it the perimeter reads as
			# a decal lying on the grass rather than something planted in it.
			_draw_fence_shadow(rect)
			if rect.size.x > rect.size.y:
				var fx := rect.position.x
				while fx < rect.end.x:
					var fw := minf(64.0, rect.end.x - fx)
					draw_texture_rect_region(fence_h,
						Rect2(fx, rect.position.y - 18.0, fw, 64.0),
						Rect2(0, 0, fw, 64.0))
					fx += 64.0
			else:
				var fy := rect.position.y
				while fy < rect.end.y:
					var fh := minf(64.0, rect.end.y - fy)
					draw_texture_rect_region(fence_v,
						Rect2(rect.position.x + rect.size.x * 0.5 - 32.0, fy, 64.0, fh),
						Rect2(0, 0, 64.0, fh))
					fy += 64.0
		# The perimeter joins tile both rails straight through the corner, so the
		# overlap reads as two fences crossing. A shared corner post replaces the
		# doubled rail ends at each perimeter joint. Collision is unchanged.
		var corner := Art.tex("environment/fence_corner.png")
		if corner:
			for c in [
				Vector2(WORLD.size.x - 40.0, 40.0),          # north-east
				Vector2(0.0, 40.0),                          # north-west
				Vector2(0.0, WORLD.size.y - 40.0),           # south-west
				Vector2(WORLD.size.x - 40.0, WORLD.size.y - 40.0),  # south-east
			]:
				draw_texture_rect_region(corner,
					Rect2(c.x - 32.0, c.y - 32.0, 64.0, 64.0),
					Rect2(0, 0, 64.0, 64.0))
	else:
		for rect in walls:
			draw_rect(rect, Color(0.28, 0.19, 0.11))
			draw_rect(rect.grow(-3.0), Color(0.52, 0.37, 0.21))
			if rect.size.x > rect.size.y:
				var px := rect.position.x + 12.0
				while px < rect.end.x - 6.0:
					draw_rect(Rect2(px, rect.position.y - 6.0, 6.0, rect.size.y + 12.0), Color(0.35, 0.24, 0.14))
					px += 44.0

	# Static park dressing.
	for d in _props:
		var dname := String(d["name"])
		if dname == "bench" and _bench_layer != null and _bench_layer.is_foreground(float(d["sort_y"])):
			# The body repaints in front of the player (BenchLayer); the contact
			# shadow belongs to the lawn and stays in this pass.
			_draw_prop_shadow(dname, d["pos"], d["anchor"], float(d["scale"]))
			continue
		_draw_prop(dname, d["pos"], Vector2(d["anchor"]), float(d["scale"]))

	# Trees.
	# One crown for every tree made the park look stamped. Variants share trunk,
	# cell and light direction; position picks one so the park stays stable.
	var tree_texes: Array[Texture2D] = []
	for variant in TREE_VARIANTS:
		var tex := Art.tex("environment/%s.png" % variant)
		if tex:
			tree_texes.append(tex)
	var shadow_tex := Art.tex("characters/contact_shadow.png")
	for t in trees:
		var pos: Vector2 = t["pos"]
		var r: float = t["radius"]
		var ts := clampf(r / 70.0, 0.45, 0.70)
		if shadow_tex:
			# The atlas shading is the canopy underside; the roots meet the grass
			# with nothing dark under them and read as hovering. A tight patch
			# sized to the measured root spread plants the trunk without the
			# broad pedestal the old blob produced.
			var contact: Vector3 = tree_shadow_geometry(ts)
			_draw_shadow(shadow_tex, pos + Vector2(0, contact.z), contact.x, contact.y, 2)
		if not tree_texes.is_empty():
			draw_texture_rect(tree_texes[_tree_variant(pos, tree_texes.size())], Art.tree_rect(pos, r), false)
		else:
			draw_circle(pos, r, Color(0.16, 0.36, 0.16))
			draw_circle(pos + Vector2(-r * 0.2, -r * 0.2), r * 0.72, Color(0.20, 0.44, 0.20))
			draw_circle(pos + Vector2(-r * 0.35, -r * 0.3), r * 0.45, Color(0.26, 0.52, 0.24))

	# Bushes (cover).
	var bush_tex := Art.tex("environment/bush_large.png")
	for b in bushes:
		var pos: Vector2 = b["pos"]
		var r: float = b["radius"]
		var bs := clampf(r / 78.0, 0.9, 1.15)
		if shadow_tex:
			var boff := art_shadow_offset("environment/bush_large.png", Vector2(72, 104), bs)
			_draw_shadow(shadow_tex, pos + boff + Vector2(3, 0), r * 1.6, r * 0.56, 3)
		if bush_tex:
			draw_texture_rect(bush_tex, Rect2(pos - Vector2(72, 104) * bs, Vector2(144, 128) * bs), false)
		else:
			draw_circle(pos, r, Color(0.16, 0.34, 0.15, 0.94))
			draw_circle(pos + Vector2(-r * 0.30, -r * 0.18), r * 0.66, Color(0.20, 0.42, 0.19, 0.95))
			draw_circle(pos + Vector2(r * 0.28, -r * 0.12), r * 0.55, Color(0.18, 0.39, 0.17, 0.95))
			for i in 5:
				var a := TAU * float(i) / 5.0 + 0.4
				draw_circle(pos + Vector2(cos(a), sin(a)) * r * 0.55, 2.4, Color(0.33, 0.55, 0.26, 0.7))

	# Gate.
	var can_escape := Globals.acorns >= ACORN_TOTAL
	var glow := Color(0.35, 0.95, 0.45, 0.34) if can_escape else Color(0.95, 0.85, 0.40, 0.18)
	_draw_ground_glow(GATE_POS + Vector2(0, 10), Vector2(208.0, 100.0), glow)
	# A pool of light spilling out through the opening: the arrow sign says which
	# way, this says the way is now open.
	if can_escape:
		# Soft light, not a hard beam: a squashed pair of circles reads as light
		# spilling out onto the path instead of a translucent sticker.
		draw_set_transform(GATE_POS + Vector2(0, 74), 0.0, Vector2(1.0, 0.62))
		draw_circle(Vector2.ZERO, 74.0, Color(0.64, 1.0, 0.70, 0.09))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var gate_tex := Art.tex(gate_texture_path(can_escape))
	if gate_tex:
		var gs := 1.15
		if shadow_tex:
			var gw := 170.0 * gs
			var gh := 42.0 * gs
			draw_texture_rect(shadow_tex,
				Rect2(GATE_POS + Vector2(4, 22) - Vector2(gw, gh) * 0.5, Vector2(gw, gh)),
				false, Color(1, 1, 1, 0.45))
		draw_texture_rect(gate_tex, Rect2(GATE_POS - Vector2(96, 153) * gs, Vector2(192, 176) * gs), false)
	else:
		draw_rect(Rect2(GATE_POS.x - 58, GATE_POS.y - 54, 14, 96), Color(0.34, 0.23, 0.13))
		draw_rect(Rect2(GATE_POS.x + 44, GATE_POS.y - 54, 14, 96), Color(0.34, 0.23, 0.13))
		draw_rect(Rect2(GATE_POS.x - 64, GATE_POS.y - 62, 128, 14), Color(0.42, 0.29, 0.16))
		for i in 4:
			draw_rect(Rect2(GATE_POS.x - 42 + i * 22, GATE_POS.y - 40, 8, 76), Color(0.50, 0.36, 0.20))

	# Small wooden EXIT sign beside the gate (code-drawn label, original art).
	var sign_pos := GATE_POS + Vector2(-158, 30)
	draw_line(sign_pos + Vector2(36, 24), sign_pos + Vector2(36, 64), Color(0.34, 0.23, 0.12), 5.0)
	var sign_edge := Color(0.42, 0.95, 0.45, 0.85) if can_escape else Color(0.95, 0.86, 0.52, 0.75)
	draw_rect(Rect2(sign_pos, Vector2(76, 30)), Color(0.16, 0.20, 0.11, 0.92))
	draw_rect(Rect2(sign_pos, Vector2(76, 30)), sign_edge, false, 2.0)
	draw_string(ThemeDB.fallback_font, sign_pos + Vector2(8, 22), "EXIT",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.98, 1.0, 0.94))


## Returns the point `dist` pixels along a polyline.
## Offset points down both sides of the spine, sharing one averaged-tangent
## normal so a bend carries the outline round with it instead of cutting the
## corner. Returns [left, right].
func _path_offsets(path: PackedVector2Array, half: float) -> Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in path.size():
		var t: Vector2
		if i == 0:
			t = path[1] - path[0]
		elif i == path.size() - 1:
			t = path[i] - path[i - 1]
		else:
			t = path[i + 1] - path[i - 1]
		t = t.normalized()
		var n := Vector2(-t.y, t.x) * half
		left.append(path[i] + n)
		right.append(path[i] - n)
	return [left, right]


func _strip_from(left: PackedVector2Array, right: PackedVector2Array) -> PackedVector2Array:
	var poly: PackedVector2Array = left.duplicate()
	var back := right.duplicate()
	back.reverse()
	poly.append_array(back)
	return poly


func _smooth(pts: PackedVector2Array, passes: int) -> PackedVector2Array:
	# Chaikin: repeatedly cut each corner at a quarter and a three-quarter, which
	# converges on a curve while keeping the endpoints pinned.
	var out := pts
	for _p in passes:
		if out.size() < 3:
			return out
		var next := PackedVector2Array()
		next.append(out[0])
		for i in range(out.size() - 1):
			var a := out[i]
			var b := out[i + 1]
			next.append(a.lerp(b, 0.25))
			next.append(a.lerp(b, 0.75))
		next.append(out[out.size() - 1])
		out = next
	return out


func _snap90(v: Vector2) -> Vector2:
	return Vector2.RIGHT.rotated(roundf(v.angle() / (PI * 0.5)) * PI * 0.5)


func _point_along(points: PackedVector2Array, dist: float) -> Vector2:
	var left := dist
	for i in range(points.size() - 1):
		var seg := points[i].distance_to(points[i + 1])
		if left <= seg or i == points.size() - 2:
			return points[i].lerp(points[i + 1], clampf(left / maxf(seg, 0.001), 0.0, 1.0))
		left -= seg
	return points[points.size() - 1]


## Heavy contact shadow: the pack texture is weak, so stack passes plus a
## procedural dark core so props read as sitting on the grass, not pasted on.
func furniture_shadow_core(w: float, h: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(32):
		var angle := TAU * float(i) / 32.0
		points.append(Vector2(cos(angle) * w, sin(angle) * h) * 0.46)
	return points


func furniture_shadow_opacity() -> Vector2:
	# Core and texture multipliers: retain contact without a near-black puddle.
	return Vector2(0.16, 0.50)


# Soft contact band along a fence run. The strip is a gradient across its width
# and flat along the run, so it can be stretched to any wall length: stretching
# a flat axis changes nothing, while tiling would repeat the strip at its native
# size and clip the cross-wall ramp to a hard edge.
func _draw_fence_shadow(rect: Rect2) -> void:
	if rect.size.x > rect.size.y:
		var htex := Art.tex("characters/fence_shadow_h.png")
		if htex != null:
			var w := rect.size.x + 24.0
			draw_texture_rect(htex, Rect2(rect.position.x - 12.0, rect.position.y + 24.0, w, 26.0), false, Color(1, 1, 1, 0.34))
			draw_texture_rect(htex, Rect2(rect.position.x - 12.0, rect.position.y + 30.0, w, 16.0), false, Color(1, 1, 1, 0.22))
	else:
		var vtex := Art.tex("characters/fence_shadow_v.png")
		if vtex != null:
			var h := rect.size.y + 24.0
			draw_texture_rect(vtex, Rect2(rect.position.x + rect.size.x * 0.5 - 2.0, rect.position.y - 12.0, 20.0, h), false, Color(1, 1, 1, 0.30))
			draw_texture_rect(vtex, Rect2(rect.position.x + rect.size.x * 0.5 + 2.0, rect.position.y - 12.0, 12.0, h), false, Color(1, 1, 1, 0.20))


## Stable per-tree pick: the same tree keeps its crown across runs, and moving
## the camera never reshuffles the park.
func _tree_variant(pos: Vector2, count: int) -> int:
	return absi(int(pos.x * 7.0) + int(pos.y * 13.0)) % count

## Light lying on the ground. A hard disc reads as a marker standing behind the
## gate, so the glow is stacked from nested ellipses that fade out at the rim.
func _draw_ground_glow(centre: Vector2, size: Vector2, ink: Color, rings := 12) -> void:
	var radius := size.x * 0.5
	draw_set_transform(centre, 0.0, Vector2(1.0, size.y / maxf(1.0, size.x)))
	var per := ink.a / float(rings)
	for i in range(rings, 0, -1):
		var t := float(i) / float(rings)
		draw_circle(Vector2.ZERO, radius * t, Color(ink.r, ink.g, ink.b, per))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_shadow(tex: Texture2D, centre: Vector2, w: float, h: float, passes: int, furniture := false) -> void:
	var rect := Rect2(centre - Vector2(w, h) * 0.5, Vector2(w, h))
	if furniture:
		var core := furniture_shadow_core(w, h)
		for i in core.size():
			core[i] += centre
		draw_colored_polygon(core, Color(0.06, 0.14, 0.05, furniture_shadow_opacity().x))
	else:
		draw_circle(centre, h * 0.46, Color(0.06, 0.14, 0.05, SHADOW_CORE_A))
	for _i in passes:
		draw_texture_rect(tex, rect, false, Color(1, 1, 1, SHADOW_PASS_A * (furniture_shadow_opacity().y if furniture else 1.0)))


# Opaque bounds of an imported art file, measured once at a solid-pixel alpha
# threshold. get_used_rect() also counts faint anti-aliased tails, which sit
# below the shape's real base and would misplace ground contact.
static var _art_bounds: Dictionary = {}
static var _art_base_widths: Dictionary = {}


func _art_opaque_bounds(path: String) -> Rect2i:
	if _art_bounds.has(path):
		return _art_bounds[path]
	var bounds := Rect2i()
	var tex := Art.tex(path)
	if tex:
		var img := tex.get_image()
		if img:
			var w := img.get_width()
			var h := img.get_height()
			var min_x := w
			var min_y := h
			var max_x := -1
			var max_y := -1
			for y in h:
				for x in w:
					if img.get_pixel(x, y).a >= 0.5:
						min_x = mini(min_x, x)
						max_x = maxi(max_x, x)
						min_y = mini(min_y, y)
						max_y = maxi(max_y, y)
			if max_x >= min_x and max_y >= min_y:
				bounds = Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
	_art_bounds[path] = bounds
	return bounds


# Width of the solid footprint in the lowest rows. The tree's root flare is what
# has to make contact with the ground.
func _art_base_width(path: String) -> float:
	if _art_base_widths.has(path):
		return _art_base_widths[path]
	var width := _measure_art_base_width(path)
	_art_base_widths[path] = width
	return width


func _measure_art_base_width(path: String) -> float:
	var bounds := _art_opaque_bounds(path)
	if bounds.size.y <= 0:
		return 0.0
	var img := Art.tex(path).get_image()
	if img == null:
		return 0.0
	var min_x := bounds.end.x
	var max_x := bounds.position.x
	for y in range(maxi(bounds.position.y, bounds.end.y - 12), bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			if img.get_pixel(x, y).a >= 0.5:
				min_x = mini(min_x, x)
				max_x = maxi(max_x, x)
	if max_x < min_x:
		return 0.0
	return float(max_x - min_x + 1)


# Returns (width, height, centre offset) for the tree's ground contact patch.
func tree_shadow_geometry(ts: float) -> Vector3:
	var roots := _art_base_width("environment/tree_large.png")
	if roots <= 0.0:
		roots = 51.0
	var width := roots * ts * 1.3
	return Vector3(width, maxf(6.0, width * 0.34), 1.0)


func prop_shadow_offset(name: String, anchor: Vector2, scale: float) -> Vector2:
	return Vector2(2, art_shadow_offset("environment/%s.png" % name, anchor, scale).y)


# Vertical offset that puts a contact shadow's centre on the art's solid base.
# Anchor cells carry transparent padding, so anchoring by cell size leaves a gap
# that reads as the object hovering.
func art_shadow_offset(path: String, anchor: Vector2, scale: float) -> Vector2:
	var bounds := _art_opaque_bounds(path)
	var base := float(bounds.end.y - 1) if bounds.size.y > 0 else anchor.y
	return Vector2(0, (base + 1.0 - anchor.y) * scale)


func _draw_prop(name: String, pos: Vector2, anchor: Vector2, scale: float) -> void:
	var tex := Art.tex("environment/%s.png" % name)
	if tex == null:
		return
	_draw_prop_shadow(name, pos, anchor, scale)
	var size := Vector2(tex.get_width(), tex.get_height()) * scale
	draw_texture_rect(tex, Rect2(pos - anchor * scale, size), false)


## The contact/ground half of a prop, split out from its body so a bench that
## repaints above the player (BenchLayer) can keep its shadow on the lawn.
func _draw_prop_shadow(name: String, pos: Vector2, anchor: Vector2, scale: float) -> void:
	var tex := Art.tex("environment/%s.png" % name)
	if tex == null:
		return
	var shadow := Art.tex("characters/contact_shadow.png")
	if shadow:
		var sw := tex.get_width() * scale * 0.72
		var sh := maxf(10.0, tex.get_height() * scale * 0.22)
		# _draw_shadow already lays the texture down `passes` times over the core;
		# a third pass here read as a dark halo around every prop.
		_draw_shadow(shadow, pos + prop_shadow_offset(name, anchor, scale), sw, sh, 2, name in ["picnic_table", "bench"])