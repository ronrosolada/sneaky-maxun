extends CanvasLayer
## Compact, icon-led HUD.
##
## The first pass used three wide text pills (430 + 380 + 380 px) covering 93%
## of a 1280 wide viewport, which buried the top of the park. This version uses
## the pack's own icons and short numerals so the top bar costs ~slivers of
## screen instead of a full band.

const BAR_W := 260.0
## Outcome cards speak in two tones: a coloured headline, warm body copy.
const HEADLINE_INK := Color(0.227, 0.184, 0.141)
# Planie: forest green was the only surface off the warm-ink recipe.
const ESCAPED_INK := Color(0.27, 0.21, 0.10)
const SPOTTED_INK := Color(0.545, 0.220, 0.180)
const BODY_INK := Color(0.267, 0.220, 0.169)

const BAR_H := 14.0

var _acorn_group: Control
var _acorn_icon: TextureRect
var _acorn_label: Label
var _counter_pop := 0.0
var _last_acorns := -1
var _clock_icon: TextureRect
var _timer: Label
var _day_label: Label
var _status: Label
var _message_panel: Panel
var _again: Button
var _message: Label
var _message_body: Label
var _hint: Label
var _hint_panel: Panel
var _alert_bg: Panel
var _alert_fill: ColorRect
var _alert_pill: Panel
var _alert_icon: TextureRect
var _alert_label: Label
var _alert_pulse := 0.0


## Display cutouts (punch-hole, rounded corners) eat the outer few px on real
## phones, and the HUD anchors to the raw edge, so track the safe inset.
var _inset := Vector2.ZERO


