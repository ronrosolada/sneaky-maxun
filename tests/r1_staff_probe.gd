extends SceneTree
## Focused save and collision probes; the separate playthrough drives real movement.
const STORE := preload("res://scripts/save_store.gd")
const PARK := "res://scenes/main.tscn"
const HUB := "res://scenes/hub.tscn"
const SPAWN := Vector2(720, 1160)
const ENTRANCE := Vector2(580, 1280)
const FAR := Vector2(580, 1405)
const INSIDE := Vector2(620, 1372)
const OUTSIDE := Vector2(718, 1372)
const RUNNER := "reedbed_runner"
const ACCEPTED := "boardwalk_check_accepted"
const FIRST := "boardwalk_entrance_checked"
const SECOND := "boardwalk_far_checked"
const STAFF := "campground_staff"
const ACCEPT := "Accept Boardwalk Safety Check"
const CHECK_FIRST := "Inspect entrance post"
const CHECK_SECOND := "Inspect far post"
const RETURN := "Report safety check"
var g: Node
var p: CharacterBody2D
var button: Button
var objective: Label
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	failures += 0 if ok else 1
	print("STAFF ", "PASS" if ok else "FAIL", ": ", label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func scene_is(path: String) -> bool:
	for i in 120:
		if current_scene != null and current_scene.scene_file_path == path:
			await frames(4)
			return true
		await process_frame
	return false


func at(point: Vector2) -> void:
	p.global_position = point
	await frames(3)


func crosses(from: Vector2, to: Vector2) -> bool:
	p.global_position = from
	await physics_frame
	await physics_frame
	return not p.test_move(p.global_transform, to - from)


func action_is(text: String) -> bool:
	return button.is_visible_in_tree() and button.text == text


func saved() -> String:
	return FileAccess.get_file_as_string(STORE.DEFAULT_PATH)


func live(flag: String) -> bool:
	return g.profile["flags"].get(flag, false) == true


func fail_then_commit(action: String, flag: String, verify_closed := false) -> void:
	check(action_is(action), "available: " + action)
	if not action_is(action):
		return
	var path: String = g.profile_path
	var before := saved()
	var profile: Dictionary = g.profile.duplicate(true)
	var was := objective.text
	# Block creation of the actual temporary file beside the committed save.
	var obstacle := ProjectSettings.globalize_path(path + ".tmp")
	check(DirAccess.make_dir_absolute(obstacle) == OK, "inject filesystem write failure: " + action)
	button.pressed.emit()
	check(g.profile == profile and saved() == before and objective.text == was and action_is(action),
		"failed write is byte-identical and retryable: " + action)
	if verify_closed:
		check(not await crosses(INSIDE, OUTSIDE), "failed recognition leaves physical shortcut closed")
		await at(SPAWN)
	check(DirAccess.remove_absolute(obstacle) == OK, "remove write obstacle: " + action)
	button.pressed.emit()
	check(live(flag) and STORE.load_profile()["flags"].get(flag, false), "retry commits live and durable: " + action)
	before = saved()
	button.pressed.emit()
	check(saved() == before and not action_is(action), "repeat is a byte-identical no-op: " + action)


func _run() -> void:
	g = root.get_node("Globals")
	var stage := OS.get_cmdline_user_args()[0]
	if stage in ["locked", "offer"]:
		var old := STORE.blank()
		old["last_zone"] = "park"
		old["tokens"] = 11
		old["journal"] = ["acorn:2"]
		old["counters"] = {"acorns": 4}
		old["badges"] = ["first_pickup"] if stage == "locked" else ["first_pickup", RUNNER]
		# Delivery flags alone must not substitute for the badge.
		for flag in ["picnic_parcel_accepted", "picnic_parcel_carried", "campground_helper_pass",
				"campground_boardwalk_open", "reedbed_snack_accepted", "reedbed_snack_carried", "reedbed_snack_delivered"]:
			old["flags"][flag] = true
		check(STORE.save_profile(old), "write existing-format profile without staff fields")
		g.reload_profile()
	var before := saved()
	check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK, "boot configured scene")
	if stage == "second":
		if await scene_is(HUB):
			check(g.profile["last_zone"] == "hub" and live(FIRST), "relaunch in hub retained first inspection")
			current_scene.get_node("%PlayButton").pressed.emit()
		else:
			check(false, "relaunch resumes hub")
	check(await scene_is(PARK), "park playable in new process")
	if current_scene != null and current_scene.scene_file_path == PARK:
		p = current_scene.get_node("Player") as CharacterBody2D
		p.set_physics_process(false)
		button = current_scene.find_child("CampgroundAction", true, false) as Button
		objective = current_scene.find_child("CampgroundObjective", true, false) as Label
		if stage != "second":
			check(saved() == before, "boot does not rewrite the profile")
		match stage:
			"locked": await locked()
			"offer": await offer()
			"first": await first_post()
			"second": await second_post()
			"return": await report()
			"resume": await resume()
			_: check(false, "unknown stage")
	print("STAFF: %d/%d passed" % [checks - failures, checks])
	if current_scene != null:
		unload_current_scene()
		await frames(4)
	OS.delay_msec(250)
	quit(0 if failures == 0 else 1)


