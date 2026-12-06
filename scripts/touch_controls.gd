extends Control
## On-screen joystick + hold-to-sneak button for Android.
## Uses raw touch events so separate fingers work independently.

const JOY_RADIUS := 84.0
const KNOB_RADIUS := 30.0
const KNOB_TRAVEL := 46.0
const BUTTON_RADIUS := 56.0

var _joy_index := -1
var _sneak_index := -1
var _joy_origin := Vector2.ZERO
var _joy_base: Texture2D
var _joy_knob: Texture2D
var _sneak_idle: Texture2D
var _sneak_pressed: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	_joy_base = Art.tex("ui/joystick_base.png")
	_joy_knob = Art.tex("ui/joystick_knob.png")
	_sneak_idle = Art.tex("ui/button_sneak.png")
	_sneak_pressed = Art.tex("ui/button_sneak_pressed.png")


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_joy_index = -1
		_sneak_index = -1
		Globals.touch_move = Vector2.ZERO
		Globals.touch_sneak = false
		Globals.touch_interact = false
		queue_redraw()


func _joy_center() -> Vector2:
	return Vector2(150.0, size.y - 150.0)


func _sneak_center() -> Vector2:
	return Vector2(size.x - 118.0, size.y - 118.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _joy_index == -1 and event.position.distance_to(_joy_center()) < JOY_RADIUS + 28.0:
				_joy_index = event.index
				_joy_origin = _joy_center()
				_update_joystick(event.position)
			elif _sneak_index == -1 and event.position.distance_to(_sneak_center()) < BUTTON_RADIUS + 18.0:
				_sneak_index = event.index
				Globals.touch_sneak = true
			else:
				Globals.touch_interact = true
		else:
			if event.index == _joy_index:
				_joy_index = -1
				Globals.touch_move = Vector2.ZERO
			elif event.index == _sneak_index:
				_sneak_index = -1
				Globals.touch_sneak = false
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _joy_index:
			_update_joystick(event.position)
			queue_redraw()


func _update_joystick(pos: Vector2) -> void:
	var offset := (pos - _joy_origin) / JOY_RADIUS
	offset = offset.limit_length(1.0)
	Globals.touch_move = offset


func _draw() -> void:
	var joy := _joy_center()
	var ui := 0.68
	# Dark halo keeps the stick legible over bright grass.
	draw_circle(joy, JOY_RADIUS + 9.0, Color(0.04, 0.10, 0.06, 0.34))
	draw_circle(joy, JOY_RADIUS + 2.0, Color(0.04, 0.07, 0.04, 0.20))
	var joy_active := Globals.touch_move.length() > 0.08
	if _joy_base:
		draw_texture_rect(_joy_base,
			Rect2(joy - Vector2(112, 112) * ui, Vector2(224, 224) * ui), false,
			Color(1, 1, 1, 0.98 if joy_active else 0.80))
	else:
		draw_circle(joy, JOY_RADIUS, Color(1.0, 1.0, 1.0, 0.10))
		draw_arc(joy, JOY_RADIUS, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.52), 2.5, true)
	var knob := joy + Globals.touch_move.limit_length(1.0) * KNOB_TRAVEL
	if _joy_knob:
		draw_texture_rect(_joy_knob,
			Rect2(knob - Vector2(48, 48) * ui, Vector2(96, 96) * ui), false,
			Color(1, 1, 1, 0.98 if joy_active else 0.88))
	else:
		draw_circle(knob, KNOB_RADIUS, Color(1.0, 1.0, 1.0, 0.28))

	var active := Globals.touch_sneak or Input.is_key_pressed(KEY_SHIFT)
	var sneak := _sneak_center()
	var su := 0.82
	draw_circle(sneak, BUTTON_RADIUS + 12.0, Color(0.04, 0.10, 0.06, 0.34))
	draw_circle(sneak, BUTTON_RADIUS + 4.0, Color(0.04, 0.07, 0.04, 0.20))
	var button := _sneak_pressed if active and _sneak_pressed else _sneak_idle
	# Move artwork only: the hold target must not shift under the finger.
	var pressed_offset := Vector2(0, 3) if active else Vector2.ZERO
	if button:
		draw_texture_rect(button,
			Rect2(sneak + pressed_offset - Vector2(64, 64) * su, Vector2(128, 128) * su), false,
			Color(1, 1, 1, 0.98 if active else 0.88))
	else:
		var fill := Color(0.36, 0.78, 0.40, 0.44) if active else Color(1.0, 1.0, 1.0, 0.13)
		draw_circle(sneak, BUTTON_RADIUS, fill)
		draw_arc(sneak, BUTTON_RADIUS, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.62), 2.5, true)
	if active:
		draw_arc(sneak, BUTTON_RADIUS + 3.0, 0.0, TAU, 48, Color(0.62, 1.0, 0.58, 0.92), 4.0, true)
	if active:
		var confirmation := Rect2(sneak + Vector2(-58, -94), Vector2(116, 24))
		draw_rect(confirmation, Color(0.04, 0.12, 0.05, 0.92))
		draw_string(ThemeDB.fallback_font, confirmation.position + Vector2(0, 18), "SNEAKING",
			HORIZONTAL_ALIGNMENT_CENTER, confirmation.size.x, 16, Color(0.78, 1.0, 0.70))
	# The asset button carries a paw icon; put the label on its lower rim so it reads as one control.
	var label_w := 92.0
	var label_x := sneak.x - label_w * 0.5
	var label_y := sneak.y + 29.0
	draw_rect(Rect2(label_x, label_y, label_w, 20), Color(0.04, 0.07, 0.04, 0.52))
	draw_string(ThemeDB.fallback_font, Vector2(label_x, label_y + 15.0), "SNEAK",
		HORIZONTAL_ALIGNMENT_CENTER, label_w, 15, Color(0.96, 1.0, 0.94, 0.98))