func _ready() -> void:
	layer = 10
	add_to_group("hud")
	# Baseline the counter here so a pickup on the very first frame still pops.
	_last_acorns = Globals.acorns

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# --- acorns, top-left --------------------------------------------------
	_acorn_group = Control.new()
	_acorn_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_acorn_group)
	_acorn_group.position = Vector2(16, 12)
	_acorn_group.size = Vector2(120, 34)

	_acorn_icon = _icon(_acorn_group, "ui/icon_acorn.png", Vector2(0, 0), 28.0)
	_acorn_label = _label(_acorn_group, Vector2(32, 1), 20, Color(0.99, 0.97, 0.88))
	_acorn_group.pivot_offset = Vector2(34, 17)

	# --- clock, top-right --------------------------------------------------
	_clock_icon = _icon(root, "ui/icon_clock.png", Vector2(0, 0), 22.0)
	_clock_icon.anchor_left = 1.0
	_clock_icon.anchor_right = 1.0
	_clock_icon.offset_left = -104
	_clock_icon.offset_right = -82
	_clock_icon.offset_top = 14
	_clock_icon.offset_bottom = 36

	_timer = _label(root, Vector2.ZERO, 18, Color(0.93, 0.95, 0.88))
	_timer.anchor_left = 1.0
	_timer.anchor_right = 1.0
	_timer.offset_left = -78
	_timer.offset_right = -16
	_timer.offset_top = 14
	_timer.offset_bottom = 38
	_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# Time of day, under the clock. One word, because the mechanic is that dusk
	# costs you: rangers see further once it lands.
	_day_label = _label(root, Vector2.ZERO, 12, Color(0.86, 0.95, 0.80))
	_day_label.name = "DayLabel"
	_day_label.anchor_left = 1.0
	_day_label.anchor_right = 1.0
	_day_label.offset_left = -118
	_day_label.offset_right = -16
	_day_label.offset_top = 40
	_day_label.offset_bottom = 58
	_day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# --- state word, floats under the icons --------------------------------
	_status = _label(root, Vector2.ZERO, 15, Color(0.75, 0.95, 0.65))
	_status.anchor_left = 0.5
	_status.anchor_right = 0.5
	_status.offset_left = -110
	_status.offset_right = 110
	# The 14 px bar makes the capsule 38 px tall (bottom at y=60), so the state
	# word starts at 72 to keep the required 8 px clearance with room to spare.
	_status.offset_top = 72
	_status.offset_bottom = 94
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# --- detection meter ---------------------------------------------------
	# It used to be a bare sliver under the top edge with the eye floating
	# detached to its left, and reviewers could not tell what it measured. Put the
	# eye and the bar inside one capsule with a word on it, so the widget says
	# what it is before a ranger ever shows up.
	_alert_pill = Panel.new()
	# A smooth full-radius capsule read as UI pasted over the park. The pack's
	# paper-and-ink recipe instead: warm cream card, a drawn dark edge, a small
	# radius, and a soft drop shadow so it floats the way the 9-slice panels do.
	var pill_style := StyleBoxFlat.new()
	# V2b #8 follow-through: the meter's cream card is aligned to the
	# strengthened hint panel (same opacity + ink edge) so the two paper cards
	# read alike against busy terrain. Input hit regions are untouched.
	pill_style.bg_color = Color(0.97, 0.93, 0.80, 0.96)
	pill_style.set_corner_radius_all(7)
	pill_style.border_color = Color(0.31, 0.23, 0.15, 0.9)
	pill_style.set_border_width_all(2)
	pill_style.shadow_color = Color(0.10, 0.08, 0.05, 0.22)
	pill_style.shadow_size = 3
	_alert_pill.add_theme_stylebox_override("panel", pill_style)
	_alert_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_pill.anchor_left = 0.5
	_alert_pill.anchor_right = 0.5
	# Track starts at 152, spans BAR_W - 106, then has 12 px right padding.
	var capsule_width := 152.0 + BAR_W - 106.0 + 12.0
	_alert_pill.offset_left = -capsule_width * 0.5
	_alert_pill.offset_right = capsule_width * 0.5
	_alert_pill.offset_top = 22
	_alert_pill.offset_bottom = 22 + BAR_H + 24
	root.add_child(_alert_pill)

	# Bigger eye (26 px, vertically centred in the 38 px pill) so the meter's
	# meaning reads before the label does; the label moves right to clear it.
	_alert_icon = _icon(_alert_pill, "ui/icon_eye.png", Vector2(9, 6), 26.0)

	_alert_label = _label(_alert_pill, Vector2(41, 0), 15, Color(0.24, 0.18, 0.11, 0.95), false)
	_alert_label.text = "DETECTION"
	_alert_label.size = Vector2(112, BAR_H + 24)
	_alert_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_alert_bg = Panel.new()
	var track_style := StyleBoxFlat.new()
	# A near-black track read as an inactive slot; give the empty channel enough
	# contrast to look like a meter waiting to fill. The V2 review asked for a
	# high-contrast backing: near-opaque dark umber against the pale pill and
	# the warm fill, so the meter reads on busy terrain independent of colour.
	track_style.bg_color = Color(0.22, 0.16, 0.10, 0.92)
	track_style.set_corner_radius_all(3)
	_alert_bg.add_theme_stylebox_override("panel", track_style)
	_alert_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_bg.position = Vector2(152, 12)
	_alert_bg.size = Vector2(BAR_W - 106, BAR_H)
	_alert_pill.add_child(_alert_bg)

	_alert_fill = ColorRect.new()
	_alert_fill.color = Color(0.35, 0.80, 0.38)
	_alert_fill.position = Vector2(2, 2)
	_alert_fill.size = Vector2(0, BAR_H - 4)
	_alert_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_bg.add_child(_alert_fill)

	# --- centre message, on the pack's 9-slice panel -----------------------
	_message_panel = Panel.new()
	var msg_style := StyleBoxTexture.new()
	var panel_tex := Art.tex("ui/panel_9slice.png")
	if panel_tex:
		msg_style.texture = panel_tex
		msg_style.set_texture_margin_all(28)
	msg_style.content_margin_left = 48
	msg_style.content_margin_right = 48
	msg_style.content_margin_top = 30
	msg_style.content_margin_bottom = 30
	_message_panel.add_theme_stylebox_override("panel", msg_style)
	_message_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message_panel.visible = false
	root.add_child(_message_panel)
	_message_panel.anchor_left = 0.5
	_message_panel.anchor_right = 0.5
	_message_panel.anchor_top = 0.5
	_message_panel.anchor_bottom = 0.5
	_message_panel.offset_left = -300
	_message_panel.offset_right = 300
	_message_panel.offset_top = -135
	_message_panel.offset_bottom = 135

	_message = _label(_message_panel, Vector2.ZERO, 40, HEADLINE_INK, false)
	_message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Panel (unlike PanelContainer) does not apply StyleBox content margins.
	_message.offset_left = 48
	_message.offset_right = -48
	_message.offset_top = 30
	_message.offset_bottom = -120
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	# The outcome lands first, the next action reads second.
	_message_body = _label(_message_panel, Vector2.ZERO, 24, BODY_INK, false)
	_message_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_message_body.offset_left = 48
	_message_body.offset_right = -48
	_message_body.offset_top = 132
	_message_body.offset_bottom = -92
	_message_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	# A win screen that only says "tap the screen" offers no visible target. Give
	# it a real button, 58 px tall so a child's fingertip lands on it on a tablet,
	# drawn with the same cream card and ink edge as the rest of the HUD.
	_again = Button.new()
	_again.text = "PLAY AGAIN"
	_again.focus_mode = Control.FOCUS_NONE
	_again.mouse_filter = Control.MOUSE_FILTER_STOP
	var again_style := StyleBoxFlat.new()
	again_style.bg_color = Color(0.97, 0.93, 0.80, 0.98)
	again_style.set_corner_radius_all(8)
	again_style.border_color = Color(0.31, 0.23, 0.15, 0.90)
	again_style.set_border_width_all(2)
	again_style.shadow_color = Color(0.10, 0.08, 0.05, 0.20)
	again_style.shadow_size = 3
	_again.add_theme_stylebox_override("normal", again_style)
	var again_hot: StyleBoxFlat = again_style.duplicate()
	again_hot.bg_color = Color(1.0, 0.96, 0.84, 1.0)
	_again.add_theme_stylebox_override("hover", again_hot)
	_again.add_theme_stylebox_override("pressed", again_hot)
	_again.add_theme_font_size_override("font_size", 22)
	_again.add_theme_color_override("font_color", Color(0.24, 0.18, 0.11, 1.0))
	_again.anchor_left = 0.5
	_again.anchor_right = 0.5
	_again.offset_left = -112
	_again.offset_right = 112
	_again.offset_top = 186
	_again.offset_bottom = 244
	_again.visible = false
	_again.pressed.connect(_on_play_again)
	_message_panel.add_child(_again)

	# --- desktop-only hint -------------------------------------------------
	# V2b #9/#11: this strip used to hug the bottom-left edge, directly under
	# the touch joystick's filled halo, with no drop shadow to lift it off busy
	# grass. It now centres in the clear band between the joystick and sneak
	# zones, carries the same paper-card shadow as the pill and the button, and
	# tracks the safe inset like every other edge widget.
	_hint_panel = Panel.new()
	var hint_style := StyleBoxFlat.new()
	hint_style.bg_color = Color(0.97, 0.93, 0.80, 0.96)
	hint_style.set_corner_radius_all(7)
	hint_style.border_color = Color(0.31, 0.23, 0.15, 0.9)
	hint_style.set_border_width_all(2)
	hint_style.shadow_color = Color(0.10, 0.08, 0.05, 0.22)
	hint_style.shadow_size = 3
	_hint_panel.add_theme_stylebox_override("panel", hint_style)
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint_panel)
	_hint_panel.anchor_left = 0.5
	_hint_panel.anchor_right = 0.5
	_hint_panel.anchor_top = 1.0
	_hint_panel.anchor_bottom = 1.0
	_hint_panel.offset_left = -342
	_hint_panel.offset_right = 342
	_hint_panel.offset_top = -66
	_hint_panel.offset_bottom = -34

	_hint = _label(root, Vector2.ZERO, 16, Color(0.24, 0.18, 0.11, 0.98), false)
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -334
	_hint.offset_right = 334
	_hint.offset_top = -60
	_hint.offset_bottom = -36
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if OS.has_feature("mobile"):
		_hint.text = ""
		_hint.visible = false
		_hint_panel.visible = false
	else:
		_hint.text = "WASD / arrows to move  ·  Shift to sneak  ·  R to restart after escaping"


