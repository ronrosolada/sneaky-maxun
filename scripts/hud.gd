extends CanvasLayer
## Minimal HUD for the vertical slice: objective, detection meter, state text.

var _objective: Label
var _timer: Label
var _status: Label
var _message: Label
var _hint: Label
var _hint_panel: Panel
var _alert_bg: Panel
var _alert_fill: ColorRect


func _ready() -> void:
	layer = 10

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Compact backing pills keep labels readable without a full-width scrim.
	var obj_panel := _panel(root, Rect2(14, 10, 430, 48), Color(0.03, 0.05, 0.03, 0.78))
	var stat_panel := _panel(root, Rect2(0, 0, 0, 0), Color(0.03, 0.05, 0.03, 0.78))
	stat_panel.anchor_left = 1.0
	stat_panel.anchor_right = 1.0
	stat_panel.offset_left = -380
	stat_panel.offset_right = -14
	stat_panel.offset_top = 10
	stat_panel.offset_bottom = 58

	_objective = _label(root, 24, Color(0.96, 0.97, 0.90), 24)
	_objective.position = Vector2(24, 18)
	_objective.size = Vector2(520, 40)

	_timer = _label(root, 20, Color(0.90, 0.93, 0.86), 22)
	_timer.anchor_left = 1.0
	_timer.anchor_right = 1.0
	_timer.offset_left = -260
	_timer.offset_right = -24
	_timer.offset_top = 16
	_timer.offset_bottom = 48
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_status = _label(root, 20, Color(0.75, 0.95, 0.65), 20)
	_status.anchor_left = 1.0
	_status.anchor_right = 1.0
	_status.offset_left = -366
	_status.offset_right = -270
	_status.offset_top = 17
	_status.offset_bottom = 47
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	# Detection panel, centered at the top.
	_alert_bg = _panel(root, Rect2(0, 0, 0, 0), Color(0.05, 0.07, 0.05, 0.84), 11)
	_alert_bg.anchor_left = 0.5
	_alert_bg.anchor_right = 0.5
	_alert_bg.offset_left = -190
	_alert_bg.offset_right = 190
	_alert_bg.offset_top = 10
	_alert_bg.offset_bottom = 58

	var alert_caption := _label(root, 78, Color(0.88, 0.92, 0.84, 0.96), 14)
	alert_caption.text = "DETECTION"
	alert_caption.anchor_left = 0.5
	alert_caption.anchor_right = 0.5
	alert_caption.offset_left = -80
	alert_caption.offset_right = 80
	alert_caption.offset_top = 15
	alert_caption.offset_bottom = 33
	alert_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var alert_track := Panel.new()
	var track_style := StyleBoxFlat.new()
	track_style.bg_color = Color(0.94, 0.96, 0.90, 0.26)
	track_style.border_color = Color(1.0, 1.0, 1.0, 0.30)
	track_style.set_border_width_all(1)
	track_style.set_corner_radius_all(6)
	alert_track.add_theme_stylebox_override("panel", track_style)
	alert_track.position = Vector2(8, 34)
	alert_track.size = Vector2(364, 12)
	alert_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_bg.add_child(alert_track)

	_alert_fill = ColorRect.new()
	_alert_fill.color = Color(0.35, 0.80, 0.38)
	_alert_fill.position = Vector2(10, 36)
	_alert_fill.size = Vector2(0, 8)
	_alert_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_bg.add_child(_alert_fill)

	_message = _label(root, 44, Color(1.0, 0.95, 0.78), 44)
	_message.anchor_left = 0.5
	_message.anchor_right = 0.5
	_message.anchor_top = 0.5
	_message.anchor_bottom = 0.5
	_message.offset_left = -520
	_message.offset_right = 520
	_message.offset_top = -180
	_message.offset_bottom = 160
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.visible = false

	_hint_panel = _panel(root, Rect2(0, 0, 0, 0), Color(0.03, 0.05, 0.03, 0.72), 10)
	_hint_panel.anchor_top = 1.0
	_hint_panel.anchor_bottom = 1.0
	_hint_panel.offset_left = 16
	_hint_panel.offset_right = 800
	_hint_panel.offset_top = -74
	_hint_panel.offset_bottom = -38

	_hint = _label(root, 18, Color(0.92, 0.94, 0.88, 0.92), 18)
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = 24
	_hint.offset_right = 780
	_hint.offset_top = -68
	_hint.offset_bottom = -40
	if OS.has_feature("mobile"):
		_hint.text = "Left stick to move  ·  hold SNEAK to creep"
		_hint.visible = false
		_hint_panel.visible = false
	else:
		_hint.text = "WASD / arrows to move  ·  Shift to sneak  ·  R to restart after escaping"


func _panel(parent: Control, rect: Rect2, bg: Color, radius := 12) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(1, 1, 1, 0.14)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _label(parent: Control, x: float, color: Color, font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.04, 0.92))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _process(_delta: float) -> void:
	_objective.text = "ACORNS  %d / %d" % [Globals.acorns, Globals.acorns_total]
	if Globals.phase == "escape":
		_objective.text = "ESCAPE!  Reach the gate, top-right"
	elif Globals.phase == "won":
		_objective.text = "ACORNS  %d / %d" % [Globals.acorns, Globals.acorns_total]

	_timer.text = "TIME  %s" % _format_time(Globals.run_time)

	if Globals.hidden:
		_status.text = "HIDDEN"
		_status.add_theme_color_override("font_color", Color(0.62, 0.95, 0.60))
	elif Globals.sneaking:
		_status.text = "SNEAKING"
		_status.add_theme_color_override("font_color", Color(0.98, 0.86, 0.42))
	else:
		_status.text = ""

	_alert_fill.size.x = 360.0 * clampf(Globals.alert, 0.0, 1.0)
	var c := Color(0.35, 0.82, 0.38).lerp(Color(0.96, 0.78, 0.18), clampf(Globals.alert * 2.0, 0.0, 1.0))
	if Globals.alert > 0.5:
		c = c.lerp(Color(0.95, 0.26, 0.20), clampf((Globals.alert - 0.5) * 2.0, 0.0, 1.0))
	_alert_fill.color = c

	if Globals.phase == "won":
		_message.visible = true
		_message.text = "ESCAPED!\n\nTap the screen or press R\nto run it again"
	elif Globals.phase == "caught":
		_message.visible = true
		_message.text = "SPOTTED!\n\nBack to the start..."
	elif Globals.message != "":
		_message.visible = true
		_message.text = Globals.message
	else:
		_message.visible = false


func _format_time(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]