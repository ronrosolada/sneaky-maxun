extends "res://tests/r1_staff_playthrough.gd"
## Reuse the real fresh-profile job ladder, then play the caches out of clue
## order across process boots. Movement goes through player physics throughout.
const REED := Vector2(732, 1372)
const ROCK := Vector2(490, 1148)
const RADIO := Vector2(1676, 1158)
const REED_ID := "tape:reed-whistle"
const ROCK_ID := "tape:stone-step"
const RADIO_ID := "tape:picnic-frequency"
const ALL_IDS := [REED_ID, ROCK_ID, RADIO_ID]

func _run() -> void:
	var stage := OS.get_cmdline_user_args()[0]
	if stage not in ["find_remaining", "verify_tapes"]:
		await super._run()
		return
	g = root.get_node("Globals")
	var before := FileAccess.get_file_as_string(SAVE)
	ck(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK, "boot normal main scene")
	if stage == "find_remaining":
		if ck(await scene_is(PARK), "mid-hunt relaunch resumes the park"):
			ck(FileAccess.get_file_as_string(SAVE) == before, "boot did not rewrite the profile")
			bind_park()
			await find_remaining()
	elif ck(await scene_is(HUB), "finished hunt relaunches at hub"):
		await verify_tapes(before)
	finish()

func bind_park() -> void:
	p = current_scene.get_node("Player") as CharacterBody2D
	action = current_scene.find_child("CampgroundAction", true, false) as Button
	objective = current_scene.find_child("CampgroundObjective", true, false) as Label
	ck(p.position == SPAWN and p.is_physics_processing(), "trailhead spawn and normal physics")

func owned(id: String) -> int:
	return durable().get("journal", []).count(id)

func start() -> void:
	ck(not objective.text.contains("Campground tapes"), "cache clues not offered before Staff")
	if not await walk(ROCK):
		return
	await key()
	ck(not action.is_visible_in_tree() and owned(ROCK_ID) == 0, "rock cache cannot award before Staff")
	if await walk(SPAWN):
		await super.start()

func work_shift() -> void:
	await super.work_shift()
	if failures != 0:
		return
	await click(current_scene.get_node("%PlayButton"))
	if not ck(await scene_is(PARK), "return as Staff to solve the cache clues"):
		return
	bind_park()
	if not ck(objective.text.contains("Campground tapes · 0/3") and objective.text.contains("park sign") and objective.text.contains("east shortcut") and objective.text.contains("picnic radio"), "Staff HUD shows three distinct cache clues"):
		return
	if not await route([Vector2(718, 1260), REED]):
		return
	# Block only the staging path on the isolated profile. Real SaveStore must
	# refuse, preserve the existing bytes, and leave the interaction retryable.
	var before := FileAccess.get_file_as_string(SAVE)
	ck(DirAccess.make_dir_absolute(SAVE + ".tmp") == OK, "install staging failure fixture")
	await act("Search reed marker", true)
	ck(FileAccess.get_file_as_string(SAVE) == before and owned(REED_ID) == 0 and not g.profile["journal"].has(REED_ID), "failed write publishes no tape, even in memory")
	ck(action.visible and objective.text.contains("0/3") and action.get_parent().get_child(1).text == "Could not save. Try again.", "failure feedback and retryable cache")
	ck(DirAccess.remove_absolute(SAVE + ".tmp") == OK, "remove staging failure fixture")
	await act("Search reed marker", true)
	ck(owned(REED_ID) == 1 and objective.text.contains("1/3") and not objective.text.contains("reed marker"), "tape two first, exactly once, and solved clue removed")
	ck(action.get_parent().get_child(1).text == "Tape found: Reed Whistle", "successful durable award names the tape")
	before = FileAccess.get_file_as_string(SAVE)
	await key()
	ck(not action.is_visible_in_tree() and FileAccess.get_file_as_string(SAVE) == before, "repeat E cannot rewrite or award tape again")
	# Use the real alert threshold and automatic retry, not a respawn call.
	g.alert = 1.1
	await frames(3)
	ck(g.phase == "caught" and not action.is_visible_in_tree(), "catch blocks cache input")
	await key()
	for i in 150:
		if g.phase == "collect":
			break
		await physics_frame
	await frames(4)
	ck(g.phase == "collect" and p.position == SPAWN and objective.text.contains("1/3"), "automatic retry returns with the clue count")
	ck(FileAccess.get_file_as_string(SAVE) == before and objective.text.contains("park sign") and objective.text.contains("picnic radio"), "catch leaves tape and both unsolved clues intact")

