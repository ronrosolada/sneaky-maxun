extends SceneTree

const STORE := preload("res://scripts/save_store.gd")
const HUB := "res://scenes/hub.tscn"
const PARK := "res://scenes/main.tscn"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("R0 ", "PASS" if ok else "FAIL", ": ", label)
	if not ok:
		failures += 1

func wait_scene(path: String) -> bool:
	for frame in range(90):
		if current_scene != null and current_scene.scene_file_path == path:
			return true
		await process_frame
	return false

func _run() -> void:
	var mode: String = OS.get_cmdline_user_args()[0]
	var globals = root.get_node("Globals")
	var path := STORE.DEFAULT_PATH
	if mode == "seed":
		var p := STORE.blank()
		p["tokens"] = 7
		p["journal"] = ["park-acorn-1"]
		p["best_time"] = 65.0
		check(STORE.save_profile(p, path), "seed committed profile")
	elif mode == "interrupt":
		var p := STORE.load_profile(path)
		p["tokens"] = 99
		STORE.save_profile(p, path)
		check(false, "save did not get interrupted")
	elif mode == "future-backup":
		var backup := path + ".old"
		var future := '{"version":999,"tokens":42}'
		var file := FileAccess.open(backup, FileAccess.WRITE)
		file.store_string(future)
		file.close()
		check(STORE.load_profile(path)["tokens"] == 0, "future backup does not become live progress")
		check(not STORE.save_profile(STORE.blank(), path) and not FileAccess.file_exists(path)
			and not FileAccess.file_exists(path + ".tmp") and FileAccess.get_file_as_string(backup) == future,
			"future backup is protected while primary is missing")
	elif mode in ["recover", "recover-save"]:
		var p := STORE.load_profile(path)
		check(p["tokens"] == 7 and p["journal"] == ["park-acorn-1"] and p["best_time"] == 65.0,
			"load the committed profile after a kill at rename, not blank or staged progress")
		if mode == "recover-save":
			p["tokens"] = 8
			check(STORE.save_profile(p, path), "save after recovery")
			check(STORE.load_profile(path)["tokens"] == 8, "new progress persisted after recovery")
			var backup: Variant = JSON.parse_string(FileAccess.get_file_as_string(path + ".old"))
			check(backup is Dictionary and backup.get("tokens") == 7,
				"previous committed profile still backed up")
	else:
		var before := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
		check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK, "start configured main scene")
		var target := PARK if mode == "resume-park" else HUB
		check(await wait_scene(target), "normal launch in " + target)
		if current_scene == null or current_scene.scene_file_path != target:
			quit(1)
			return
		if not before.is_empty():
			check(FileAccess.get_file_as_string(path) == before, "boot leaves the saved profile unchanged")
		if mode == "enter-park":
			globals.profile["flags"]["r0_park_probe"] = true
			current_scene.get_node("%PlayButton").pressed.emit()
			var saved := STORE.load_profile(path)
			check(current_scene.scene_file_path == HUB and saved["flags"].get("r0_park_probe", false), "PLAY saves dirty profile before scene change")
			check(saved.get("last_zone") == "park", "PLAY saves intended destination before scene change")
			check(await wait_scene(PARK), "park scene loaded via PLAY")
		elif mode == "resume-park":
			check(globals.profile["flags"].get("r0_park_probe", false), "park relaunch retains transition save")
			globals.profile["flags"]["r0_hub_probe"] = true
			var back: Button
			for node in current_scene.find_children("*", "Button", true, false):
				if node.text == "BACK TO HUB":
					back = node
					break
			check(back != null, "park has live back button")
			if back != null:
				back.pressed.emit()
				var saved := STORE.load_profile(path)
				check(current_scene.scene_file_path == PARK and saved["flags"].get("r0_hub_probe", false), "BACK saves dirty profile before scene change")
				check(saved.get("last_zone") == "hub", "BACK saves intended destination before scene change")
				check(await wait_scene(HUB), "hub scene loaded via BACK")
		elif mode == "resume-hub":
			check(globals.profile["flags"].get("r0_hub_probe", false), "hub relaunch retains transition save")
	await create_timer(0.2).timeout
	quit(1 if failures else 0)
