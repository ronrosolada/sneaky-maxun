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