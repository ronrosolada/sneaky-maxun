extends Control
## The procedural hub: the trailhead screen a child lands on before any zone.
##
## Frozen UI contract (R0-A): a full-rect Control root named Hub, a real
## %PlayButton marked PLAY whose `pressed` becomes this node's `play_requested`
## signal, and %BestTime / %TotalAcorns / %Badges labels rendered from
## Globals.profile. Everything is drawn from shapes and system fonts - no
## textures, no global pause. The hub shows totals and asks permission to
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