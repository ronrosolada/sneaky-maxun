extends Node
## Development-only screenshot hook.
## Run with:  godot --path . -- --capture=/abs/path/shot.png
## It waits a few frames so the scene settles, saves a PNG, then quits.

func _ready() -> void:
	var target := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			target = arg.trim_prefix("--capture=")
	if target.is_empty():
		return
	for i in 45:
		await get_tree().process_frame
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(target)
	if err == OK:
		print("CAPTURE_OK %s" % target)
	else:
		print("CAPTURE_FAIL %d %s" % [err, target])
	get_tree().quit()