func _icon(parent: Control, path: String, pos: Vector2, size: float) -> TextureRect:
	var tr := TextureRect.new()
	var tex := Art.tex(path)
	if tex:
		tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size, size)
	tr.size = Vector2(size, size)
	tr.position = pos
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr


func _label(parent: Control, pos: Vector2, size: int, color: Color, outline := true) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	# World labels sit over scenery and need a dark outline to stay legible; card
	# labels sit on paper, where the same outline would smear dark ink.
	if outline:
		l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.04, 0.92))
		l.add_theme_constant_override("outline_size", 6)
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _refresh_inset() -> void:
	var screen := Vector2(DisplayServer.window_get_size())
	var safe := Vector2(DisplayServer.get_display_safe_area().size)
	var pad := Vector2(4, 4)
	if screen.x <= 0.0 or screen.y <= 0.0:
		_inset = pad
		return
	# get_display_safe_area() is in WINDOW pixels but Control offsets are in
	# canvas units, and stretch/mode="canvas_items" scales one to the other.
	# Without this the nudge is over-applied by the device scale factor.
	var scale_factor := screen / Vector2(
		maxf(1.0, ProjectSettings.get_setting("display/window/size/viewport_width", 1280)),
		maxf(1.0, ProjectSettings.get_setting("display/window/size/viewport_height", 720)))
	_inset = ((screen - safe) / (scale_factor * 2.0)).max(Vector2.ZERO) + pad


