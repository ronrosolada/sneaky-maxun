extends Node2D
## The campground jobs. The park owns catch/retry and movement; this node
## owns the landmarks, local interaction and projection of saved flags.

const Store := preload("res://scripts/save_store.gd")
const Progress := preload("res://scripts/progress.gd")
const ACCEPTED := "picnic_parcel_accepted"
const CARRIED := "picnic_parcel_carried"
const PASS := "campground_helper_pass"
const OPEN := "campground_boardwalk_open"
const SNACK_ACCEPTED := "reedbed_snack_accepted"
const SNACK_CARRIED := "reedbed_snack_carried"
const SNACK_DELIVERED := "reedbed_snack_delivered"
const CHECK_ACCEPTED := "boardwalk_check_accepted"
const ENTRANCE_CHECKED := "boardwalk_entrance_checked"
const FAR_CHECKED := "boardwalk_far_checked"
# One milestone is both the steward's recognition and the shortcut entitlement.
const STAFF := "campground_staff"
const ACCEPT_CHECK := "Accept Boardwalk Safety Check"
const INSPECT_ENTRANCE := "Inspect entrance post"
const INSPECT_FAR := "Inspect far post"
const REPORT_CHECK := "Report safety check"
const START_LANTERNS := "Start Lantern Check"
const LIGHT_MEADOW := "Light Meadow Lantern"
const LIGHT_RIDGE := "Light Ridge Lantern"
const REPORT_LANTERNS := "Report Lantern Check"
const MEADOW_LANTERN := Vector2(1025, 1045)
const RIDGE_LANTERN := Vector2(820, 640)
const STEWARD := Vector2(760, 1115)
const PARCEL := Vector2(1060, 963)
const GATE := Vector2(580, 1240)
const LOOKOUT := Vector2(580, 1375)
const SNACK_NOTICE := Vector2(624, 1396)
const SNACK_BOX := Vector2(535, 1304)
const BOARDWALK_INTERIOR := Rect2(494, 1248, 172, 184)
const LOOKOUT_LINE := "Wind bends the reeds toward camp."
const CROSSBAR := Rect2(536, 1232, 88, 16)
const SIDE_GATE := Rect2(666, 1340, 16, 64)
const ENTRANCE_POST := Vector2(580, 1280)
const FAR_POST := Vector2(580, 1405)
const RAILS := [
	Rect2(478, 1232, 58, 16), Rect2(624, 1232, 58, 16),
	Rect2(478, 1248, 16, 184), Rect2(666, 1248, 16, 92), Rect2(666, 1404, 16, 28),
	Rect2(478, 1432, 204, 16),
]
const INK := Color("3e2c24")
const PAPER := Color("fbefd3")
const GOLD := Color("f9bc62")
const GREEN := Color("b6da9b")
const CACHES := {
	Progress.STONE_STEP: {
		"point": Vector2(490, 1148), "action": "Search sign rock",
		"clue": "Find the loose rock by the park sign, west of the steward.",
		"marker": "SIGN ROCK",
	},
	Progress.REED_WHISTLE: {
		"point": Vector2(732, 1372), "action": "Search reed marker",
		"clue": "Look for the reed marker just outside the east shortcut.",
		"marker": "REED MARKER",
	},
	Progress.PICNIC_FREQUENCY: {
		"point": Vector2(1676, 1158), "action": "Search picnic radio",
		"clue": "Circle the fence to the picnic radio in the eastern clearing.",
		"marker": "PICNIC RADIO",
	},
}

var _player: CharacterBody2D
var _gate_shape: CollisionShape2D
var _side_shape: CollisionShape2D
var _marker: Node2D
var _card: PanelContainer
var _objective: Label
var _feedback: Label
var _action: Button
var _feedback_left := 0.0
var _open := false
var _read_sign := false
var _park_active := true
enum LanternStep { IDLE, MEADOW, RIDGE, REPORT }
var _lantern_step := LanternStep.IDLE
var _lantern_retry := false


