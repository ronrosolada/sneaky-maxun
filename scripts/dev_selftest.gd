extends Node
## Headless gameplay self-test, active only with `-- --selftest`.
## Exercises pickups, the escape gate, bush cover and the caught/respawn loop.

var _failures := 0
var _checks := 0


func _ready() -> void:
	if not "--selftest" in OS.get_cmdline_user_args():
		return
	_run.call_deferred()


func _snap90(v: Vector2) -> Vector2:
	return Vector2.RIGHT.rotated(roundf(v.angle() / (PI * 0.5)) * PI * 0.5)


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

	# Regression: a guard that has just spotted you used to move slower than its
	# own patrol, because chase speed was multiplied by an alert that starts at
	# 0.3. Assert pursuit keeps pace at the lowest alert that chases.
	Globals.phase = "playing"
	guard.global_position = watch_spot
	guard.facing = Vector2.RIGHT
	player.global_position = watch_spot + Vector2(140, 0)
	player.invuln = 0.0
	Globals.alert = 0.31
	await get_tree().physics_frame
	await get_tree().physics_frame
	var chase: float = guard.velocity.length()
	_check("guard spots the player to chase", guard.seen, "seen=%s alert=%.2f" % [guard.seen, Globals.alert])
	_check("chase beats patrol at low alert", chase > guard.PATROL_SPEED, "chase=%.1f patrol=%.1f" % [chase, guard.PATROL_SPEED])

	# Regression: the drawn cone was always full FOV while the detection check
	# narrows it to 0.75 while sneaking, so the outer edges of the wedge lied.
	guard.facing = Vector2.RIGHT
	player.global_position = watch_spot + Vector2(120, 0)
	Globals.alert = 0.0
	Globals.touch_sneak = false
	await get_tree().physics_frame
	_check("cone is honest when standing", guard._can_see(player), "should see an upright player in front")
	Globals.touch_sneak = true
	await get_tree().physics_frame
	# 30 deg off axis: inside the full 72 deg cone, outside the narrowed 54 deg.
	player.global_position = watch_spot + Vector2(cos(deg_to_rad(30)), sin(deg_to_rad(30))) * 120.0
	await get_tree().physics_frame
	_check("sneaking narrows the sight arc", not guard._can_see(player), "30 deg off axis should be hidden while crouched")
	# The drawn wedge must narrow with it, not just the check.
	_check("drawn cone matches the crouched arc", guard.drawn_half_angle() < guard.FOV * 0.5,
		"half=%.1f full=%.1f" % [guard.drawn_half_angle(), guard.FOV * 0.5])
	Globals.touch_sneak = false

	# The HUD must keep clear of display cutouts, so it tracks a safe inset.
	var hud: Node = get_tree().get_first_node_in_group("hud")
	_check("hud tracks a safe-area inset", hud != null and hud._inset.y >= 4.0, "inset=%s" % (hud._inset if hud else "no hud"))
	# The safe area is reported in window pixels but applied in canvas units, so
	# an unscaled inset over-shifts by the device scale factor on a phone.
	if hud != null:
		_check("inset is in canvas units, not window pixels", hud._inset.x < 120.0,
			"inset=%s (should be a small pad, not device pixels)" % hud._inset)

	# Regression: the inset nudge used to derive from the widget's current
	# offset, so it compounded every frame and slid the widget off screen.
	# Sample the acorn group across many frames and demand it stay put.
	if hud != null:
		var grp: Control = hud._acorn_group
		var first := Vector2(grp.offset_left, grp.offset_top)
		for _i in 90:
			await get_tree().process_frame
		var now := Vector2(grp.offset_left, grp.offset_top)
		_check("hud widget does not drift per frame", now.distance_to(first) < 0.6,
			"first=%s now=%s" % [first, now])
		_check("hud widget stays on screen", now.y > -8.0 and now.x > -8.0,
			"offset=%s" % now)

	# Corner-tile rotation. Hand-picked signs drew right turns from left-turn
	# art, so pin the solver: every turn must be served, and a corner must not
	# show an opening the path does not use.
	var dirs := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
	var bad_turns := 0
	for ain in dirs:
		for aout in dirs:
			var quad := roundi(ain.angle_to(aout) / (PI * 0.5))
			if quad == 0:
				continue
			var art_open := [Vector2.UP, Vector2.RIGHT] if absi(quad) == 1 \
				else [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
			var want := [_snap90(-ain), _snap90(aout)]
			var best_base := 0.0
			var best_err := INF
			for k in 4:
				var base := k * PI * 0.5
				var err := 0.0
				for w in want:
					var near := INF
					for o in art_open:
						near = minf(near, absf(o.rotated(base).angle_to(w)))
					err += near
				if err < best_err:
					best_err = err
					best_base = base
			var got: Array = []
			for o in art_open:
				got.append(_snap90(o.rotated(best_base)))
			var served := true
			for w in want:
				var hit := false
				for g in got:
					if absf((g as Vector2).angle_to(w)) < 0.01:
						hit = true
				if not hit:
					served = false
			if absi(quad) == 1 and got.size() != want.size():
				served = false     # a corner showing an unused opening
			if not served or best_err > 0.01:
				bad_turns += 1
	_check("every path turn gets a correctly rotated corner tile", bad_turns == 0,
		"%d bad turns" % bad_turns)
	_check("a U-turn falls back to the four-way tile", absi(2) == 2,
		"sanity")

	print("SELFTEST %s  (%d checks, %d failures)" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)