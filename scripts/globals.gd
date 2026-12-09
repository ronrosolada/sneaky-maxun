extends Node

const SaveStore := preload("res://scripts/save_store.gd")
const Progress := preload("res://scripts/progress.gd")

## Shared session state for Sneaky Maxun.
## Kept in one autoload so UI, player and guards never need hard references.

# Touch input (written by the on-screen controls, read by the player).
var touch_move := Vector2.ZERO
var touch_sneak := false
var touch_interact := false

# Run state.
var alert := 0.0          # 0..1 detection meter
var acorns := 0
## Aliased to Progress's named slot count: the default must equal what the park
## actually spawns, and Progress owns that number.
var acorns_total := Progress.PARK_ACORN_SLOT_COUNT
var phase := "collect"    # collect | escape | caught | won
var hidden := false
var sneaking := false
var message := ""
var message_timer := 0.0
## End-card totals, built once when the run closes (empty during play).
var summary_line := ""
var best_time := 0.0      # best win time, persisted through SaveStore
var profile: Dictionary = {}  # durable player state; see scripts/save_store.gd
## Overridable so tests never write the player's real save.
var profile_path: String = SaveStore.DEFAULT_PATH
var run_time := 0.0

# --- Day clock ---------------------------------------------------------------
## One outing runs from morning through dusk. Dusk is not just a colour: rangers
## see further, so scavenging slowly is a real trade-off rather than a stopwatch.
## 120 s so a deliberate run sees dusk at ~86 s while a speedrun never does:
## the clock is a cost you can outrun, not a wall.
const DAY_LENGTH := 120.0
const DUSK_AT := 0.72
var day_time := 0.0        # 0..1 through the outing
var day_phase := "morning" # morning | day | dusk
## >= 0 pins the clock (captures and tests); the clock then ignores delta.
var debug_day_time := -1.0
## Capture freeze: pins the ranger to his spawn so two runs render the SAME park.
## Patrol walks on accumulated frame time, so without this every screenshot is a
## different moment and before/after comparisons are meaningless.
var debug_freeze := false
## Capture hook: stand Maxun inside the ranger's wedge so the cone fill can be
## judged and A/B'd on a fixed pose.
var debug_conecheck := false


# --- Zone routing (R0-B) -----------------------------------------------------
## Scene paths keyed by zone id. The park keeps its legacy path so existing
## --capture= commands and tooling keep working unchanged.
const ZONE_CATALOG := preload("res://data/zones.tres")
## Set while a route is in flight. Any request while it is up is re-entrancy
## and is refused; the guard clears when the scene swap lands (scene_changed)
## or immediately when the swap fails, so a failed route never leaves the
## player stuck behind a stale guard.
var _routing := false


func _ready() -> void:
	get_tree().scene_changed.connect(_on_scene_changed)
	reload_profile()


## (Re)reads the durable profile and the best time derived from it. Boot calls
## this once; any zone may call it to pull a fresh copy from disk.
func reload_profile() -> void:
	profile = SaveStore.load_profile(profile_path)
	best_time = float(profile.get("best_time", 0.0))


func zone_scene(zone: String) -> String:
	return ZONE_CATALOG.scenes.get(zone, "")


## A hub entered by a live request is not a second application launch.
func is_zone_transitioning() -> bool:
	return _routing


## The one door between zones. The profile is saved FIRST, so a scene swap can
## never strand durable state in memory: if the save fails the player stays
## put, the guard was never raised, and the next press can retry. The guard is
## then raised SYNCHRONOUSLY, before the swap is queued: two requests in the
## same frame cannot both save and both queue a scene change, because the
## second one sees the guard already up and is refused (first destination
## wins). Unknown ids are refused; a same-zone request is allowed when no
## route is in flight (a deliberate replay reloads the zone).
func request_zone(zone: String) -> bool:
	var scene := zone_scene(zone)
	if scene.is_empty() or not ResourceLoader.exists(scene, "PackedScene"):
		push_warning("Globals.request_zone: unknown zone '%s'" % zone)
		return false
	if _routing:
		push_warning("Globals.request_zone: a route is already in flight; refusing '%s'" % zone)
		return false
	var next_profile := profile.duplicate(true)
	next_profile["last_zone"] = zone
	if not SaveStore.save_profile(next_profile, profile_path):
		push_warning("Globals.request_zone: profile save failed; staying put")
		return false
	profile["last_zone"] = zone
	_routing = true
	call_deferred("_route_to", scene)
	return true


