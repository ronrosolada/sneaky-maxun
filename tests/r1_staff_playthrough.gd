extends SceneTree
## Adapted from the independently verified Reedbed playthrough (t_6ff83321). No game source changes, profile seeding,
## pose overrides, direct quest calls, or disabled player physics.
const HUB := "res://scenes/hub.tscn"
const PARK := "res://scenes/main.tscn"
const SAVE := "user://profile.json"
const SPAWN := Vector2(720, 1160)
const PARCEL := Vector2(1040, 970)
const APPROACH := Vector2(580, 1196)
const DECK := Vector2(580, 1304)
const SIGN := Vector2(580, 1375)
const NOTICE := Vector2(624, 1396)
const BOX := Vector2(535, 1304)
var g: Node
var p: CharacterBody2D
var action: Button
var objective: Label
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func ck(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
	print("PLAY ", "PASS" if ok else "FAIL", ": ", label)
	return ok

func finish() -> void:
	print("PLAY: %d/%d passed" % [checks - failures, checks])
	# Drain the headless audio mixer after unloading this harness's scene.
	if current_scene != null:
		unload_current_scene()
		await frames(3)
	OS.delay_msec(250)
	quit(0 if failures == 0 else 1)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func scene_is(path: String) -> bool:
	for i in 180:
		if current_scene != null and current_scene.scene_file_path == path:
			await frames(4)
			return true
		await process_frame
	return false

func durable() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE)) if FileAccess.file_exists(SAVE) else null
	return parsed if parsed is Dictionary else {}

func flag(id: String) -> bool:
	return durable().get("flags", {}).get(id, false) == true

func click(b: Button) -> void:
	if b == null or not b.is_visible_in_tree():
		ck(false, "GUI button is visible before mouse click")
		return
	var point := b.get_global_rect().get_center()
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.global_position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		root.push_input(e, true)
		await frames(2)
	await frames(4)

func key() -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_E
		e.pressed = pressed
		root.push_input(e, true)
		await frames(2)

func act(label: String, mouse := false) -> void:
	if ck(action.is_visible_in_tree() and action.text == label,
			"action '%s' (actual: '%s')" % [label, action.text]):
		if mouse:
			await click(action)
		else:
			await key()

func walk(target: Vector2, allow_catch := false) -> bool:
	# Drive the game's touch-movement vector (after touch normalization),
	# letting CharacterBody2D execute velocity, collision and every physics tick.
	for i in 240:
		if g.phase == "caught" or p.position.distance_to(target) <= 5.0:
			break
		g.touch_move = p.position.direction_to(target)
		await physics_frame
	g.touch_move = Vector2.ZERO
	await frames(4)
	if allow_catch and g.phase == "caught":
		return false
	return ck(p.position.distance_to(target) <= 9.0,
		"walk to %s, reached %s, phase %s" % [target, p.position, g.phase])

func route(points: Array) -> bool:
	for pos in points:
		if not await walk(pos):
			return false
	return true

func _run() -> void:
	g = root.get_node("Globals")
	var stage := OS.get_cmdline_user_args()[0]
	var before := FileAccess.get_file_as_string(SAVE) if FileAccess.file_exists(SAVE) else ""
	ck(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK, "load configured main scene")
	if stage == "start":
		ck(before.is_empty(), "no pre-existing save")
		if not ck(await scene_is(HUB), "fresh boot lands at hub"):
			finish()
			return
		await click(current_scene.get_node("%PlayButton"))
	if stage in ["registry", "verify_staff"]:
		await registry(before)
		if stage == "registry" and failures == 0:
			await work_shift()
		finish()
		return
	if not ck(await scene_is(PARK), "normal park entry/resume"):
		finish()
		return
	if stage != "start":
		ck(FileAccess.get_file_as_string(SAVE) == before, "normal relaunch does not rewrite the save")
	p = current_scene.get_node("Player") as CharacterBody2D
	action = current_scene.find_child("CampgroundAction", true, false) as Button
	objective = current_scene.find_child("CampgroundObjective", true, false) as Label
	ck(p.position == SPAWN and p.is_physics_processing(), "trailhead spawn with player physics enabled")
	match stage:
		"start": await start()
		"pickup": await pickup()
		"deliver": await deliver()
		_: ck(false, "unknown phase")
	finish()

func start() -> void:
	await act("Accept request", true)
	ck(flag("picnic_parcel_accepted"), "picnic request durable")
	if not await route([Vector2(905, 1100), PARCEL]):
		return
	await act("Pick up parcel")
	ck(flag("picnic_parcel_carried"), "parcel pickup durable")
	# The ranger can legitimately catch a walking player here. Sneak home;
	# if caught anyway, accept the actual game retry rather than teleporting.
	g.touch_sneak = true
	var returned := await return_with_parcel()
	g.touch_sneak = false
	if not returned:
		return
	await act("Return parcel", true)
	ck(flag("campground_helper_pass") and objective.text.contains("southwest boardwalk"), "Helper Pass earned; direction points to boardwalk")
	if not await walk(APPROACH):
		return
	await act("Show Helper Pass")
	ck(flag("campground_boardwalk_open"), "boardwalk unlock durable")
	if not await route([DECK, SIGN]):
		return
	await act("Read lookout sign")
	ck(objective.text.contains("Wind bends the reeds") and objective.text.contains("snack notice"), "lookout sign points to snack notice")
	if not await walk(NOTICE):
		return
	await act("Read snack notice", true)
	ck(flag("reedbed_snack_accepted") and objective.text.contains("supply box"), "reading notice saves and advances to supply box")

