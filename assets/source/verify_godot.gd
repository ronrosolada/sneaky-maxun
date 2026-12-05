extends SceneTree
## Run with --script from any isolated project directory, and pass the repo root after --.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass the repository root after --")
		quit(1)
		return
	var repo := args[0]
	var manifest_file := FileAccess.open(repo.path_join("assets/manifest.json"), FileAccess.READ)
	if manifest_file == null:
		push_error("Could not read asset manifest")
		quit(1)
		return
	var manifest = JSON.parse_string(manifest_file.get_as_text())
	var count := 0
	for entry in manifest["files"]:
		var image := Image.load_from_file(repo.path_join(entry["path"]))
		var size := Vector2i(int(entry["pixel_size"][0]), int(entry["pixel_size"][1]))
		if image == null or image.get_size() != size or image.get_format() != Image.FORMAT_RGBA8:
			push_error("Invalid decoded asset: %s" % entry["path"])
			quit(1)
			return
		var texture := ImageTexture.create_from_image(image)
		if texture == null or Vector2i(texture.get_width(), texture.get_height()) != size:
			push_error("Texture creation failed: %s" % entry["path"])
			quit(1)
			return
		count += 1
	print("PASS: Godot %s decoded and created %d RGBA8 ImageTextures (headless)." % [Engine.get_version_info()["string"], count])
	quit()
