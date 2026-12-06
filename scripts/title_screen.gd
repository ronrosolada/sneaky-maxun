extends CanvasLayer
## Trailhead / title screen using the Planie key art.
## Pauses the world until the player taps, so the first frame is always the title card.

var _tap_panel: Panel
var _shade: ColorRect
var _card: Panel
var _title: Label
var _tap: Label
var _t := 0.0
var _started := false
var _font: SystemFont


func _ready() -> void:
	layer = 30
	add_to_group("title")
	process_mode = Node.PROCESS_MODE_ALWAYS

	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Roboto", "Noto Sans", "DejaVu Sans"])
	_font.font_weight = 800

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := TextureRect.new()
	bg.texture = Art.tex("keyart/key_art_1920x1080.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Only enough shade to separate the words from the art. At 0.30 the key art
	# went muddy and the foreground character lost its colour.
	_shade = ColorRect.new()
	var shade := _shade
	shade.color = Color(0.02, 0.05, 0.03, 0.18)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Planie's review: the outcome cards read as one paper family while this
	# screen was pale lettering with heavy outlines laid straight over the park.
	# Same card, same ink, so all three surfaces match.
	_card = Panel.new()
	var card_style := StyleBoxTexture.new()
	var panel_tex := Art.tex("ui/panel_9slice.png")
	if panel_tex:
		card_style.texture = panel_tex
		card_style.set_texture_margin_all(28)
	card_style.content_margin_left = 44
	card_style.content_margin_right = 44
	card_style.content_margin_top = 30
	card_style.content_margin_bottom = 30
	_card.add_theme_stylebox_override("panel", card_style)
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	# Band the card across the top: the key art puts the hero dead centre, so any
	# centred card buries the one character the screen is selling. The band is
	# proportional, not a fixed pixel height: a 720-px-tall window used to slice
	# the card's top border off the screen.
	_card.anchor_top = 0.04
	_card.anchor_bottom = 0.475
	_card.offset_left = -350
	_card.offset_right = 350
	_card.offset_top = 0.0
	_card.offset_bottom = 0.0
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_card)

	_title = _label(_card, 60, 0.05, 0.31)
	var title := _title
	title.text = "SNEAKY MAXUN"
	title.add_theme_color_override("font_color", Color(0.20, 0.13, 0.07))
	title.add_theme_constant_override("outline_size", 0)

	var subtitle := _label(_card, 22, 0.36, 0.47)
	subtitle.text = "A quiet park. Six acorns. One way out."
	subtitle.add_theme_color_override("font_color", Color(0.34, 0.26, 0.17))
	subtitle.add_theme_constant_override("outline_size", 0)

	_tap_panel = Panel.new()
	# Use the pack's bevelled button frame rather than a hand-rolled StyleBoxFlat,
	# so the prompt matches the rest of the UI art. Fall back to the flat pill if
	# the asset is ever missing.
	var tap_style: StyleBox = StyleBoxFlat.new()
	var btn_tex := Art.tex("ui/button_9slice.png")
	if btn_tex:
		var slice := StyleBoxTexture.new()
		slice.texture = btn_tex
		slice.set_texture_margin_all(28)
		slice.content_margin_left = 26
		slice.content_margin_right = 26
		slice.content_margin_top = 10
		slice.content_margin_bottom = 10
		tap_style = slice
	else:
		var flat := tap_style as StyleBoxFlat
		flat.bg_color = Color(0.97, 0.93, 0.80, 0.98)
		flat.border_color = Color(0.38, 0.29, 0.18, 1.0)
		flat.set_border_width_all(2)
		flat.set_corner_radius_all(14)
	_tap_panel.add_theme_stylebox_override("panel", tap_style)
	_tap_panel.anchor_left = 0.5
	_tap_panel.anchor_right = 0.5
	_tap_panel.anchor_top = 0.66
	_tap_panel.anchor_bottom = 0.66
	_tap_panel.offset_left = -150
	_tap_panel.offset_right = 150
	_tap_panel.offset_top = -28
	_tap_panel.offset_bottom = 28
	_tap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_tap_panel)

	_tap = _label(_tap_panel, 27, 0.0, 1.0)
	_tap.text = "TAP TO START"
	_tap.add_theme_color_override("font_color", Color(0.26, 0.17, 0.09))
	_tap.add_theme_constant_override("outline_size", 0)

	get_tree().paused = true


func _process(delta: float) -> void:
	_t += delta
	if _tap_panel:
		_tap_panel.modulate.a = 0.84 + 0.16 * sin(_t * 2.6)


func _input(event: InputEvent) -> void:
	if _started:
		return
	var go := false
	if event is InputEventScreenTouch and event.pressed:
		go = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		go = true
	elif event is InputEventKey and event.pressed and not event.echo:
		go = true
	if go:
		_start()


## True once the player has tapped through the card.
func is_started() -> bool:
	return _started


func _start() -> void:
	_started = true
	get_tree().paused = false
	queue_free()


func _label(parent: Control, font_size: int, top: float, bottom: float) -> Label:
	var l := Label.new()
	if _font:
		l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.03, 0.94))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = top
	l.anchor_bottom = bottom
	l.offset_left = 16
	l.offset_right = -16
	parent.add_child(l)
	return l