## `a` and `b` are the widget's base left/top and right/bottom offsets; the
## inward nudge is applied on whichever edge the widget is anchored to.
## Nudge a widget clear of display cutouts, given the offsets it wants at zero
## inset. Every branch assigns absolute values: deriving from the widget's
## current offset would compound the nudge once per frame and walk it off screen.
func _shift(ctrl: Control, left: float, top: float, right: float, bottom: float) -> void:
	var right_anchored := ctrl.anchor_left == 1.0 and ctrl.anchor_right == 1.0
	var bottom_anchored := ctrl.anchor_top == 1.0 and ctrl.anchor_bottom == 1.0
	# Right/bottom edges move INWARD (subtract); left/top edges move inward (add).
	ctrl.offset_left = left - _inset.x if right_anchored else left + _inset.x
	ctrl.offset_right = right - _inset.x if right_anchored else right + _inset.x
	ctrl.offset_top = top - _inset.y if bottom_anchored else top + _inset.y
	ctrl.offset_bottom = bottom - _inset.y if bottom_anchored else bottom + _inset.y


## True when the pill is wide enough for the status text and its right padding.
func _label_fits(width: float) -> bool:
	return width >= _alert_label.position.x + _alert_label.size.x + 10.0


## At rest the widget is only an eye: a labelled meter floating over a calm park
## is chrome the child never asked for. The card grows in as a ranger starts to
## notice, so the widget introduces itself exactly when it means something.
func pill_width_for(alert: float) -> float:
	var full := 152.0 + BAR_W - 106.0 + 12.0
	return lerpf(40.0, full, clampf((alert - 0.02) / 0.12, 0.0, 1.0))


