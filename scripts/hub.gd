extends Control
## The illustrated trailhead screen a child lands on before any zone.
##
## Frozen UI contract (R0-A): a full-rect Control root named Hub, a real
## %PlayButton marked PLAY whose `pressed` becomes this node's `play_requested`
## signal, and %BestTime / %TotalAcorns / %Badges labels rendered from
## Globals.profile. The artwork is decorative; the hub never pauses the tree.
## The hub shows totals and asks permission to
## play; since R0-B the only thing it does with that ask is hand it to
## Globals.request_zone("park"), which saves the profile before the scene
## swap. The hub still never touches the world itself.

const Progress := preload("res://scripts/progress.gd")

## Emitted when the child presses PLAY. Since R0-B this node routes the ask
## itself through Globals, so the durable save happens before any navigation.
signal play_requested

## Debug boot matrix (R0-B2): the debug-arg compatibility table, made
## explicit instead of accidental. resolve_boot_zone() is the single source
## of truth and a pure function of the argument list, so the selftest can
## verify every row without relaunching the game:
##   - an exact --zone=hub always boots the hub, even alongside a bare
##     --capture=; --zone=park is the explicit opt-in to a debug boot;
##   - otherwise any park-specific debug arg (or a bare --capture=) implies
##     park;
##   - an unknown --zone= id warns and falls back to the normal entry (hub),
##     never crashes, and never boots the park even when park flags are also
##     present - a typo must be visible, not silently absorbed.
## The debug bypass boots the park directly and deliberately bypasses
## request_zone: no profile write on this path, one swap per launch, and the
## routing guard is left untouched so normal PLAY routing keeps working
## afterwards. --show-title keeps the legacy title card reachable from the
## park; bare --capture= still lands in the park for the screenshot harness.
const PARK_BOOT_FLAGS := ["--freeze", "--conecheck", "--show-title"]
const PARK_BOOT_PREFIXES := ["--capture=", "--phase=", "--daytime=", "--alert=", "--acorns=", "--player="]
const ZONE_ARG_PREFIX := "--zone="

var _font: SystemFont


func _ready() -> void:
	if resolve_boot_zone(OS.get_cmdline_user_args()) == "park":
		# Deferred so the swap happens after this node finishes entering the
		# tree; one-shot per launch, and no profile write on this path.
		call_deferred("_boot_park")
		return
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Roboto", "Noto Sans", "DejaVu Sans"])
	_font.font_weight = 800
	$Backdrop.texture = Art.tex("keyart/key_art_1920x1080.png")
	%TitleArt.texture = Art.tex("ui/hub_wordmark.png")
	%ClockIcon.texture = Art.tex("ui/icon_clock.png")
	%AcornIcon.texture = Art.tex("ui/icon_acorn.png")
	%BadgeIcon.texture = Art.tex("ui/icon_badge.png")
	_style()
	%PlayButton.pressed.connect(_on_play_pressed)
	play_requested.connect(_on_play_requested)
	refresh_totals()


## The debug boot matrix (R0-B2), resolved from a bare argument list so the
## selftest can verify every row without relaunching the game. Returns
## "park" for a debug boot, "hub" for an explicit --zone=hub, and "" for no
## intent - the normal entry (the hub) runs. A later valid --zone= wins over
## an earlier one; an unknown id warns and ends the lookup at the normal
## entry, so a typo can never silently boot the park.
static func resolve_boot_zone(args: PackedStringArray) -> String:
	var zone := ""
	for arg in args:
		if arg.begins_with(ZONE_ARG_PREFIX):
			var id := arg.substr(ZONE_ARG_PREFIX.length())
			if id == "hub" or id == "park":
				zone = id
			else:
				push_warning("hub: unknown --zone id '%s'; falling back to the normal entry (hub)" % id)
				return ""
	if zone != "":
		return zone
	for arg in args:
		for prefix in PARK_BOOT_PREFIXES:
			if arg.begins_with(prefix):
				return "park"
		if arg in PARK_BOOT_FLAGS:
			return "park"
	return ""


func _boot_park() -> void:
	get_tree().change_scene_to_file(Globals.ZONE_SCENES["park"])


## Renders the durable profile into the three stat labels. Typed so the
## selftest (and any future zone) can call it directly after seeding state.
func refresh_totals() -> void:
	var best := float(Globals.profile.get("best_time", 0.0))
	%BestTime.text = "BEST TIME: --:--" if best <= 0.0 else "BEST TIME: %s" % Globals.clock_text(best)
	%TotalAcorns.text = "TOTAL ACORNS: %d" % Progress.lifetime_acorns(Globals.profile)
	%Badges.text = "BADGES: %d" % Progress.badge_ids(Globals.profile).size()


func _on_play_pressed() -> void:
	play_requested.emit()


## R0-B routing: the hub's only navigation. Globals saves the profile first
## and only then swaps the scene, so nothing durable is lost in the transition.
func _on_play_requested() -> void:
	Globals.request_zone("park")


## Trail-sign styling. The stats plate is opaque so contrast doesn't depend on
## the scene behind it; PLAY uses the same hit rect in every visual state.
func _style() -> void:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("162d25")
	plate.border_color = Color("748455")
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(22)
	plate.content_margin_left = 32.0
	plate.content_margin_right = 32.0
	plate.content_margin_top = 14.0
	plate.content_margin_bottom = 14.0
	plate.shadow_color = Color(0.02, 0.07, 0.05, 0.55)
	plate.shadow_size = 8
	plate.shadow_offset = Vector2(0, 4)
	%StatsPlate.add_theme_stylebox_override("panel", plate)
	for label_node in [%BestTime, %TotalAcorns, %Badges]:
		var label := label_node as Label
		label.add_theme_font_override("font", _font)
		label.add_theme_font_size_override("font_size", 26)
		label.add_theme_color_override("font_color", Color("fff4d6"))
	var play := %PlayButton
	play.add_theme_font_override("font", _font)
	play.add_theme_font_size_override("font_size", 52)
	play.add_theme_color_override("font_color", Color(0.23, 0.14, 0.05))
	play.add_theme_color_override("font_hover_color", Color(0.23, 0.14, 0.05))
	play.add_theme_color_override("font_pressed_color", Color(0.23, 0.14, 0.05))
	play.add_theme_color_override("font_focus_color", Color(0.23, 0.14, 0.05))
	var face := StyleBoxFlat.new()
	face.bg_color = Color("f8c959")
	face.border_color = Color("895429")
	face.set_border_width_all(3)
	face.border_width_bottom = 8
	face.set_corner_radius_all(25)
	face.shadow_color = Color(0.04, 0.09, 0.06, 0.67)
	face.shadow_size = 8
	face.shadow_offset = Vector2(0, 5)
	face.content_margin_left = 48.0
	face.content_margin_right = 48.0
	face.content_margin_top = 18.0
	face.content_margin_bottom = 20.0
	var hover := face.duplicate() as StyleBoxFlat
	hover.bg_color = Color("ffdc77")
	var pressed := face.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("e6a643")
	pressed.border_width_top = 8
	pressed.border_width_bottom = 3
	pressed.content_margin_top = 20.0
	pressed.content_margin_bottom = 18.0
	pressed.shadow_size = 3
	pressed.shadow_offset = Vector2(0, 2)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("fff4d6")
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(29)
	focus.set_expand_margin_all(5)
	play.add_theme_stylebox_override("normal", face)
	play.add_theme_stylebox_override("hover", hover)
	play.add_theme_stylebox_override("pressed", pressed)
	play.add_theme_stylebox_override("focus", focus)