extends Node

const SaveStore := preload("res://scripts/save_store.gd")

## Shared session state for Sneaky Maxun.
## Kept in one autoload so UI, player and guards never need hard references.

# Touch input (written by the on-screen controls, read by the player).
var touch_move := Vector2.ZERO
var touch_sneak := false
var touch_interact := false

# Run state.
var alert := 0.0          # 0..1 detection meter
var acorns := 0
var acorns_total := 6
var phase := "collect"    # collect | escape | caught | won
var hidden := false
var sneaking := false
var message := ""
var message_timer := 0.0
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


func _ready() -> void:
	profile = SaveStore.load_profile(profile_path)
	best_time = float(profile.get("best_time", 0.0))


## Called once per finished run, from the real win path only. Captures and
## debug-forced end states must not touch the player's profile.
func record_run(seconds: float, won: bool) -> void:
	profile = SaveStore.load_profile(profile_path)
	profile["runs"] = int(profile.get("runs", 0)) + 1
	if won:
		profile["wins"] = int(profile.get("wins", 0)) + 1
		if best_time <= 0.0 or seconds < best_time:
			best_time = seconds
		profile["best_time"] = best_time
	SaveStore.save_profile(profile, profile_path)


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