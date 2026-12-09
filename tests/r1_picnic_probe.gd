extends SceneTree

const STORE := preload("res://scripts/save_store.gd")
const PARK := "res://scenes/main.tscn"
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	print("R1 ", "PASS" if ok else "FAIL", ": ", label)
	if not ok:
		failures += 1

func finish() -> void:
	print("R1: %d/%d passed" % [checks - failures, checks])
	quit(0 if failures == 0 else 1)

func reaches(player: CharacterBody2D, from: Vector2, toward: Vector2) -> bool:
	player.global_position = from
	await physics_frame
	await physics_frame
	return not player.test_move(player.global_transform, toward - from)

func _run() -> void:
	var mode: String = OS.get_cmdline_user_args()[0]
	var globals = root.get_node("Globals")
	if mode == "start":
		var seed := STORE.blank()
		seed["last_zone"] = "park"
		seed["tokens"] = 7
		seed["journal"] = ["acorn:1"]
		check(STORE.save_profile(seed), "seed an ordinary R0 profile")
		globals.reload_profile()
	check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK, "start configured main scene")
	for frame in range(90):
		if current_scene != null and current_scene.scene_file_path == PARK:
			break
		await process_frame
	check(current_scene != null and current_scene.scene_file_path == PARK, "normal launch resumes in park")
	var park := current_scene
	var quest := park.get_node_or_null("CampgroundQuest")
	check(quest != null, "park has the picnic parcel and playable boardwalk")
	if quest == null:
		finish()
		return
	var p := park.get_node("Player") as CharacterBody2D
	p.set_physics_process(false)
	var button := park.find_child("CampgroundAction", true, false) as Button
	var text := park.find_child("CampgroundObjective", true, false) as Label
	var steward := Vector2(760, 1115)
	var parcel := Vector2(1060, 963)
	var approach := Vector2(580, 1200)
	var inside := Vector2(580, 1340)
	check(p.position == Vector2(720, 1160), "relaunch starts at trailhead")
	if mode == "start":
		p.position = parcel
		await process_frame
		await process_frame
		check(not button.visible, "parcel is not actionable before accepting")
		check(not await reaches(p, approach, inside), "real body is blocked by the locked boardwalk")
		button.pressed.emit()
		check(not STORE.load_profile()["flags"].has("picnic_parcel_accepted"), "gate before reward cannot accept at a distance or open")
		p.position = steward
		await process_frame
		await process_frame
		check(button.visible and button.text == "Accept request", "steward offers explicit acceptance")
		button.pressed.emit()
		check(STORE.load_profile()["flags"].get("picnic_parcel_accepted", false), "acceptance commits on press")
		button.pressed.emit()
		check(not STORE.load_profile()["flags"].has("picnic_parcel_carried"), "steward cannot skip retrieval")
		p.position = parcel
		await process_frame
		await process_frame
		check(button.visible and button.text == "Pick up parcel", "marked parcel is actionable")
		button.pressed.emit()
		check(STORE.load_profile()["flags"].get("picnic_parcel_carried", false), "pickup is committed before UI advances")
		park.call("_catch_player")
		button.pressed.emit()
		check(globals.phase == "caught" and not STORE.load_profile()["flags"].has("campground_helper_pass"), "caught interaction cannot advance")
		await create_timer(1.5).timeout
		check(p.position == Vector2(720, 1160) and globals.phase == "collect", "automatic catch retry returns to trailhead")
		check(text.text.contains("Return"), "retry gives the return objective, not a new parcel")
	elif mode == "deliver":
		check(text.text.contains("Return"), "new process retains carried parcel")
		var good: String = globals.profile_path
		globals.profile_path = "user://missing/directory/profile.json"
		button.pressed.emit()
		check(not globals.profile["flags"].has("campground_helper_pass") and text.text.contains("Return"), "failed delivery save does not advance live state")
		check(not STORE.load_profile()["flags"].has("campground_helper_pass"), "failed delivery does not grant a durable pass")
		globals.profile_path = good
		button.pressed.emit()
		var rewarded := STORE.load_profile()
		check(rewarded["flags"].get("campground_helper_pass", false), "delivery commits one durable Helper Pass")
		var saved := FileAccess.get_file_as_string(STORE.DEFAULT_PATH)
		button.pressed.emit()
		check(FileAccess.get_file_as_string(STORE.DEFAULT_PATH) == saved, "repeated delivery does not even rewrite the save")
		check(not await reaches(p, approach, inside), "pass alone does not bypass the gate")
		button.pressed.emit()
		await physics_frame
		await physics_frame
		check(STORE.load_profile()["flags"].get("campground_boardwalk_open", false), "presenting the pass commits the unlock")
		check(await reaches(p, approach, inside), "opened boardwalk is physically traversable")
		check(rewarded["tokens"] == 7 and rewarded["journal"] == ["acorn:1"] and rewarded["badges"].is_empty() and globals.acorns == 0, "helper loop leaves the acorn economy and badges alone")
	else:
		var before := FileAccess.get_file_as_string(STORE.DEFAULT_PATH)
		check(text.text.contains("Helper Pass"), "new process shows earned pass")
		check(await reaches(p, approach, inside), "new process restores the open boardwalk collider")
		p.position = inside
		await process_frame
		await process_frame
		check(button.visible and button.text == "Read lookout sign", "inside the boardwalk there is a playable lookout")
		button.pressed.emit()
		check(text.text.contains("Reedbed"), "reading the sign reveals the lookout")
		p.position = steward
		button.pressed.emit()
		check(FileAccess.get_file_as_string(STORE.DEFAULT_PATH) == before, "revisit after relaunch cannot reward again")
	finish()
