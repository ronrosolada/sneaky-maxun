extends "res://tests/r1_staff_playthrough.gd"
## Seed only prior progress. The real UI, clock, park, router and save store own the slice.
const Store := preload("res://scripts/save_store.gd")
const DONE := "campground_lantern_check_done"
const TAPES := ["tape:stone-step", "tape:reed-whistle", "tape:picnic-frequency"]
const SOUTH := Vector2(1025, 1045)
const NORTH := Vector2(820, 640)
const START := "Start Lantern Check"
const REPORT := "Report Lantern Check"

func _run() -> void:
	g = root.get_node("Globals")
	var stage := OS.get_cmdline_user_args()[0]
	if stage == "start":
		if not ck(not FileAccess.file_exists(SAVE), "fresh isolated profile"):
			finish()
			return
		var seed := Store.blank()
		for id in ["picnic_parcel_accepted", "picnic_parcel_carried", "campground_helper_pass", "campground_boardwalk_open", "reedbed_snack_accepted", "reedbed_snack_carried", "reedbed_snack_delivered", "boardwalk_check_accepted", "boardwalk_entrance_checked", "boardwalk_far_checked"]:
			seed.flags[id] = true
		seed.badges = ["reedbed_runner"]
		seed.journal = TAPES.duplicate()
		ck(Store.save_profile(seed, SAVE), "seed existing v2 profile with tapes but no Staff or Lantern Check")
		g.reload_profile()
	var before := FileAccess.get_file_as_string(SAVE)
	ck(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK, "load normal main scene")
	if stage == "start" and ck(await scene_is(HUB), "fresh hub entry"):
		await gate_state(false)
		await click(current_scene.get_node("%PlayButton"))
		if await bind_park():
			await exercise()
	elif stage == "resume" and await bind_park():
		await resume(before)
	elif stage == "open" and ck(await scene_is(HUB), "completed save boots at hub"):
		ck(FileAccess.get_file_as_string(SAVE) == before, "normal relaunch did not rewrite completed profile")
		await gate_state(true)
		ck(FileAccess.get_file_as_string(SAVE) == before, "open gate crossing notice is read-only")
		await click(current_scene.get_node("%PlayButton"))
		if await bind_park():
			await clock(0.9)
			ck(objective.text.contains("Lake Road open") and not action.visible, "completed patrol cannot be accepted again at dusk")
	finish()

func gate_state(open: bool) -> void:
	var gate := current_scene.get_node_or_null("%LakeRoadGate") as Button
	if not ck(gate != null, "hub has a Lake Road gate"):
		return
	ck(gate.disabled != open and gate.text.contains("OPEN" if open else "LOCKED"), "gate displays and enforces saved open/locked state")
	ck(root.get_visible_rect().encloses(gate.get_global_rect()), "gate is inside the hub viewport")
	var status := current_scene.get_node("%LakeRoadStatus") as Label
	await click(gate)
	ck(current_scene.scene_file_path == HUB and not g.is_zone_transitioning(), "gate never routes to an unimplemented zone")
	ck(status.text.contains("ends here" if open else "Lantern Check"), "gate gives boundary notice when open, or prerequisite when locked")
	ck(g.zone_scene("lake").is_empty(), "no lake zone catalog entry")

func bind_park() -> bool:
	if not ck(await scene_is(PARK), "normal park entry/relaunch"):
		return false
	p = current_scene.get_node("Player") as CharacterBody2D
	action = current_scene.find_child("CampgroundAction", true, false) as Button
	objective = current_scene.find_child("CampgroundObjective", true, false) as Label
	return true

func clock(t: float) -> void:
	# Jump to just before dusk to avoid an 86-second idle. The park advances
	# the unpinned clock on its ordinary _process path.
	g.day_time = t
	await frames(5)

