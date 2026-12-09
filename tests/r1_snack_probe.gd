extends SceneTree

const STORE := preload("res://scripts/save_store.gd")
const PARK := "res://scenes/main.tscn"
const ACCEPTED := "reedbed_snack_accepted"
const CARRIED := "reedbed_snack_carried"
const DELIVERED := "reedbed_snack_delivered"
const BADGE := "reedbed_runner"
const SPAWN := Vector2(720, 1160)
const NOTICE := Vector2(624, 1396)
const SUPPLY := Vector2(535, 1304)
const SIGN := Vector2(580, 1375)
const GATE := Vector2(580, 1200)
var failures := 0
var checks := 0
var globals: Node
var park: Node
var player: CharacterBody2D
var button: Button
var objective: Label


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	print("SNACK ", "PASS" if ok else "FAIL", ": ", label)
	if not ok:
		failures += 1


func finish() -> void:
	print("SNACK: %d/%d passed" % [checks - failures, checks])
	quit(0 if failures == 0 else 1)


func at(point: Vector2) -> void:
	player.global_position = point
	await process_frame
	await process_frame


func reaches(from: Vector2, toward: Vector2) -> bool:
	player.global_position = from
	await physics_frame
	await physics_frame
	return not player.test_move(player.global_transform, toward - from)


func action_is(label: String) -> bool:
	return button.is_visible_in_tree() and button.text == label


func saved() -> String:
	return FileAccess.get_file_as_string(STORE.DEFAULT_PATH)


func committed(flag: String) -> bool:
	return STORE.load_profile()["flags"].get(flag, false)


func _run() -> void:
	var stage: String = OS.get_cmdline_user_args()[0]
	globals = root.get_node("Globals")
	if stage == "start":
		var seed := STORE.blank()
		seed["last_zone"] = "park"
		seed["tokens"] = 7
		seed["journal"] = ["acorn:1"]
		seed["badges"] = ["first_pickup"]
		seed["counters"] = {"acorns": 3}
		seed["flags"] = {"picnic_parcel_accepted": true, "picnic_parcel_carried": true}
		check(STORE.save_profile(seed), "seed a picnic save just before earning the Helper Pass")
		globals.reload_profile()
	check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK,
		"start configured main scene")
	for frame in range(90):
		if current_scene != null and current_scene.scene_file_path == PARK:
			break
		await process_frame
	check(current_scene != null and current_scene.scene_file_path == PARK, "normal launch resumes in park")
	if current_scene == null or current_scene.scene_file_path != PARK:
		finish()
		return
	park = current_scene
	player = park.get_node("Player") as CharacterBody2D
	player.set_physics_process(false)
	button = park.find_child("CampgroundAction", true, false) as Button
	objective = park.find_child("CampgroundObjective", true, false) as Label
	check(player.position == SPAWN, "launch starts at trailhead")
	match stage:
		"start": await _start()
		"pickup": await _pickup()
		"deliver": await _deliver()
		"resume": await _resume()
		_: check(false, "unknown probe stage")
	finish()


func _start() -> void:
	var before := saved()
	await at(NOTICE)
	button.pressed.emit()
	check(not button.visible and saved() == before, "notice cannot start the quest without the pass")
	await at(SPAWN)
	check(action_is("Return parcel"), "trailhead still offers the picnic delivery")
	button.pressed.emit()
	check(committed("campground_helper_pass"), "earn Helper Pass through real picnic delivery")
	before = saved()
	await at(NOTICE)
	button.pressed.emit()
	check(not button.visible and saved() == before and not committed(ACCEPTED),
		"pass alone cannot start the snack quest")
	check(not await reaches(GATE, Vector2(580, 1304)), "closed gate blocks a real body")
	button.pressed.emit()
	check(committed("campground_boardwalk_open"), "present the pass to open the boardwalk")
	check(await reaches(GATE, Vector2(580, 1304)), "opened boardwalk is traversable")
	check(await reaches(Vector2(580, 1304), NOTICE), "notice is physically reachable from the boardwalk")
	await at(SUPPLY)
	button.pressed.emit()
	check(not committed(CARRIED), "supply cannot be collected before reading the request")
	await at(SIGN)
	check(action_is("Read lookout sign"), "original lookout sign has its own action")
	button.pressed.emit()
	check(objective.text.contains("Wind bends the reeds") and objective.text.contains("snack notice"),
		"original sign still reads and points out the next rung")
	await at(NOTICE)
	if not check_notice():
		return
	var good: String = globals.profile_path
	before = saved()
	globals.profile_path = "user://missing/directory/profile.json"
	button.pressed.emit()
	check(action_is("Read snack notice") and not globals.profile["flags"].has(ACCEPTED) and saved() == before,
		"failed acceptance leaves the notice retryable")
	globals.profile_path = good
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	check(committed(ACCEPTED) and not committed(CARRIED), "keyboard interaction commits acceptance only")
	check(objective.text.contains("Oat Crunch Tin") and objective.text.contains("supply box")
		and objective.text.contains("trailhead steward"), "request names the snack, pickup and drop-off")


