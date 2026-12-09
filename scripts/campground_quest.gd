extends Node2D
## The first campground job. The park owns catch/retry and movement; this node
## owns the job's landmarks, local interaction and projection of saved flags.

const Store := preload("res://scripts/save_store.gd")
const ACCEPTED := "picnic_parcel_accepted"
const CARRIED := "picnic_parcel_carried"
const PASS := "campground_helper_pass"
const OPEN := "campground_boardwalk_open"
const STEWARD := Vector2(760, 1115)
const PARCEL := Vector2(1060, 963)
const GATE := Vector2(580, 1240)
const LOOKOUT := Vector2(580, 1375)
const CROSSBAR := Rect2(536, 1232, 88, 16)
const RAILS := [
	Rect2(478, 1232, 58, 16), Rect2(624, 1232, 58, 16),
	Rect2(478, 1248, 16, 184), Rect2(666, 1248, 16, 184),
	Rect2(478, 1432, 204, 16),
]
const INK := Color("3e2c24")
const PAPER := Color("fbefd3")
const GOLD := Color("f9bc62")
const GREEN := Color("b6da9b")

var _player: CharacterBody2D
var _gate_shape: CollisionShape2D
var _marker: Node2D
var _card: PanelContainer
var _objective: Label
var _feedback: Label
var _action: Button
var _feedback_left := 0.0
var _open := false
var _read_sign := false
var _park_active := true


func setup(actor: CharacterBody2D) -> void:
	_player = actor
	for rail in RAILS:
		_add_barrier(rail)
	_gate_shape = _add_barrier(CROSSBAR)
	_build_hud()
	_sync_gate()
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


func _action_at_player() -> String:
	if not _live():
		return ""
	if _near(STEWARD, 78.0):
		if not _flag(ACCEPTED):
			return "Accept request"
		if _flag(CARRIED) and not _flag(PASS):
			return "Return parcel"
	if _flag(ACCEPTED) and not _flag(CARRIED) and not _flag(PASS) and _near(PARCEL, 48.0):
		return "Pick up parcel"
	if _flag(PASS) and not _open and _near(GATE, 65.0):
		return "Show Helper Pass"
	if _open and not _read_sign and _player.global_position.y > CROSSBAR.end.y and _near(LOOKOUT, 65.0):
		return "Read lookout sign"
	return ""


func _interact() -> void:
	# Recheck on press: a button displayed one frame ago is not authority.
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
			_refresh_hud()


func _commit(flag: String, confirmation := "") -> void:
	var next := Globals.profile.duplicate(true)
	next["flags"][flag] = true
	if not Store.save_profile(next, Globals.profile_path):
		_show_feedback("Could not save. Try again.")
		_refresh_hud()
		return
	# The delivered milestone IS the permanent pass: no independent balance,
	# inventory grant, or second write can replay the reward.
	Globals.profile = next
	_sync_gate()
	_show_feedback(confirmation)
	_refresh_hud()
	_marker.queue_redraw()


func _show_feedback(line: String) -> void:
	_feedback.text = line
	_feedback_left = 3.5 if not line.is_empty() else 0.0


func _sync_gate() -> void:
	_open = _flag(PASS) and _flag(OPEN)
	_gate_shape.disabled = _open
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
	if _open:
		_objective.text = "Reedbed Lookout\nWind bends the reeds toward camp." if _read_sign else "Helper Pass · Boardwalk open\nCross to the lookout sign."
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


func _landmark(point: Vector2, title: String, fill: Color, height: float) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var pos := point + Vector2(-width / 2.0, height)
	_marker.draw_rect(Rect2(pos - Vector2(7, 20), Vector2(width + 14, 25)), INK)
	_marker.draw_string(font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, fill)
