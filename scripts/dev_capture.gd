extends Node
## Development-only screenshot hook.
## Run with:  godot --path . -- --capture=/abs/path/shot.png
## It waits a few frames so the scene settles, saves a PNG, then quits.
##
## R0-E3 capture-matrix driver. When BOTH --capture= AND an explicit --zone=hub
## are present, --capture-view=journal|badges makes this driver send a real GUI
## click - a press + release InputEventMouseButton pair pushed through the
## viewport input pipeline, the same mechanism the selftest uses to press the
## park Back button - to the hub's %JournalButton / %BadgeRegistryButton, so the
## frame lands on the Journal or Badge Registry view exactly as a child's press
## would. This is a dev-only view-switch driver on the live hub scene: it runs
## the hub's own pressed -> _open_registry path, requests no zone, saves
## nothing, adds no shipping registry route, and leaves the bare --capture=
## park boot semantics untouched. It stays inert for players and for the
## headless selftest, which never passes --capture=.

const CAPTURE_PREFIX := "--capture="
const VIEW_PREFIX := "--capture-view="
const ZONE_PREFIX := "--zone="
const MOVE_PREFIX := "--capture-move="
const SETTLE_FRAMES := 45
const MOVE_SETTLE_FRAMES := 40

func _ready() -> void:
	var target := ""
	var view := ""
	var zone_hub := false
	var move_to := Vector2.INF
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(CAPTURE_PREFIX):
			target = arg.trim_prefix(CAPTURE_PREFIX)
		elif arg.begins_with(VIEW_PREFIX):
			view = arg.trim_prefix(VIEW_PREFIX)
		elif arg.begins_with(ZONE_PREFIX):
			zone_hub = arg.trim_prefix(ZONE_PREFIX) == "hub"
		elif arg.begins_with(MOVE_PREFIX):
			var parts := arg.trim_prefix(MOVE_PREFIX).split(",")
			if parts.size() == 2:
				move_to = Vector2(float(parts[0]), float(parts[1]))
	if target.is_empty():
		return
	# Let the scene load and settle before grabbing anything.
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
	if move_to != Vector2.INF:
		# Dev-only crossing probe: teleport the live player after the first
		# draw, then let the shipping sync path react for a few frames. This
		# exercises cached-canvas invalidation the way a real foot-line
		# crossing does, without changing phase or forcing a redraw.
		var scene := get_tree().current_scene
		var p = null if scene == null else scene.get("player")
		if p != null:
			p.global_position = move_to
			for i in MOVE_SETTLE_FRAMES:
				await get_tree().process_frame
		else:
			print("CAPTURE_DRIVER note: --capture-move ignored, no live park player")
	if view != "":
		if zone_hub:
			await _press_registry_button(view)
		else:
			print("CAPTURE_DRIVER note: --capture-view=%s ignored without an explicit --zone=hub; a bare capture keeps its park boot" % view)
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(target)
	_print_depth_probe()
	if err == OK:
		print("CAPTURE_OK %s" % target)
	else:
		print("CAPTURE_FAIL %d %s" % [err, target])
	get_tree().quit()


## Dev-only depth evidence: prints where the bench layers actually landed in
## this exact captured frame (world foot line, screen rect and foreground flag),
## so a review can crop the PNG at the right pixels instead of guessing from
## the camera. Inert unless --capture= is present, and it never touches state.
func _print_depth_probe() -> void:
	var scene := get_tree().current_scene
	if scene == null or not ("_bench_layer" in scene):
		return
	scene.sync_bench_layer()
	var player = scene.player
	var foot: float = player.global_position.y + player.FEET_OFFSET
	var xf := get_viewport().get_canvas_transform()
	var rows: Array[String] = []
	for d in scene._props:
		if String(d["name"]) != "bench":
			continue
		var screen: Vector2 = xf * Vector2(d["pos"])
		rows.append("%s pos=%s screen=(%.0f,%.0f) foot=%.1f foreground=%s" % [
			String(d["name"]), str(d["pos"]), screen.x, screen.y, float(d["sort_y"]),
			str(scene._bench_layer.is_foreground(float(d["sort_y"])))])
	print("CAPTURE_DEPTH player_pos=%s player_foot=%.1f player_screen=(%.0f,%.0f) benches=[%s]" % [
		str(player.global_position), foot,
		(xf * player.global_position).x, (xf * player.global_position).y, "; ".join(rows)])


## Sends a real GUI click to the requested registry button on the live hub.
## The hub is the current scene only under an explicit --zone=hub boot. The
## click is a press + release pair pushed through the viewport's input pipeline
## at the button's global centre, so the hub's own pressed signal (and
## therefore _open_registry) runs - not a direct call into the registry and not
## a shipping route. Mirrors the selftest's synthetic park Back click.
func _press_registry_button(view: String) -> void:
	var hub := get_tree().current_scene
	if hub == null:
		print("CAPTURE_DRIVER FAIL no current scene; cannot drive the '%s' view" % view)
		return
	var button: Button = null
	if view == "journal":
		button = hub.get_node_or_null("%JournalButton")
	elif view == "badges":
		button = hub.get_node_or_null("%BadgeRegistryButton")
	else:
		print("CAPTURE_DRIVER FAIL unknown --capture-view '%s' (expected journal or badges)" % view)
		return
	if button == null:
		print("CAPTURE_DRIVER FAIL hub exposes no button for view '%s'" % view)
		return
	# Give the layout a few frames so the hit-test rect covers the button.
	for i in 4:
		await get_tree().process_frame
	var click_at: Vector2 = button.get_global_rect().get_center()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = click_at
	down.global_position = click_at
	down.pressed = true
	get_viewport().push_input(down, true)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = click_at
	up.global_position = click_at
	up.pressed = false
	get_viewport().push_input(up, true)
	# Let the view switch and its rows render before the grab.
	for i in 10:
		await get_tree().process_frame
	var panel := hub.get_node_or_null("%RegistryPanel")
	var title := hub.get_node_or_null("%RegistryTitle")
	var count := hub.get_node_or_null("%RegistryCount")
	print("CAPTURE_DRIVER view=%s button=%s panel_visible=%s title='%s' count='%s'" % [
		view, button.name,
		str(panel != null and panel.visible),
		str(title.text) if title != null else "?",
		str(count.text) if count != null else "?"])