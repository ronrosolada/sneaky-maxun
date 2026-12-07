extends Control
## The procedural hub: the trailhead screen a child lands on before any zone.
##
## Frozen UI contract (R0-A): a full-rect Control root named Hub, a real
## %PlayButton marked PLAY whose `pressed` becomes this node's `play_requested`
## signal, and %BestTime / %TotalAcorns / %Badges labels rendered from
## Globals.profile. Everything is drawn from shapes and system fonts - no
## textures, no navigation, no global pause. The hub shows totals and asks
## permission to play; it never touches the world itself.

const Progress := preload("res://scripts/progress.gd")

## Emitted when the child presses PLAY. Later zone routing listens for this;
## the hub deliberately does not navigate anywhere.
signal play_requested

var _font: SystemFont


func _ready() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Roboto", "Noto Sans", "DejaVu Sans"])
	_font.font_weight = 800
	_style()
	%PlayButton.pressed.connect(_on_play_pressed)
	refresh_totals()


## Renders the durable profile into the three stat labels. Typed so the
## selftest (and any future zone) can call it directly after seeding state.
func refresh_totals() -> void:
	var best := float(Globals.profile.get("best_time", 0.0))
	%BestTime.text = "BEST TIME: --:--" if best <= 0.0 else "BEST TIME: %s" % Globals.clock_text(best)
	%TotalAcorns.text = "TOTAL ACORNS: %d" % Progress.lifetime_acorns(Globals.profile)
	%Badges.text = "BADGES: %d" % Progress.badge_ids(Globals.profile).size()


func _on_play_pressed() -> void:
	play_requested.emit()


## Procedural paint: a dark park-green field, cream lettering, one gold PLAY
## slab. High contrast by construction - the hub is read at arm's length on a
## tablet, and the PLAY target must win every argument with the stats.
func _style() -> void:
	var ink := Color(0.96, 0.94, 0.86)
	var dim := Color(0.80, 0.84, 0.76)
	var bg := get_node_or_null("Backdrop") as ColorRect
	if bg:
		bg.color = Color(0.09, 0.12, 0.10)
	%Title.add_theme_font_override("font", _font)
	%Title.add_theme_font_size_override("font_size", 64)
	%Title.add_theme_color_override("font_color", ink)
	for label_node in [%BestTime, %TotalAcorns, %Badges]:
		var label := label_node as Label
		label.add_theme_font_override("font", _font)
		label.add_theme_font_size_override("font_size", 30)
		label.add_theme_color_override("font_color", dim)
	var play := %PlayButton
	play.add_theme_font_override("font", _font)
	play.add_theme_font_size_override("font_size", 52)
	play.add_theme_color_override("font_color", Color(0.23, 0.14, 0.05))
	play.add_theme_color_override("font_hover_color", Color(0.23, 0.14, 0.05))
	play.add_theme_color_override("font_pressed_color", Color(0.23, 0.14, 0.05))
	play.add_theme_color_override("font_focus_color", Color(0.23, 0.14, 0.05))
	var face := StyleBoxFlat.new()
	face.bg_color = Color(0.95, 0.78, 0.30)
	face.border_color = Color(0.42, 0.28, 0.10)
	face.set_border_width_all(4)
	face.set_corner_radius_all(18)
	face.content_margin_left = 48.0
	face.content_margin_right = 48.0
	face.content_margin_top = 24.0
	face.content_margin_bottom = 24.0
	var hover := face.duplicate()
	hover.bg_color = Color(0.98, 0.83, 0.38)
	var pressed := face.duplicate()
	pressed.bg_color = Color(0.88, 0.70, 0.24)
	play.add_theme_stylebox_override("normal", face)
	play.add_theme_stylebox_override("hover", hover)
	play.add_theme_stylebox_override("pressed", pressed)