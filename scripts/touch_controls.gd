extends Control
## On-screen joystick + hold-to-sneak button for Android.
## Uses raw touch events so separate fingers work independently.

const JOY_RADIUS := 100.0
const KNOB_RADIUS := 38.0
const KNOB_TRAVEL := 58.0
const BUTTON_RADIUS := 58.0

var _joy_index := -1
var _sneak_index := -1
var _joy_origin := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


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
	# Dark halo keeps the stick legible over bright grass.
	draw_circle(joy, JOY_RADIUS + 5.0, Color(0.04, 0.07, 0.04, 0.20))
	draw_circle(joy, JOY_RADIUS, Color(1.0, 1.0, 1.0, 0.10))
	draw_arc(joy, JOY_RADIUS, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.52), 2.5, true)
	var knob := joy + Globals.touch_move.limit_length(1.0) * KNOB_TRAVEL
	draw_circle(knob, KNOB_RADIUS, Color(1.0, 1.0, 1.0, 0.28))
	draw_arc(knob, KNOB_RADIUS, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.62), 2.0, true)

	var active := Globals.touch_sneak or Input.is_key_pressed(KEY_SHIFT)
	var sneak := _sneak_center()
	draw_circle(sneak, BUTTON_RADIUS + 5.0, Color(0.04, 0.07, 0.04, 0.18))
	var fill := Color(0.36, 0.78, 0.40, 0.44) if active else Color(1.0, 1.0, 1.0, 0.13)
	draw_circle(sneak, BUTTON_RADIUS, fill)
	draw_arc(sneak, BUTTON_RADIUS, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.62), 2.5, true)
	draw_string(ThemeDB.fallback_font, sneak + Vector2(-BUTTON_RADIUS, 8.0), "SNEAK",
		HORIZONTAL_ALIGNMENT_CENTER, BUTTON_RADIUS * 2.0, 22, Color(1.0, 1.0, 1.0, 0.96))