func setup(actor: CharacterBody2D) -> void:
	_player = actor
	for rail in RAILS:
		_add_barrier(rail)
	_gate_shape = _add_barrier(CROSSBAR)
	_side_shape = _add_barrier(SIDE_GATE)
	_build_hud()
	_sync_gates()
	_refresh_hud()


func _add_barrier(rect: Rect2) -> CollisionShape2D:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var box := RectangleShape2D.new()
	box.size = rect.size
	var shape := CollisionShape2D.new()
	shape.shape = box
	body.position = rect.get_center()
	body.add_child(shape)
	add_child(body)
	return shape


func _style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 24 # Above the full-screen touch receiver, below the title.
	add_child(layer)
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", _style(PAPER))
	layer.add_child(_card)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(stack)
	_objective = Label.new()
	_objective.name = "CampgroundObjective"
	_objective.add_theme_color_override("font_color", INK)
	_objective.add_theme_font_size_override("font_size", 19)
	stack.add_child(_objective)
	_feedback = Label.new()
	_feedback.add_theme_color_override("font_color", INK)
	_feedback.hide()
	stack.add_child(_feedback)
	_action = Button.new()
	_action.name = "CampgroundAction"
	_action.add_theme_stylebox_override("normal", _style(GREEN))
	_action.add_theme_stylebox_override("hover", _style(Color("cbe5aa")))
	_action.add_theme_stylebox_override("pressed", _style(GOLD))
	_action.add_theme_color_override("font_color", INK)
	_action.add_theme_color_override("font_hover_color", INK)
	_action.add_theme_color_override("font_pressed_color", INK)
	_action.add_theme_font_size_override("font_size", 20)
	_action.custom_minimum_size.y = 52
	_action.focus_mode = Control.FOCUS_NONE
	_action.pressed.connect(_interact)
	stack.add_child(_action)
	_marker = Node2D.new()
	_marker.z_index = 12 # Markers remain readable over canopy and patrol cones.
	_marker.draw.connect(_draw_markers)
	add_child(_marker)


func _flag(key: String) -> bool:
	return Globals.profile["flags"].get(key, false) == true


func _near(point: Vector2, radius: float) -> bool:
	return _player.global_position.distance_to(point) <= radius


func _live() -> bool:
	return _park_active and not Globals.is_zone_transitioning() and Globals.phase in ["collect", "escape"]


func _snack_waiting_in_box() -> bool:
	return _flag(SNACK_ACCEPTED) and not _flag(SNACK_CARRIED) and not _flag(SNACK_DELIVERED)


func _can_do_safety_check() -> bool:
	return _open and Progress.badge_ids(Globals.profile).has(Progress.REEDBED_RUNNER)


func _staff_recognized() -> bool:
	return _can_do_safety_check() and _flag(STAFF)


func _cache_at_player() -> String:
	if not _live() or not _staff_recognized():
		return ""
	for id in CACHES:
		if _near(CACHES[id]["point"], 40.0) and not Progress.has_tape(Globals.profile, id):
			return id
	return ""


func _lantern_action() -> String:
	if Progress.lake_road_open(Globals.profile) or Globals.day_phase != "dusk":
		return ""
	match _lantern_step:
		LanternStep.IDLE:
			if not _near(STEWARD, 78.0) or not _staff_recognized():
				return ""
			for id in CACHES:
				if not Progress.has_tape(Globals.profile, id):
					return ""
			return START_LANTERNS
		LanternStep.MEADOW:
			return LIGHT_MEADOW if _near(MEADOW_LANTERN, 42.0) else ""
		LanternStep.RIDGE:
			return LIGHT_RIDGE if _near(RIDGE_LANTERN, 42.0) else ""
		LanternStep.REPORT:
			return REPORT_LANTERNS if _near(STEWARD, 78.0) else ""
	return ""