func return_with_parcel() -> bool:
	if await walk(Vector2(905, 1100), true):
		if await walk(SPAWN, true):
			return true
	if g.phase != "caught":
		return false
	print("PLAY NOTE: natural ranger catch while returning with parcel")
	for i in 150:
		if g.phase == "collect":
			break
		await physics_frame
	await frames(4)
	return ck(g.phase == "collect" and p.position == SPAWN and flag("picnic_parcel_carried"),
		"natural catch retry retains parcel at trailhead")

func pickup() -> void:
	ck(flag("reedbed_snack_accepted") and objective.text.contains("supply box"), "notice objective restored from disk")
	if not await route([APPROACH, DECK, BOX]):
		return
	await act("Take Oat Crunch Tin", true)
	ck(flag("reedbed_snack_carried") and not durable().get("badges", []).has("reedbed_runner"), "tin durable and does not award badge early")
	if not await route([DECK, APPROACH]):
		return
	var before := FileAccess.get_file_as_string(SAVE)
	# Trigger the real park alert/catch/retry pipeline at the threshold; no direct catch or respawn call.
	g.alert = 1.1
	await frames(3)
	ck(g.phase == "caught" and not action.is_visible_in_tree(), "catch blocks quest input")
	await key()
	for i in 150:
		if g.phase == "collect":
			break
		await physics_frame
	await frames(4)
	ck(p.position == SPAWN and g.phase == "collect", "automatic catch retry returns to trailhead")
	ck(objective.text.contains("trailhead steward") and action.text == "Deliver Oat Crunch Tin" and FileAccess.get_file_as_string(SAVE) == before,
		"carry objective and save unchanged after catch retry")

func deliver() -> void:
	ck(objective.text.contains("Tin in hand") and flag("reedbed_snack_carried"), "carried objective restored on new boot")
	await act("Deliver Oat Crunch Tin", true)
	var b: Array = durable().get("badges", [])
	ck(flag("reedbed_snack_delivered") and b.count("reedbed_runner") == 1 and objective.text.contains("Badge Registry"), "delivery commits one runner badge and points to registry")
	ck(action.text == "Accept Boardwalk Safety Check", "badge unlocks the steward job offer")
	var back := current_scene.find_child("BackToHubButton", true, false) as Button
	await click(back)
	ck(await scene_is(HUB) and durable().get("last_zone") == "hub", "real BACK TO HUB click saves destination")

func registry(before: String) -> void:
	if not ck(await scene_is(HUB), "fresh process resumes in hub after completed quest"):
		return
	ck(flag("reedbed_snack_delivered") and durable().get("badges", []).count("reedbed_runner") == 1, "relaunch sees delivered flag and exactly one durable badge")
	var hub := current_scene
	await click(hub.get_node("%BadgeRegistryButton"))
	var labels: Array[String] = []
	for row in hub.get_node("%RowList").get_children():
		if row is Label:
			labels.append(row.text)
	ck(hub.get_node("%RegistryPanel").visible and labels.count("Reedbed Runner") == 1,
		"registry renders one Reedbed Runner row: %s (counter: %s)" % [str(labels), hub.get_node("%RegistryCount").text])
	await click(hub.get_node("%RegistryBackButton"))
	ck(not hub.get_node("%RegistryPanel").visible and hub.get_node("%PlayButton").is_visible_in_tree(), "registry returns to playable hub")
	ck(FileAccess.get_file_as_string(SAVE) == before, "normal boot and registry navigation do not rewrite save")
	if OS.get_cmdline_user_args()[0] == "verify_staff":
		ck(flag("campground_staff"), "staff recognition still durable on fresh boot")
		await click(hub.get_node("%PlayButton"))
		if ck(await scene_is(PARK), "can return as staff"):
			var hud := current_scene.find_child("CampgroundObjective", true, false) as Label
			ck(hud.text.contains("Campground Staff") and hud.text.contains("shortcut"), "recognition and benefit shown again")


func work_shift() -> void:
	await click(current_scene.get_node("%PlayButton"))
	if not ck(await scene_is(PARK), "re-enter campground after viewing the badge"):
		return
	p = current_scene.get_node("Player") as CharacterBody2D
	action = current_scene.find_child("CampgroundAction", true, false) as Button
	objective = current_scene.find_child("CampgroundObjective", true, false) as Label
	ck(objective.text.contains("two posts") and objective.text.contains("east shortcut"), "offer explains the work and benefit")
	await act("Accept Boardwalk Safety Check", true)
	ck(flag("boardwalk_check_accepted") and objective.text.contains("entrance post"), "acceptance saves and points to entrance post")
	if not await route([APPROACH, Vector2(580, 1280)]):
		return
	await act("Inspect entrance post")
	ck(flag("boardwalk_entrance_checked") and objective.text.contains("far post"), "first inspection saves and points to far post")
	if not await walk(Vector2(580, 1405)):
		return
	await act("Inspect far post", true)
	ck(flag("boardwalk_far_checked") and not flag("campground_staff") and objective.text.contains("steward"),
		"second inspection saves and points back to the steward")
	if not await route([APPROACH, SPAWN]):
		return
	await act("Report safety check")
	ck(flag("campground_staff") and objective.text.contains("Campground Staff"), "report earns staff recognition")
	var before := FileAccess.get_file_as_string(SAVE)
	await key()
	ck(before == FileAccess.get_file_as_string(SAVE), "repeat E does not rewrite the reward")
	# Reach the boardwalk from the camp side via the new opening, then walk back through it.
	if not await route([Vector2(718, 1260), Vector2(718, 1372), Vector2(620, 1372), Vector2(718, 1372), Vector2(718, 1260), SPAWN]):
		return
	ck(before == FileAccess.get_file_as_string(SAVE), "traversing the shortcut does not award anything again")
	await click(current_scene.find_child("BackToHubButton", true, false) as Button)
	ck(await scene_is(HUB) and durable().get("last_zone") == "hub", "staff can still exit normally")