func find_remaining() -> void:
	ck(owned(REED_ID) == 1 and objective.text.contains("1/3") and not objective.text.contains("reed marker"), "first tape restored after quit/relaunch")
	# Go around the south end of the picnic fence, not through it.
	if not await route([Vector2(810, 1350), Vector2(1438, 1420), Vector2(1606, 1420), Vector2(1668, 1270), RADIO]):
		return
	await act("Search picnic radio")
	ck(owned(RADIO_ID) == 1 and objective.text.contains("2/3") and objective.text.contains("park sign"), "radio tape second, rock still discoverable")
	var saved_radio := FileAccess.get_file_as_string(SAVE)
	await key()
	ck(not action.is_visible_in_tree() and saved_radio == FileAccess.get_file_as_string(SAVE), "radio cannot award twice")
	if not await route([Vector2(1668, 1270), Vector2(1606, 1420), Vector2(1438, 1420), Vector2(810, 1350), Vector2(718, 1200), ROCK]):
		return
	await act("Search sign rock", true)
	ck(owned(ROCK_ID) == 1 and objective.text.contains("3/3") and objective.text.contains("Journal"), "rock tape completes hunt and points to journal")
	var before := FileAccess.get_file_as_string(SAVE)
	await key()
	ck(not action.is_visible_in_tree() and before == FileAccess.get_file_as_string(SAVE), "rock cannot award twice")
	for id in ALL_IDS:
		ck(owned(id) == 1, "one durable %s" % id)
	ck(durable().get("badges", []) == ["reedbed_runner"], "tapes add no badge")
	await click(current_scene.find_child("BackToHubButton", true, false) as Button)
	ck(await scene_is(HUB) and durable().get("last_zone") == "hub", "completed hunt can return to hub")

func verify_tapes(before: String) -> void:
	var hub := current_scene
	await click(hub.get_node("%JournalButton"))
	var section := hub.get_node_or_null("%TapeSection") as VBoxContainer
	if ck(section != null and section.is_visible_in_tree(), "separate tape section visible in Collection Journal"):
		var texts: Array[String] = []
		for child in section.get_children():
			if child is Label:
				texts.append(child.text)
		ck(texts == ["CAMPGROUND TAPES · 3 / 3", "Stone Step", "Reed Whistle", "Picnic Frequency"], "journal shows the three named tapes exactly once")
	ck(hub.get_node("%RowList").get_child_count() == 6 and hub.get_node("%RegistryCount").text.ends_with(" / 6 DISCOVERED"), "acorn journal keeps its own rows and denominator")
	var back := hub.get_node("%RegistryBackButton") as Button
	ck(root.get_visible_rect().encloses(back.get_global_rect()), "journal leaves the back button inside the viewport")
	await click(back)
	await click(hub.get_node("%BadgeRegistryButton"))
	ck((section == null or not section.is_visible_in_tree()) and hub.get_node("%RegistryCount").text == "1 / 6 EARNED", "badge view hides tapes and retains its own count")
	await click(hub.get_node("%RegistryBackButton"))
	ck(FileAccess.get_file_as_string(SAVE) == before, "relaunch and read-only journal/registry did not rewrite the save")
	await click(hub.get_node("%PlayButton"))
	if ck(await scene_is(PARK), "normal play still works after cache completion"):
		bind_park()
		ck(objective.text.contains("3/3"), "completed hunt still shown on park re-entry")
		if await walk(ROCK):
			var restored := FileAccess.get_file_as_string(SAVE)
			await key()
			ck(not action.is_visible_in_tree() and restored == FileAccess.get_file_as_string(SAVE), "collected cache stays inert on later outings")