func _action_at_player() -> String:
	if not _live():
		return ""
	var cache := _cache_at_player()
	if not cache.is_empty():
		return CACHES[cache]["action"]
	if _near(STEWARD, 78.0):
		if not _flag(ACCEPTED):
			return "Accept request"
		if _flag(CARRIED) and not _flag(PASS):
			return "Return parcel"
		if _open and _flag(SNACK_CARRIED) and not _flag(SNACK_DELIVERED):
			return "Deliver Oat Crunch Tin"
		if _can_do_safety_check() and not _staff_recognized():
			if not _flag(CHECK_ACCEPTED):
				return ACCEPT_CHECK
			if _flag(ENTRANCE_CHECKED) and _flag(FAR_CHECKED):
				return REPORT_CHECK
	var lantern_action := _lantern_action()
	if not lantern_action.is_empty():
		return lantern_action
	if _flag(ACCEPTED) and not _flag(CARRIED) and not _flag(PASS) and _near(PARCEL, 48.0):
		return "Pick up parcel"
	if _flag(PASS) and not _open and _near(GATE, 65.0):
		return "Show Helper Pass"
	if _open and BOARDWALK_INTERIOR.has_point(_player.global_position):
		if not _flag(SNACK_ACCEPTED) and _near(SNACK_NOTICE, 29.0):
			return "Read snack notice"
		if _snack_waiting_in_box() and _near(SNACK_BOX, 34.0):
			return "Take Oat Crunch Tin"
		if _can_do_safety_check() and _flag(CHECK_ACCEPTED) and not _staff_recognized():
			if not _flag(ENTRANCE_CHECKED) and _near(ENTRANCE_POST, 29.0):
				return INSPECT_ENTRANCE
			if _flag(ENTRANCE_CHECKED) and not _flag(FAR_CHECKED) and _near(FAR_POST, 29.0):
				return INSPECT_FAR
		if not _read_sign and _near(LOOKOUT, 65.0):
			return "Read lookout sign"
	return ""


func _interact() -> void:
	# Recheck on press: a button displayed one frame ago is not authority.
	var cache := _cache_at_player()
	if not cache.is_empty():
		var next := Globals.profile.duplicate(true)
		if Progress.record_tape(next, cache):
			_save_and_publish(next, "Tape found: %s" % Progress.TAPE_NAMES[cache])
		return
	match _action_at_player():
		"Accept request":
			_commit(ACCEPTED)
		"Pick up parcel":
			_commit(CARRIED)
		"Return parcel":
			_commit(PASS, "Helper Pass earned!")
		"Show Helper Pass":
			_commit(OPEN, "Boardwalk unlocked!")
		"Read lookout sign":
			_read_sign = true
			if _flag(SNACK_ACCEPTED):
				_show_feedback(LOOKOUT_LINE)
			_refresh_hud()
		"Read snack notice":
			_commit(SNACK_ACCEPTED)
		"Take Oat Crunch Tin":
			_commit(SNACK_CARRIED)
		"Deliver Oat Crunch Tin":
			_commit(SNACK_DELIVERED, "Snack delivered!")
		ACCEPT_CHECK:
			_commit(CHECK_ACCEPTED)
		INSPECT_ENTRANCE:
			_commit(ENTRANCE_CHECKED, "Entrance rail is steady.")
		INSPECT_FAR:
			_commit(FAR_CHECKED, "Far rail is steady.")
		REPORT_CHECK:
			_commit(STAFF, "Welcome to the crew!")
		START_LANTERNS:
			_lantern_retry = false
			_set_lantern_step(LanternStep.MEADOW)
		LIGHT_MEADOW:
			_set_lantern_step(LanternStep.RIDGE)
		LIGHT_RIDGE:
			_set_lantern_step(LanternStep.REPORT)
		REPORT_LANTERNS:
			_commit(Progress.LANTERN_CHECK_DONE, "Saved! Lake Road opened at the hub.")
			if Progress.lake_road_open(Globals.profile):
				_set_lantern_step(LanternStep.IDLE)


func _set_lantern_step(step: LanternStep) -> void:
	_lantern_step = step
	_marker.queue_redraw()
	_refresh_hud()


## The clock stays at dusk on a catch. Only this unsaved attempt resets;
## a scene exit/relaunch also starts idle because the state belongs to the park.
func cancel_lantern_attempt() -> void:
	if _lantern_step != LanternStep.IDLE:
		_lantern_retry = true
		_set_lantern_step(LanternStep.IDLE)