func locked() -> void:
	var before := saved()
	for pos in [SPAWN, ENTRANCE, FAR]:
		await at(pos)
		check(not (button.visible and button.text in [ACCEPT, CHECK_FIRST, CHECK_SECOND, RETURN]),
			"no staff action without the badge at %s" % pos)
		# The existing lookout action may still read the sign.
		button.pressed.emit()
	check(saved() == before, "locked interactions do not write")
	check(not await crosses(INSIDE, OUTSIDE), "side gate blocks outward without badge")
	check(not await crosses(OUTSIDE, INSIDE), "side gate blocks inward without badge")


func offer() -> void:
	check(g.profile["tokens"] == 11 and g.profile["journal"] == ["acorn:2"] and g.profile["counters"] == {"acorns": 4},
		"old-profile economy, collection and counters survive")
	check(objective.text.contains("Reedbed Runner") and objective.text.contains("Badge Registry")
		and objective.text.contains("steward"), "badge HUD points to the steward while retaining registry guidance")
	await fail_then_commit(ACCEPT, ACCEPTED)
	check(objective.text.contains("entrance post") and not live(FIRST) and not live(SECOND) and not live(STAFF),
		"only job acceptance is committed")


func first_post() -> void:
	check(live(ACCEPTED) and objective.text.contains("entrance post"), "relaunch restores first inspection")
	var before := saved()
	await at(FAR)
	button.pressed.emit()
	check(saved() == before, "cannot inspect far post first")
	await at(Vector2(580, 1220))
	button.pressed.emit()
	check(saved() == before, "cannot inspect entrance post from outside")
	await at(ENTRANCE)
	await fail_then_commit(CHECK_FIRST, FIRST)
	check(objective.text.contains("far post") and not live(SECOND) and not live(STAFF), "first post advances only to far post")
	before = saved()
	g.alert = 1.1
	await frames(4)
	check(g.phase == "caught" and not button.visible, "real catch hides quest interactions")
	button.pressed.emit()
	await create_timer(1.5).timeout
	check(p.position == SPAWN and g.phase == "collect" and objective.text.contains("far post") and saved() == before,
		"catch retry preserves the committed first inspection")
	current_scene.find_child("BackToHubButton", true, false).pressed.emit()
	check(await scene_is(HUB) and STORE.load_profile()["last_zone"] == "hub", "real exit saves the hub destination")


func second_post() -> void:
	check(live(FIRST) and objective.text.contains("far post"), "park re-entry restores second inspection")
	var before := saved()
	await at(Vector2(695, FAR.y))
	button.pressed.emit()
	check(saved() == before, "cannot inspect the far post across the rails")
	await at(FAR)
	await fail_then_commit(CHECK_SECOND, SECOND)
	check(objective.text.contains("steward") and not live(STAFF), "second post advances to return, not staff")


func report() -> void:
	check(live(SECOND) and objective.text.contains("steward"), "relaunch restores return objective")
	check(not await crosses(INSIDE, OUTSIDE), "both checks alone do not unlock shortcut")
	check(await crosses(Vector2(580, 1196), ENTRANCE), "ordinary entrance is still open before reward")
	await at(SPAWN)
	await fail_then_commit(RETURN, STAFF, true)
	check(objective.text.contains("Campground Staff") and objective.text.contains("shortcut"), "completion names recognition and benefit")
	check(await crosses(INSIDE, OUTSIDE) and await crosses(OUTSIDE, INSIDE), "shortcut now passable both ways")


func resume() -> void:
	var before := saved()
	check(live(STAFF) and objective.text.contains("Campground Staff"), "staff recognition is still visible on relaunch")
	for pos in [SPAWN, ENTRANCE, FAR]:
		await at(pos)
		check(not (button.visible and button.text in [ACCEPT, CHECK_FIRST, CHECK_SECOND, RETURN]), "staff interaction cannot replay at %s" % pos)
		button.pressed.emit()
	check(saved() == before and g.profile["badges"] == ["first_pickup", RUNNER] and g.profile["tokens"] == 11
		and g.profile["journal"] == ["acorn:2"] and g.profile["counters"] == {"acorns": 4}, "replay never rewrites the save or changes earlier rewards")
	check(await crosses(INSIDE, OUTSIDE) and await crosses(OUTSIDE, INSIDE), "relaunch restores two-way gate collision")
	check(await crosses(ENTRANCE, Vector2(580, 1196)), "ordinary entrance remains usable")