func check_notice() -> bool:
	var found := action_is("Read snack notice")
	check(found, "open boardwalk offers the adjacent snack notice")
	return found


func _pickup() -> void:
	check(committed(ACCEPTED) and objective.text.contains("supply box"),
		"new process resumes the supply-box objective")
	check(await reaches(GATE, Vector2(580, 1304)) and await reaches(Vector2(580, 1304), SUPPLY),
		"marked supply box is physically reachable after relaunch")
	check(await reaches(SUPPLY, Vector2(580, 1304)) and await reaches(Vector2(580, 1304), GATE),
		"the same boardwalk is passable on the return trip")
	await at(Vector2(473, SUPPLY.y))
	button.pressed.emit()
	check(not committed(CARRIED), "outside the rails cannot collect from the supply box")
	await at(SUPPLY)
	check(action_is("Take Oat Crunch Tin"), "the box offers exactly the named snack")
	var good: String = globals.profile_path
	var before := saved()
	globals.profile_path = "user://missing/directory/profile.json"
	button.pressed.emit()
	check(action_is("Take Oat Crunch Tin") and not globals.profile["flags"].has(CARRIED) and saved() == before,
		"failed pickup leaves the tin available")
	globals.profile_path = good
	button.pressed.emit()
	check(committed(CARRIED) and not committed(DELIVERED) and STORE.load_profile()["badges"] == ["first_pickup"],
		"pickup commits the tin without awarding the badge")
	before = saved()
	button.pressed.emit()
	check(saved() == before, "pressing at the emptied supply box does not rewrite the save")
	park.call("_catch_player")
	player.global_position = SPAWN
	button.pressed.emit()
	check(globals.phase == "caught" and saved() == before, "caught interaction cannot deliver the tin")
	await create_timer(1.5).timeout
	check(player.position == SPAWN and globals.phase == "collect" and action_is("Deliver Oat Crunch Tin"),
		"catch retry returns to trailhead with delivery available")
	check(objective.text.contains("trailhead steward") and saved() == before,
		"catch retains the return objective and committed tin")


func _deliver() -> void:
	check(action_is("Deliver Oat Crunch Tin"), "fresh process retains the carried tin")
	var good: String = globals.profile_path
	var before := saved()
	globals.profile_path = "user://missing/directory/profile.json"
	button.pressed.emit()
	check(action_is("Deliver Oat Crunch Tin") and not globals.profile["flags"].has(DELIVERED)
		and globals.profile["badges"] == ["first_pickup"] and saved() == before,
		"failed delivery advances neither the live nor durable reward")
	globals.profile_path = good
	button.pressed.emit()
	var reward := STORE.load_profile()
	check(committed(DELIVERED) and reward["badges"] == ["first_pickup", BADGE],
		"one durable commit contains both delivery and the single new badge")
	check(objective.text.contains("Reedbed Runner") and objective.text.contains("hub"),
		"completion names the reward and where to see it")
	check(reward["tokens"] == 7 and reward["journal"] == ["acorn:1"]
		and reward["counters"] == {"acorns": 3} and globals.acorns == 0 and reward["runs"] == 0,
		"delivery leaves tokens, journal, acorns and run counters alone")
	before = saved()
	check(not action_is("Deliver Oat Crunch Tin") and saved() == before, "delivery action is gone; the steward now offers a different job")


func _resume() -> void:
	var before := saved()
	check(committed(DELIVERED) and objective.text.contains("Reedbed Runner"), "completion survives relaunch")
	if action_is("Deliver Oat Crunch Tin"):
		button.pressed.emit() # Exercise a mistakenly restored delivery without starting the next job.
	await at(NOTICE)
	button.pressed.emit()
	await at(SUPPLY)
	button.pressed.emit()
	check(saved() == before and STORE.load_profile()["badges"] == ["first_pickup", BADGE],
		"revisiting steward, notice and box cannot replay the badge")
	park.call("_on_back_to_hub_pressed")
	for frame in range(90):
		if current_scene != null and current_scene.scene_file_path == "res://scenes/hub.tscn":
			break
		await process_frame
	var hub := current_scene
	var shelf := hub.get_node_or_null("%BadgeRegistryButton") as Button
	check(shelf != null, "can return to the existing hub registry")
	if shelf == null:
		return
	before = saved()
	shelf.pressed.emit()
	var labels: Array[String] = []
	for row in hub.get_node("%RowList").get_children():
		if row is Label:
			labels.append(row.text)
	var count := hub.get_node("%RegistryCount") as Label
	check(labels.count("Reedbed Runner") == 1 and labels.count("Locked badge") == 4
		and count.text == "2 / 6 EARNED", "actual registry renders the new badge once and keeps other names locked")
	check(saved() == before, "viewing the badge registry does not write the save")