func _commit(flag: String, confirmation := "") -> void:
	var next := Globals.profile.duplicate(true)
	next["flags"][flag] = true
	if flag == SNACK_DELIVERED:
		Progress.record_snack_delivery(next)
	_save_and_publish(next, confirmation)


func _save_and_publish(next: Dictionary, confirmation: String) -> void:
	if not Store.save_profile(next, Globals.profile_path):
		_show_feedback("Could not save. Try again.")
		_refresh_hud()
		return
	# Publish neither rewards nor collision changes before the save succeeds.
	Globals.profile = next
	_sync_gates()
	_show_feedback(confirmation)
	_refresh_hud()
	_marker.queue_redraw()


func _show_feedback(line: String) -> void:
	_feedback.text = line
	_feedback_left = 3.5 if not line.is_empty() else 0.0


func _sync_gates() -> void:
	_open = _flag(PASS) and _flag(OPEN)
	_gate_shape.disabled = _open
	_side_shape.disabled = _staff_recognized()
	queue_redraw()


func set_park_active(active: bool) -> void:
	if _park_active == active:
		return
	_park_active = active
	_refresh_hud()


func _process(delta: float) -> void:
	_feedback_left = maxf(0.0, _feedback_left - delta)
	_refresh_hud()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if not _action_at_player().is_empty():
			_interact()
			get_viewport().set_input_as_handled()


func _staff_objective() -> String:
	var lines := PackedStringArray()
	for id in CACHES:
		if not Progress.has_tape(Globals.profile, id):
			lines.append(CACHES[id]["clue"])
	var count := CACHES.size() - lines.size()
	if lines.is_empty():
		return _lantern_objective()
	lines.append("Find all three to unlock the dusk Lantern Check.")
	return "Campground Staff · East shortcut open both ways\nCampground tapes · %d/%d\n%s" % [
		count, CACHES.size(), "\n".join(lines)]


func _lantern_objective() -> String:
	const HEADING := "Campground Staff · Campground tapes · 3/3\n"
	if Progress.lake_road_open(Globals.profile):
		return HEADING + "Lantern Check complete · Lake Road open\nReturn to the hub to see the open gate."
	match _lantern_step:
		LanternStep.MEADOW:
			return HEADING + "Lantern Check · 0/2\nGo northeast to the Meadow Lantern by the bushes.\nStay out of the ranger's cone."
		LanternStep.RIDGE:
			return HEADING + "Lantern Check · 1/2\nHide in the bushes until the ranger turns north.\nThen go northwest to the Ridge Lantern."
		LanternStep.REPORT:
			return HEADING + "Lantern Check · 2/2\nReport to the trailhead steward to open Lake Road."
	if _lantern_retry:
		return HEADING + "Spotted! Ask the steward to retry both lanterns."
	if Globals.day_phase == "dusk":
		return HEADING + "Ask the steward to light two lanterns\nand open Lake Road. Tapes are in the hub Journal."
	return HEADING + "Wait for dusk, then ask the steward for Lantern Check.\nTapes are in the hub Journal."


