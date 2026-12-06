extends Node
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
var best_time := 0.0      # populated by the game after a win
var run_time := 0.0
## Capture freeze: pins the ranger to his spawn so two runs render the SAME park.
## Patrol walks on accumulated frame time, so without this every screenshot is a
## different moment and before/after comparisons are meaningless.
var debug_freeze := false
## Capture hook: stand Maxun inside the ranger's wedge so the cone fill can be
## judged and A/B'd on a fixed pose.
var debug_conecheck := false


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