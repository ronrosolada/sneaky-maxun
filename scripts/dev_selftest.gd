extends Node
## Headless gameplay self-test, active only with `-- --selftest`.
## Exercises pickups, the escape gate, bush cover and the caught/respawn loop.

var _failures := 0
var _checks := 0


func _ready() -> void:
	if not "--selftest" in OS.get_cmdline_user_args():
		return
	_run.call_deferred()


func _check(label: String, condition: bool, detail := "") -> void:
	_checks += 1
	if condition:
		print("TEST PASS  %s" % label)
	else:
		_failures += 1
		print("TEST FAIL  %s  %s" % [label, detail])


func _run() -> void:
	for i in 5:
		await get_tree().process_frame
	var game = get_tree().current_scene
	while game == null or not game.has_method("is_in_bush"):
		await get_tree().process_frame
		game = get_tree().current_scene

	var player = get_tree().get_first_node_in_group("player")
	_check("player spawned", player != null)
	var guards = get_tree().get_nodes_in_group("guards")
	_check("two guards present", guards.size() == 2, "found %d" % guards.size())

	var acorns = get_tree().get_nodes_in_group("acorns")
	_check("six acorns placed", acorns.size() == 6, "found %d" % acorns.size())

	# Bush cover is real: acorn #1 sits inside a bush.
	_check("bush cover active", game.is_in_bush(acorns[0].global_position))
	_check("open ground is not cover", not game.is_in_bush(Vector2(720, 1160)))

	# Collect every acorn by walking the body onto it.
	player.invuln = 999.0
	for acorn in acorns:
		if not is_instance_valid(acorn):
			continue
		player.global_position = acorn.global_position
		await get_tree().physics_frame
		await get_tree().physics_frame
	_check("all acorns collected", Globals.acorns == 6, "acorns=%d" % Globals.acorns)
	_check("escape phase armed", Globals.phase == "escape", "phase=%s" % Globals.phase)

	# Gate entry should win.
	player.global_position = Vector2(2070, 175)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("gate completes the run", Globals.phase == "won", "phase=%s" % Globals.phase)

	# Reset to escape, stand in a guard's sight line, and let the meter fill.
	Globals.phase = "escape"
	Globals.alert = 0.0
	player.invuln = 0.0
	var guard = guards[0]
	guard.waypoints = []
	var watch_spot := Vector2(1300, 400)
	for i in 180:
		if Globals.phase == "caught":
			break
		guard.global_position = watch_spot
		guard.facing = Vector2.RIGHT
		player.global_position = watch_spot + Vector2(120, 0)
		await get_tree().physics_frame
	_check("detection triggers caught", Globals.phase == "caught", "phase=%s" % Globals.phase)
	await get_tree().create_timer(1.6).timeout
	_check("player respawns at start", player.global_position.distance_to(Vector2(720, 1160)) < 8.0,
		"pos=%s" % player.global_position)
	_check("alert cleared after respawn", Globals.alert < 0.01, "alert=%f" % Globals.alert)

	print("SELFTEST %s  (%d checks, %d failures)" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)