func _refresh_hud() -> void:
	_card.visible = _live()
	if not _card.visible:
		return
	var safe := DisplayServer.get_display_safe_area()
	var inset := get_viewport().get_stretch_transform().basis_xform_inv(Vector2(safe.position))
	_card.position = Vector2(16, 70) + inset.max(Vector2.ZERO)
	var action := _action_at_player()
	_action.text = action
	_action.visible = not action.is_empty()
	_feedback.visible = _feedback_left > 0.0
	if _can_do_safety_check():
		if _staff_recognized():
			_objective.text = _staff_objective()
		elif not _flag(CHECK_ACCEPTED):
			_objective.text = "%s badge earned!\nSee it in the hub Badge Registry.\nCheck two posts for staff access to the east shortcut.\nAsk the trailhead steward to start." % Progress.REEDBED_RUNNER_NAME
		elif not _flag(ENTRANCE_CHECKED):
			_objective.text = "Boardwalk Safety Check · 0/2\nInspect the entrance post just inside the boardwalk."
		elif not _flag(FAR_CHECKED):
			_objective.text = "Boardwalk Safety Check · 1/2\nFollow the deck to the far post past the lookout."
		else:
			_objective.text = "Boardwalk Safety Check · 2/2\nReturn to the trailhead steward."
	elif _open:
		if _flag(SNACK_DELIVERED):
			_objective.text = "%s badge earned!\nSee it in the hub Badge Registry." % Progress.REEDBED_RUNNER_NAME
		elif _flag(SNACK_CARRIED):
			_objective.text = "Oat Crunch Tin in hand\nBring it to the trailhead steward."
		elif _flag(SNACK_ACCEPTED):
			_objective.text = "Reedbed Snack Run\nTake the sealed Oat Crunch Tin from the supply box.\nBring it back to the trailhead steward."
		elif _read_sign:
			_objective.text = "Reedbed Lookout · Read the snack notice\n" + LOOKOUT_LINE
		else:
			_objective.text = "Helper Pass · Boardwalk open\nCross to the snack notice at the lookout."
	elif _flag(PASS):
		_objective.text = "Helper Pass earned\nShow it at the southwest boardwalk."
	elif _flag(CARRIED):
		_objective.text = "Parcel in hand\nReturn to the trailhead steward."
	elif _flag(ACCEPTED):
		_objective.text = "Picnic request\nSneak to the marked parcel north-east."
	else:
		_objective.text = "Trailhead steward\nCan you bring back our picnic parcel?"
	_card.reset_size()


func _draw() -> void:
	# A small wetland overlook, independent of the later lake-road exit.
	draw_rect(Rect2(494, 1326, 172, 106), Color("698b73"))
	for x in [505, 513, 647, 656]:
		for y in [1342, 1378, 1410]:
			draw_line(Vector2(x, y), Vector2(x + 5, y - 16), Color("d0bd7e"), 2.0, true)
			draw_line(Vector2(x, y), Vector2(x - 6, y - 11), Color("b1a76a"), 2.0, true)
	var deck := Rect2(520, 1210, 120, 206)
	draw_rect(deck.grow(4), INK)
	draw_rect(deck, Color("ac794f"))
	for y in range(1215, 1415, 13):
		draw_line(Vector2(522, y), Vector2(638, y), Color("745033"), 2.0)
	for rail in RAILS:
		_draw_rail(rail, Color("a77a50"))
	if not _open:
		_draw_rail(CROSSBAR, Color("cf9053"))
	if _staff_recognized():
		var tread := Rect2(640, 1344, 78, 56)
		draw_rect(tread, Color("ac794f"))
		for x in range(644, 718, 13):
			draw_line(Vector2(x, 1344), Vector2(x, 1400), Color("745033"), 2.0)
	else:
		_draw_rail(SIDE_GATE, Color("cf9053"))


func _draw_rail(rect: Rect2, fill: Color) -> void:
	draw_rect(rect.grow(2), INK)
	draw_rect(rect, fill)
	draw_line(rect.position + Vector2(2, 2), Vector2(rect.end.x - 2, rect.position.y + 2), PAPER, 2.0)