func _process(delta: float) -> void:
	_refresh_inset()
	_shift(_acorn_group, 16.0, 12.0, 136.0, 46.0)
	# V2b #9: the top-right cluster and the bottom hint now track the safe inset
	# too, so a display cutout never clips them. Base offsets are the zero-inset
	# values; _shift rewrites them absolutely each frame (no compounding).
	_shift(_clock_icon, -104.0, 14.0, -82.0, 36.0)
	_shift(_timer, -78.0, 14.0, -16.0, 38.0)
	_shift(_day_label, -118.0, 40.0, -16.0, 58.0)
	_shift(_hint_panel, -342.0, -66.0, 342.0, -34.0)
	_shift(_hint, -334.0, -60.0, 334.0, -36.0)
	_acorn_label.text = "%d/%d" % [Globals.acorns, Globals.acorns_total]
	_timer.text = _format_time(Globals.run_time)
	var day_word := Globals.day_phase.to_upper()
	if _day_label.text != day_word:
		_day_label.text = day_word
		_day_label.add_theme_color_override("font_color",
			Color(1.0, 0.86, 0.66) if Globals.day_phase == "dusk" else Color(0.86, 0.95, 0.80))

	if Globals.phase == "escape":
		_status.text = "ESCAPE!  Gate is top-right"
		_status.add_theme_color_override("font_color", Color(0.72, 0.98, 0.62))
	elif Globals.hidden:
		_status.text = "HIDDEN"
		_status.add_theme_color_override("font_color", Color(0.62, 0.95, 0.60))
	elif Globals.sneaking:
		_status.text = "SNEAKING"
		_status.add_theme_color_override("font_color", Color(0.98, 0.86, 0.42))
	else:
		_status.text = ""

	_alert_fill.size.x = (_alert_bg.size.x - 4.0) * clampf(Globals.alert, 0.0, 1.0)
	var c := Color(0.35, 0.82, 0.38).lerp(Color(0.96, 0.78, 0.18), clampf(Globals.alert * 2.0, 0.0, 1.0))
	if Globals.alert > 0.5:
		c = c.lerp(Color(0.95, 0.26, 0.20), clampf((Globals.alert - 0.5) * 2.0, 0.0, 1.0))
	_alert_fill.color = c

	# Pulse the eye while a ranger is actively tracking you.
	if Globals.alert > 0.66:
		_alert_label.text = "SPOTTED"
	elif Globals.alert > 0.30:
		_alert_label.text = "SEEN"
	elif Globals.alert > 0.05:
		_alert_label.text = "WARY"
	else:
		_alert_label.text = "DETECTION"

	if Globals.alert > 0.15:
		_alert_pulse += delta * 6.0
		var s := 1.0 + 0.14 * sin(_alert_pulse)
		_alert_icon.scale = Vector2(s, s)
		_alert_icon.pivot_offset = _alert_icon.size * 0.5
		_alert_icon.modulate.a = 1.0
	else:
		_alert_icon.scale = Vector2.ONE
		_alert_icon.modulate.a = 0.55

	var won := Globals.phase == "won"
	_again.visible = won or Globals.phase == "caught"
	# On the win card the button is the action; the instruction line only
	# competed with it. The caught card keeps its line, where nothing else says
	# what happens next.
	_message_body.visible = not won
	_again.offset_top = 156.0 if won else 186.0
	_again.offset_bottom = 214.0 if won else 244.0
	var pill_w: float = pill_width_for(Globals.alert)
	_alert_pill.offset_left = -pill_w * 0.5
	_alert_pill.offset_right = pill_w * 0.5
	# The label may only appear once the card is wide enough to hold it, or the
	# text and track spill outside the cream card on the way up.
	var labelled: bool = Globals.alert > 0.055 and _label_fits(pill_w)
	_alert_label.visible = labelled
	_alert_bg.visible = labelled

	# Picking up an acorn has to land somewhere: without a pop the counter just
	# silently changes a digit the child is not looking at.
	if _last_acorns >= 0 and Globals.acorns > _last_acorns:
		_counter_pop = 1.0
	_last_acorns = Globals.acorns
	# Apply the pop before decaying it: one long frame (a hitch, a slow first
	# frame) must still render the full pop instead of eating it unseen.
	var pop_scale: float = 1.0 + 0.32 * _counter_pop * _counter_pop
	_acorn_group.scale = Vector2(pop_scale, pop_scale)
	if _counter_pop > 0.0:
		_counter_pop = maxf(0.0, _counter_pop - delta * 3.2)

	if Globals.phase == "won":
		_message.visible = true
		_message_panel.visible = true
		_message.text = "ESCAPED!"
		_message.add_theme_color_override("font_color", ESCAPED_INK)
		# Totals earned so far, not an instruction: the button is the action on
		# this card and the hint strip already carries the shortcut.
		_message_body.text = Globals.summary_line
		_message_body.visible = Globals.summary_line != ""
		if _message_body.visible:
			_again.offset_top = 186.0
			_again.offset_bottom = 244.0
	elif Globals.phase == "caught":
		_message.visible = true
		_message_panel.visible = true
		_message.text = "SPOTTED!"
		_message.add_theme_color_override("font_color", SPOTTED_INK)
		_message_body.visible = true
		_message_body.text = "Back to the start"
	elif Globals.message != "":
		_message.visible = true
		_message_panel.visible = true
		# A two-line banner would overflow the headline band, so the first line
		# takes the headline and the rest drops to the body.
		var lines := Globals.message.split("\n")
		_message.text = lines[0]
		_message.add_theme_color_override("font_color", HEADLINE_INK)
		_message_body.visible = lines.size() > 1
		_message_body.text = "\n".join(lines.slice(1))
	else:
		_message.visible = false
		_message_body.visible = false
		_message_panel.visible = false


func _format_time(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


## Restart straight from the button; the tap-anywhere path still works for
## players who never touch it. R0-C: a deliberate replay is navigation, so it
## routes through the same router as every other zone change (save first,
## then the deferred swap) instead of reloading the scene behind the scenes.
## The ledger stays untouched: replaying a run is not completing it.
func _on_play_again() -> void:
	Globals.request_zone("park")