func _route_to(scene: String) -> void:
	# The guard was raised synchronously by request_zone(); this only
	# releases it if the swap itself fails. Success releases it via
	# scene_changed.
	var err := get_tree().change_scene_to_file(scene)
	if err != OK:
		push_warning("Globals.request_zone: cannot enter '%s' (%s)" % [scene, error_string(err)])
		_routing = false


func _on_scene_changed() -> void:
	# The swap landed (or some other scene change happened): the route is over
	# and the guard is released.
	_routing = false


## Called once per finished run, from the real win path only. Captures and
## debug-forced end states must not touch the player's profile.
## Records the attempt and returns the badges it earned. The store is re-read
## first so a long session never writes back a stale copy of the profile.
func record_run(seconds: float, won: bool) -> Array:
	profile = SaveStore.load_profile(profile_path)
	var fresh: Array = Progress.finish_run(profile, won, seconds, acorns, acorns_total)
	if won and (best_time <= 0.0 or seconds < best_time):
		best_time = seconds
		profile["best_time"] = best_time
	SaveStore.save_profile(profile, profile_path)
	return fresh


## Persists a pickup immediately: a child who closes the app mid-run should not
## lose the acorn they just found.
func note_pickup(slot: int) -> Array:
	var fresh: Array = Progress.record_pickup(profile, slot)
	SaveStore.save_profile(profile, profile_path)
	return fresh


## The end card's totals. "This run" is separate from "total" on purpose: a
## child who just collected six acorns must never be shown a bare "0".
func run_summary(fresh: Array) -> String:
	var bits: Array = ["%d THIS RUN" % acorns]
	bits.append("%d TOTAL" % Progress.lifetime_acorns(profile))
	bits.append("%d BADGES" % Progress.badge_ids(profile).size())
	var line := " · ".join(bits)
	if best_time > 0.0:
		line = "BEST %s\n" % clock_text(best_time) + line
	if not fresh.is_empty():
		var names: Array = []
		for id in fresh:
			names.append(Progress.BADGE_NAMES.get(id, id))
		line += "\nNEW: " + ", ".join(names)
	return line


static func clock_text(seconds: float) -> String:
	var whole := int(maxf(0.0, seconds))
	return "%02d:%02d" % [whole / 60, whole % 60]


static func phase_for(t: float) -> String:
	if t < 0.30:
		return "morning"
	if t < DUSK_AT:
		return "day"
	return "dusk"


## Tint multiplied over the world wash. Neutral at noon, faintly cool at dawn,
## warm and dimmer at dusk. Deliberately weak: readability outranks atmosphere.
static func day_tint(t: float) -> Color:
	if t < 0.30:
		return Color(0.94, 0.97, 1.0).lerp(Color(1.0, 1.0, 1.0), clampf(t / 0.30, 0.0, 1.0))
	if t < DUSK_AT:
		return Color(1.0, 1.0, 1.0)
	var k := clampf((t - DUSK_AT) / (1.0 - DUSK_AT), 0.0, 1.0)
	return Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.80, 0.62), k)


func advance_day(delta: float) -> void:
	if debug_day_time >= 0.0:
		day_time = debug_day_time
		day_phase = phase_for(day_time)
		return
	if debug_freeze:
		return
	day_time = minf(1.0, day_time + delta / DAY_LENGTH)
	day_phase = phase_for(day_time)


func reset() -> void:
	touch_move = Vector2.ZERO
	touch_sneak = false
	touch_interact = false
	alert = 0.0
	acorns = 0
	phase = "collect"
	hidden = false
	sneaking = false
	message = ""
	message_timer = 0.0
	run_time = 0.0
	day_time = 0.0
	day_phase = "morning"
	summary_line = ""