func _draw_markers() -> void:
	# Hat, coat, and face: a small original trailhead steward silhouette.
	_marker.draw_rect(Rect2(STEWARD + Vector2(-13, -19), Vector2(26, 21)), INK)
	_marker.draw_rect(Rect2(STEWARD + Vector2(-10, -16), Vector2(20, 16)), Color("7da077"))
	_marker.draw_circle(STEWARD + Vector2(0, -24), 12, INK, true, -1, true)
	_marker.draw_circle(STEWARD + Vector2(0, -24), 9, PAPER, true, -1, true)
	_marker.draw_rect(Rect2(STEWARD + Vector2(-15, -35), Vector2(30, 6)), GOLD)
	_landmark(STEWARD, "STEWARD", PAPER, -43)
	if _flag(ACCEPTED) and not _flag(CARRIED) and not _flag(PASS):
		var box := Rect2(PARCEL - Vector2(14, 18), Vector2(28, 22))
		_marker.draw_rect(box.grow(2), INK)
		_marker.draw_rect(box, GOLD)
		_marker.draw_line(box.get_center() + Vector2(0, -11), box.get_center() + Vector2(0, 11), PAPER, 5)
		_landmark(PARCEL, "PICNIC PARCEL", GOLD, -25)
	_landmark(GATE, "BOARDWALK · OPEN" if _open else "BOARDWALK · HELPER PASS", GREEN if _open else PAPER, -22)
	_marker.draw_rect(Rect2(LOOKOUT - Vector2(16, 12), Vector2(32, 20)), INK)
	_landmark(LOOKOUT, "LOOKOUT", GREEN, -18)
	if _open and not _flag(SNACK_ACCEPTED):
		var notice := Rect2(SNACK_NOTICE - Vector2(12, 18), Vector2(24, 19))
		_marker.draw_rect(notice.grow(2), INK)
		_marker.draw_rect(notice, PAPER)
		for y in [5, 10, 15]:
			_marker.draw_line(notice.position + Vector2(4, y), notice.position + Vector2(20, y), INK)
		_landmark(SNACK_NOTICE, "SNACK NOTICE", GOLD, 24)
	if _open and _snack_waiting_in_box():
		var supply := Rect2(SNACK_BOX - Vector2(16, 14), Vector2(32, 19))
		_marker.draw_rect(supply.grow(2), INK)
		_marker.draw_rect(supply, Color("7da077"))
		_marker.draw_line(supply.position + Vector2(1, 6), supply.position + Vector2(31, 6), INK, 2)
		_marker.draw_rect(Rect2(supply.position + Vector2(13, 6), Vector2(6, 5)), GOLD)
		_landmark(SNACK_BOX, "SUPPLY BOX", GOLD, -21)
	if _can_do_safety_check() and _flag(CHECK_ACCEPTED) and not _staff_recognized():
		if not _flag(ENTRANCE_CHECKED):
			_draw_check_post(ENTRANCE_POST, "1 · ENTRANCE POST", -26)
		elif not _flag(FAR_CHECKED):
			_draw_check_post(FAR_POST, "2 · FAR POST", 27)
	if _staff_recognized():
		_landmark(SIDE_GATE.get_center(), "EAST SHORTCUT", GREEN, -24)
		for id in CACHES:
			if not Progress.has_tape(Globals.profile, id):
				_draw_cache(CACHES[id]["point"], CACHES[id]["marker"])
	if _lantern_step == LanternStep.MEADOW:
		_draw_check_post(MEADOW_LANTERN, "1 · MEADOW LANTERN", -26)
	elif _lantern_step == LanternStep.RIDGE:
		_draw_check_post(RIDGE_LANTERN, "2 · RIDGE LANTERN", -26)


func _draw_cache(point: Vector2, title: String) -> void:
	# A tagged, non-colliding cassette case; the clue gives its landmark.
	var box := Rect2(point + Vector2(-14, -15), Vector2(28, 18))
	_marker.draw_rect(box.grow(2), INK)
	_marker.draw_rect(box, GOLD)
	_marker.draw_circle(box.position + Vector2(8, 8), 3, INK)
	_marker.draw_circle(box.position + Vector2(20, 8), 3, INK)
	_landmark(point, title, PAPER, 29)


func _draw_check_post(point: Vector2, title: String, label_y: float) -> void:
	var post := Rect2(point - Vector2(6, 15), Vector2(12, 22))
	_marker.draw_rect(post.grow(2), INK)
	_marker.draw_rect(post, GOLD)
	_marker.draw_rect(Rect2(post.position + Vector2(0, 4), Vector2(12, 4)), PAPER)
	_landmark(point, title, GOLD, label_y)


func _landmark(point: Vector2, title: String, fill: Color, height: float) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var pos := point + Vector2(-width / 2.0, height)
	_marker.draw_rect(Rect2(pos - Vector2(7, 20), Vector2(width + 14, 25)), INK)
	_marker.draw_string(font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, fill)