func exercise() -> void:
	await clock(0.9)
	ck(action.text != START, "even at dusk three tapes alone are insufficient")
	await act("Report safety check")
	var seed := g.profile.duplicate(true) as Dictionary
	seed.journal.erase(TAPES[0])
	ck(Store.save_profile(seed, SAVE), "seed Staff with one tape missing")
	g.reload_profile()
	await frames(4)
	ck(action.text != START and objective.text.contains("2/3") and objective.text.contains("Lantern Check"), "Staff sees the missing tape requirement")
	if not await walk(Vector2(490, 1148)):
		return
	await act("Search sign rock")
	if not await walk(SPAWN):
		return
	await clock(0.4)
	ck(g.day_phase == "day" and not action.visible and objective.text.contains("dusk"), "daytime shows the wait hint, not the start action")
	await clock(g.DUSK_AT - 0.01)
	for i in 160:
		if g.day_phase == "dusk":
			break
		await physics_frame
	await frames(4)
	if not ck(g.day_phase == "dusk" and action.visible and action.text == START, "clock crossing into dusk makes steward offer Lantern Check"):
		return
	var before := FileAccess.get_file_as_string(SAVE)
	await act(START, true)
	ck(objective.text.contains("0/2") and objective.text.contains("north"), "accepted challenge points to first lantern")
	ck(FileAccess.get_file_as_string(SAVE) == before, "accepting the patrol does not write the save")
	if not await walk(SOUTH):
		return
	# Movement may discover an acorn. Isolate the patrol action from that write.
	before = FileAccess.get_file_as_string(SAVE)
	if not await first_post():
		return
	ck(FileAccess.get_file_as_string(SAVE) == before, "one post is outing state only")
	g.alert = 1.1
	await frames(3)
	ck(g.phase == "caught" and not action.is_visible_in_tree(), "real catch threshold blocks action")
	for i in 160:
		if g.phase == "collect":
			break
		await physics_frame
	await frames(4)
	ck(p.position == SPAWN and action.text == START and objective.text.contains("retry"), "automatic respawn offers retry at dusk")
	ck(FileAccess.get_file_as_string(SAVE) == before, "capture preserves all earlier durable progress")
	await act(START)
	ck(objective.text.contains("0/2"), "retry starts with neither post checked")
	await first_post()

func first_post() -> bool:
	if not await walk(SOUTH):
		return false
	await act("Light Meadow Lantern")
	var ok := ck(objective.text.contains("1/2") and objective.text.contains("west"), "meadow post advances once and points to ridge")
	await key()
	ck(objective.text.contains("1/2") and not action.visible, "repeat on meadow cannot count as the ridge post")
	return ok

func resume(before: String) -> void:
	ck(FileAccess.get_file_as_string(SAVE) == before and g.day_phase == "morning" and not flag(DONE), "quit mid-check resumes at morning without changing the save")
	await clock(0.9)
	await act(START)
	ck(objective.text.contains("0/2"), "relaunch discarded the previous outing's post")
	if not await first_post():
		return
	# Wait in the meadow bush until the ranger heads up the east side.
	# This is a route timing cue, not a guard pose/state override.
	var ranger := get_nodes_in_group("guards")[0] as CharacterBody2D
	for i in 540:
		if g.phase == "caught" or ranger.position.x > 1035.0 and ranger.position.y < 870.0:
			break
		await physics_frame
	if not ck(g.phase == "collect" and g.hidden and ranger.position.y < 870.0, "shelter in the meadow bushes until the ranger turns north (phase %s, hidden %s, ranger %s)" % [g.phase, g.hidden, ranger.position]):
		return
	if not await route([Vector2(900, 875), NORTH]):
		return
	await act("Light Ridge Lantern", true)
	ck(objective.text.contains("2/2") and objective.text.contains("steward"), "both posts point back to steward")
	if not await route([Vector2(835, 830), Vector2(850, 990), SPAWN]):
		return
	var bytes := FileAccess.get_file_as_string(SAVE)
	var old_profile := g.profile.duplicate(true) as Dictionary
	ck(DirAccess.make_dir_absolute(SAVE + ".tmp") == OK, "block SaveStore staging path")
	await act(REPORT)
	ck(FileAccess.get_file_as_string(SAVE) == bytes and g.profile == old_profile and not flag(DONE), "failed report cannot publish a false unlock or reward")
	ck(action.visible and action.get_parent().get_child(1).text == "Could not save. Try again.", "failed save is visible and report remains retryable")
	ck(DirAccess.remove_absolute(SAVE + ".tmp") == OK, "restore staging path")
	await act(REPORT, true)
	old_profile.flags[DONE] = true
	ck(flag(DONE) and g.profile == old_profile and objective.text.contains("Lake Road open"), "success saves exactly the one unlock, preserving prior profile")
	bytes = FileAccess.get_file_as_string(SAVE)
	await key()
	ck(not action.visible and FileAccess.get_file_as_string(SAVE) == bytes, "repeated report cannot save or grant twice")
	await click(current_scene.find_child("BackToHubButton", true, false) as Button)
	if ck(await scene_is(HUB), "completion can return normally to hub"):
		await gate_state(true)
