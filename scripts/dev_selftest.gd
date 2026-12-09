extends Node

const SaveStore := preload("res://scripts/save_store.gd")
const Progress := preload("res://scripts/progress.gd")
const PlayerMeta := preload("res://scripts/player.gd")
const BenchFront := preload("res://scripts/bench_layer.gd")
const HubScene := preload("res://scenes/hub.tscn")
## The hub script, preloaded so the R0-B2 debug-boot matrix probe can call
## resolve_boot_zone() as a pure function without relaunching the game.
const HubScript := preload("res://scripts/hub.gd")
## Headless gameplay self-test, active only with `-- --selftest`.
## Exercises pickups, the escape gate, bush cover and the caught/respawn loop.

var _failures := 0
var _checks := 0

## The park zone scene. Was the entry point per project.godot until R0-B made
## the hub the entry; still held as a constant so tests assert it resolves and
## the prop probe can instantiate it directly.
const FALLBACK_SCENE := "res://scenes/main.tscn"
## The R0-B entry scene: project.godot launches the hub, and PLAY routes into
## the park through Globals.request_zone.
const HUB_SCENE := "res://scenes/hub.tscn"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--selftest-resume" in args:
		# Opt-in, read-only second-launch proof: boots the real scene with
		# the real XDG profile and only asserts what disk already holds.
		_run_resume.call_deferred()
		return
	if not "--selftest" in args:
		return
	# Saves are part of the system under test, so the suite must not touch the
	# player's real profile. The gate test below drives a genuine win, which
	# writes here and proves the win -> save handoff end to end.
	Globals.profile_path = "user://selftest_live_profile.json"
	var live := DirAccess.open("user://")
	for suffix in ["", ".tmp", ".old", ".corrupt"]:
		if live.file_exists(Globals.profile_path.get_file() + suffix):
			live.remove(Globals.profile_path.get_file() + suffix)
	_run.call_deferred()


## Drive the player with the same vector a thumb would supply, through real
## physics and real colliders. Everywhere else this suite teleports, which can
## never catch a park that is walled off from the acorns.
func _walk_near(who: Node2D, target: Vector2, budget_frames: int, stop := 55.0, done := Callable()) -> bool:
	var stuck := 0
	var last: Vector2 = who.global_position
	var side := 1.0
	for i in budget_frames:
		if done.is_valid() and done.call():
			Globals.touch_move = Vector2.ZERO
			return true
		var to: Vector2 = target - who.global_position
		if to.length() <= stop:
			Globals.touch_move = Vector2.ZERO
			return true
		var dir: Vector2 = to.normalized()
		if stuck > 12:
			# Sliding along a trunk beats pushing into it forever.
			dir = dir.rotated(side * PI * 0.5)
		Globals.touch_move = dir
		await get_tree().physics_frame
		if who.global_position.distance_to(last) < 0.6:
			stuck += 1
			if stuck % 40 == 0:
				side = -side
		else:
			stuck = 0
		last = who.global_position
	Globals.touch_move = Vector2.ZERO
	return false


func _check(label: String, condition: bool, detail := "") -> void:
	_checks += 1
	if condition:
		print("TEST PASS  %s" % label)
	else:
		_failures += 1
		print("TEST FAIL  %s  %s" % [label, detail])


## Top-level z_index declared in a script (first bare `z_index = N` line).
func _z_index_of(path: String) -> float:
	var source := FileAccess.get_file_as_string(path)
	for line in source.split("\n"):
		var text := line.strip_edges()
		if text.begins_with("z_index ="):
			return text.split("=")[1].strip_edges().to_float()
	return 0.0


## True when any node in the live tree runs the given script resource. Used to
## prove the PLAY route lands in the park with no legacy title card in between.
func _tree_has_script(script_path: String) -> bool:
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		var node_script: Script = node.get_script()
		if node_script != null and node_script.resource_path == script_path:
			return true
		for child in node.get_children():
			stack.push_back(child)
	return false


func _run() -> void:
	_check("entry scene resolves", ResourceLoader.exists(HUB_SCENE))
	_check("entry scene matches project setting",
		ProjectSettings.get_setting("application/run/main_scene") == HUB_SCENE)
	_check("the park scene still resolves behind the hub", ResourceLoader.exists(FALLBACK_SCENE))

	# --- Hub scene probe (R0-A) --------------------------------------------
	# The hub is the first screen a child sees, so its contract is verified
	# here, before the park leg drives a single frame: real labels, a real
	# PLAY button, and totals rendered from the profile - never hard-coded
	# strings. Everything runs against an in-memory profile; nothing here
	# writes the player's save, and the session state is restored afterwards.
	var hub_prev_profile: Dictionary = Globals.profile
	var hub_prev_snapshot: Dictionary = hub_prev_profile.duplicate(true)
	var hub_prev_path: String = Globals.profile_path
	Globals.profile = SaveStore.blank()
	var hub: Control = HubScene.instantiate()
	# Put this copy above the live controls in GUI hit-test order; the
	# autoload's own children sit behind the launch scene.
	get_tree().current_scene.add_child(hub, true)
	await get_tree().process_frame
	await get_tree().process_frame
	var hub_rect: Rect2 = hub.get_global_rect()
	var hub_view: Rect2 = hub.get_viewport().get_visible_rect()
	_check("hub root is a full-rect Control named Hub",
		hub.name == "Hub" and hub_rect.position.x <= 0.0 and hub_rect.position.y <= 0.0
		and hub_rect.end.x >= hub_view.end.x - 0.5 and hub_rect.end.y >= hub_view.end.y - 0.5,
		"rect=%s view=%s" % [str(hub_rect), str(hub_view)])
	var hub_title: Label = hub.get_node("%Title")
	_check("hub carries the SNEAKY MAXUN title", hub_title != null and hub_title.text == "SNEAKY MAXUN")
	var hub_best: Label = hub.get_node("%BestTime")
	var hub_acorns: Label = hub.get_node("%TotalAcorns")
	var hub_badges: Label = hub.get_node("%Badges")
	_check("a blank profile shows the missing-best placeholder and zero totals",
		hub_best.text == "BEST TIME: --:--" and hub_acorns.text == "TOTAL ACORNS: 0"
		and hub_badges.text == "BADGES: 0",
		"%s | %s | %s" % [hub_best.text, hub_acorns.text, hub_badges.text])
	var hub_play: Button = hub.get_node("%PlayButton")
	_check("PLAY is a real button marked PLAY", hub_play != null and hub_play.text == "PLAY")
	var hub_fires: Array = []
	hub.play_requested.connect(func() -> void: hub_fires.append(1))
	# R0-B: this probe instance must stay isolated. The routing section below
	# proves the real route on the live launch hub, so the routing handler is
	# disconnected before emitting - otherwise the probe would write the
	# profile and swap the scene mid-measurement.
	hub.play_requested.disconnect(Callable(hub, &"_on_play_requested"))
	hub_play.emit_signal("pressed")
	_check("pressing PLAY emits play_requested exactly once", hub_fires.size() == 1,
		"fires=%d" % hub_fires.size())
	var hub_seeded := SaveStore.blank()
	hub_seeded["best_time"] = 42.5
	hub_seeded["counters"] = {"acorns": 7}
	hub_seeded["badges"] = ["first_pickup", "escape_artist"]
	Globals.profile = hub_seeded
	hub.refresh_totals()
	_check("a seeded profile renders its lifetime totals",
		hub_best.text == "BEST TIME: 00:42" and hub_acorns.text == "TOTAL ACORNS: 7"
		and hub_badges.text == "BADGES: 2",
		"%s | %s | %s" % [hub_best.text, hub_acorns.text, hub_badges.text])
	# No clipping at either tablet/window height: shrink to 720, measure,
	# repeat at the suite's own taller window, then put the window back.
	var hub_win: Window = hub.get_window()
	var hub_orig: Vector2i = hub_win.size
	var hub_fits := true
	var hub_note := ""
	for hub_size in [Vector2i(1280, 720), Vector2i(1280, 854)]:
		hub_win.size = hub_size
		await get_tree().process_frame
		await get_tree().process_frame
		var hub_fit_view: Vector2 = hub.get_viewport().get_visible_rect().size
		for n in [hub_title, hub_play, hub_best, hub_acorns, hub_badges]:
			var r: Rect2 = (n as Control).get_global_rect()
			if r.position.x < -0.5 or r.position.y < -0.5 or r.end.x > hub_fit_view.x + 0.5 or r.end.y > hub_fit_view.y + 0.5:
				hub_fits = false
				hub_note += "%s=%s beyond %s; " % [n.name, str(r), str(hub_fit_view)]
	_check("nothing clips at 1280x720 or 1280x854", hub_fits, hub_note)
	await _probe_illustrated_hub(hub, hub_seeded)
	hub_win.size = hub_orig
	await get_tree().process_frame
	var hub_play_rect: Rect2 = hub_play.get_global_rect()
	var hub_stat_area := 0.0
	for n in [hub_best, hub_acorns, hub_badges]:
		hub_stat_area = maxf(hub_stat_area, (n as Control).get_global_rect().get_area())
	_check("the PLAY target dominates every stat label",
		hub_play_rect.get_area() >= 2.0 * hub_stat_area and hub_play_rect.size.y >= 120.0,
		"play=%s stat_area=%.0f" % [str(hub_play_rect), hub_stat_area])
	hub.queue_free()
	await get_tree().process_frame
	Globals.profile = hub_prev_profile
	Globals.profile_path = hub_prev_path
	_check("the hub probe restored the session profile and path untouched",
		Globals.profile == hub_prev_snapshot and Globals.profile_path == hub_prev_path)

	# --- Zone routing probe (R0-B) -------------------------------------------
	# The launch scene is the hub; PLAY must save the profile BEFORE the scene
	# swaps and land in the live park with no title screen in between. Every
	# write here goes to the isolated selftest profile path set in _ready.
	var routed: Node = get_tree().current_scene
	_check("the launch scene is the hub",
		routed != null and routed.scene_file_path == HUB_SCENE,
		"current=%s" % str(routed.scene_file_path if routed != null else "null"))
	_check("request_zone refuses an unknown zone", Globals.request_zone("nowhere") == false)

	# Save-before-route: dirty a sentinel in the in-memory profile, press the
	# LIVE hub's PLAY, then read the file back from disk while the current
	# scene is still the hub - the swap is deferred, so the save must already
	# be on disk at this exact moment. The sentinel is a bool because
	# SaveStore._normalise only keeps boolean flag values.
	Globals.profile["flags"]["route_sentinel"] = true
	var live_hub: Control = get_tree().current_scene
	var live_play: Button = live_hub.get_node("%PlayButton")
	var live_window := live_hub.get_window()
	var live_size := live_window.size
	live_window.size = Vector2i(1280, 720)
	await get_tree().process_frame
	await get_tree().process_frame
	var press_count := [0]
	live_play.pressed.connect(func() -> void: press_count[0] += 1)
	_click_hub_play(live_play)
	var disk_json := JSON.new()
	var disk_parsed: Variant = null
	if disk_json.parse(FileAccess.get_file_as_string(Globals.profile_path)) == OK:
		disk_parsed = disk_json.data
	var disk_flags: Dictionary = disk_parsed.get("flags", {}) if disk_parsed is Dictionary else {}
	var still_hub: Node = get_tree().current_scene
	_check("GUI pointer press activates the live PLAY once", press_count[0] == 1)
	_check("PLAY saves the profile before the scene changes",
		disk_flags.get("route_sentinel") == true and still_hub == live_hub,
		"sentinel=%s scene=%s" % [str(disk_flags.get("route_sentinel")),
			str(still_hub.scene_file_path if still_hub != null else "null")])
	live_window.size = live_size

	# The deferred swap must land in the park. Bounded waits so a failure
	# reports a check name instead of hanging the suite.
	var arrived := false
	for i in 60:
		await get_tree().process_frame
		var cur: Node = get_tree().current_scene
		if cur != null and cur.has_method("is_in_bush"):
			arrived = true
			break
	_check("PLAY reaches the live park", arrived,
		"current=%s" % str(get_tree().current_scene.scene_file_path
			if get_tree().current_scene != null else "null"))
	_check("the route lands in the park scene with no title screen in between",
		arrived and get_tree().current_scene.scene_file_path == FALLBACK_SCENE
		and not _tree_has_script("res://scripts/title_screen.gd"))
	_check("the route guard released after the swap", Globals._routing == false)

	# Failed write: an unwritable path must refuse the route, leave the scene
	# untouched and release the guard. Restoring the path makes the next
	# request succeed - a same-zone replay, which reloads the park.
	var live_path: String = Globals.profile_path
	Globals.profile_path = "user://selftest_missing_dir/profile.json"
	var refused := Globals.request_zone("park")
	var park_before: Node = get_tree().current_scene
	_check("a failed profile write refuses the route and leaves the player put",
		refused == false and get_tree().current_scene == park_before
		and Globals._routing == false,
		"refused=%s" % str(refused))
	Globals.profile_path = live_path
	var replay := Globals.request_zone("park")
	var reloaded := false
	for i in 60:
		await get_tree().process_frame
		var cur2: Node = get_tree().current_scene
		if cur2 != null and cur2 != park_before and cur2.has_method("is_in_bush"):
			reloaded = true
			break
	_check("a second request after restoring the path succeeds",
		replay == true and reloaded and Globals._routing == false,
		"replay=%s reloaded=%s" % [str(replay), str(reloaded)])

	# --- R0-1: the routing guard rises synchronously (same-frame contention) --
	# Two request_zone() calls in one frame must not both save and both queue
	# a scene swap: the guard is raised inside request_zone(), before the
	# deferred swap is queued, so the second call sees it up and is refused.
	# The first destination wins and exactly one scene_changed fires. The
	# reward fields are snapshotted around every probe: a refused or duplicate
	# request must never write one. Every probe ends back in a known scene and
	# releases the guard, so the suite continues undisturbed.
	var guard_counts: Array = [0]
	var _count_guard_change := func() -> void:
		guard_counts[0] += 1
	get_tree().scene_changed.connect(_count_guard_change)
	var guard_total := 0
	var guard_rewards_before: Dictionary = Globals.profile.duplicate(true)
	# Probe 1: same-frame same-zone replay contention. A deliberate replay
	# reloads the park exactly once; the duplicate tap in the same frame is
	# refused while the guard is up.
	guard_counts[0] = 0
	var same_first: bool = Globals.request_zone("park")
	var same_guard_up: bool = Globals._routing
	var same_second: bool = Globals.request_zone("park")
	var same_settled := false
	for i in 60:
		await get_tree().process_frame
		if guard_counts[0] >= 1:
			same_settled = true
			break
	guard_total += guard_counts[0]
	var same_scene: String = str(get_tree().current_scene.scene_file_path
		if get_tree().current_scene != null else "null")
	_check("same-frame same-zone replay: first accepted, duplicate refused",
		same_first and same_guard_up and not same_second,
		"first=%s guard_up=%s second=%s" % [str(same_first), str(same_guard_up), str(same_second)])
	_check("same-frame same-zone replay: one transition, park lands, guard released",
		same_settled and guard_counts[0] == 1 and same_scene == FALLBACK_SCENE
		and Globals._routing == false,
		"changes=%d scene=%s guard=%s" % [guard_counts[0], same_scene, str(Globals._routing)])
	# Probe 2: same-frame conflicting zones. The first request (hub) wins and
	# lands; the conflicting park request is refused, not queued to override.
	guard_counts[0] = 0
	var clash_first: bool = Globals.request_zone("hub")
	var clash_guard_up: bool = Globals._routing
	var clash_second: bool = Globals.request_zone("park")
	var clash_settled := false
	for i in 60:
		await get_tree().process_frame
		if guard_counts[0] >= 1:
			clash_settled = true
			break
	guard_total += guard_counts[0]
	var clash_scene: String = str(get_tree().current_scene.scene_file_path
		if get_tree().current_scene != null else "null")
	_check("same-frame conflicting zones: first accepted, conflicting request refused",
		clash_first and clash_guard_up and not clash_second,
		"first=%s guard_up=%s second=%s" % [str(clash_first), str(clash_guard_up), str(clash_second)])
	_check("conflicting zones: first destination wins (hub), one transition, guard released",
		clash_settled and guard_counts[0] == 1 and clash_scene == HUB_SCENE
		and Globals._routing == false,
		"changes=%d scene=%s guard=%s" % [guard_counts[0], clash_scene, str(Globals._routing)])
	# Probe 3: back/replay contention during an in-flight route. A second tap
	# (BACK to hub, or a HUD replay) while the swap is queued is refused; the
	# in-flight destination (park) still lands exactly once.
	guard_counts[0] = 0
	var back_first: bool = Globals.request_zone("park")
	var back_guard_up: bool = Globals._routing
	var back_second: bool = Globals.request_zone("hub")
	var back_settled := false
	for i in 60:
		await get_tree().process_frame
		if guard_counts[0] >= 1:
			back_settled = true
			break
	guard_total += guard_counts[0]
	var back_scene: String = str(get_tree().current_scene.scene_file_path
		if get_tree().current_scene != null else "null")
	_check("back/replay contention during a route: in-flight request accepted, second refused",
		back_first and back_guard_up and not back_second,
		"first=%s guard_up=%s second=%s" % [str(back_first), str(back_guard_up), str(back_second)])
	_check("back/replay contention: one transition, park lands, guard released",
		back_settled and guard_counts[0] == 1 and back_scene == FALLBACK_SCENE
		and Globals._routing == false,
		"changes=%d scene=%s guard=%s" % [guard_counts[0], back_scene, str(Globals._routing)])
	# No refused or duplicate request ever wrote a reward: counters, badges
	# and best time are exactly what the first save left behind, and the
	# three probes produced exactly three scene transitions between them.
	var guard_rewards_after: Dictionary = Globals.profile.duplicate(true)
	var rewards_untouched := true
	for key in ["counters", "badges", "best_time"]:
		if str(guard_rewards_before.get(key)) != str(guard_rewards_after.get(key)):
			rewards_untouched = false
	_check("same-frame routing contention never writes an extra reward",
		rewards_untouched and guard_total == 3,
		"before=%s after=%s total_changes=%d" % [str(guard_rewards_before),
			str(guard_rewards_after), guard_total])
	get_tree().scene_changed.disconnect(_count_guard_change)

	# --- Debug boot matrix probe (R0-B2) -----------------------------------
	# The debug-arg compatibility table, verified row by row against the
	# pure resolver the hub boots through. No scene changes here: the
	# resolver is a function of the argument list, so every row can be
	# checked in-process. The structural guarantees (no profile write,
	# one-shot, routing untouched) are pinned against the hub source.
	for arg in ["--capture=", "--phase=noon", "--daytime=0.5", "--alert=ranger",
			"--acorns=3", "--player=1", "--freeze", "--conecheck", "--show-title"]:
		_check("debug arg %s implies a park boot" % arg,
			HubScript.resolve_boot_zone(PackedStringArray([arg])) == "park")
	_check("a bare --capture= alone debug-boots the park",
		HubScript.resolve_boot_zone(PackedStringArray(["--capture="])) == "park")
	_check("an exact --zone=park opts in to the debug boot",
		HubScript.resolve_boot_zone(PackedStringArray(["--zone=park"])) == "park")
	_check("an exact --zone=hub always boots the hub",
		HubScript.resolve_boot_zone(PackedStringArray(["--zone=hub"])) == "hub")
	_check("--zone=hub wins even alongside a bare --capture= (both orders)",
		HubScript.resolve_boot_zone(PackedStringArray(["--zone=hub", "--capture="])) == "hub"
		and HubScript.resolve_boot_zone(PackedStringArray(["--capture=", "--zone=hub"])) == "hub")
	_check("--zone=hub wins even alongside other park args",
		HubScript.resolve_boot_zone(PackedStringArray(["--zone=hub", "--freeze"])) == "hub")
	# Unknown ids warn (push_warning) and fall back to the normal entry -
	# never a crash, never a silent park boot, even with park flags present.
	var unknown := HubScript.resolve_boot_zone(PackedStringArray(["--zone=nowhere"]))
	_check("an unknown --zone= id falls back to the normal entry (hub)",
		unknown == "" or unknown == "hub", "resolved=%s" % unknown)
	_check("an unknown --zone= id cannot smuggle in a park boot",
		HubScript.resolve_boot_zone(PackedStringArray(["--zone=nowhere", "--capture="])) != "park")
	_check("no debug args leave the normal hub entry",
		HubScript.resolve_boot_zone(PackedStringArray([])) == "")
	# Structural pins on the bypass itself: the swap goes straight to the
	# scene file, so request_zone (and its save) is never on this path, and
	# the routing guard is not referenced anywhere in the hub.
	var hub_src := FileAccess.get_file_as_string("res://scripts/hub.gd")
	var boot_fn := hub_src.substr(hub_src.find("func _boot_park()"))
	# Cut at the first doc comment or next function, so the pinned body is
	# only _boot_park's own lines.
	var cut := boot_fn.length()
	for marker in ["\n## ", "\nfunc "]:
		var at := boot_fn.find(marker, 1)
		if at != -1:
			cut = mini(cut, at)
	boot_fn = boot_fn.substr(0, cut)
	_check("the debug bypass swaps scenes directly and never writes the profile",
		boot_fn.contains("change_scene_to_file") and not boot_fn.contains("request_zone")
		and not boot_fn.contains("SaveStore") and not boot_fn.contains("save")
		and not boot_fn.contains("profile"),
		"body=%s" % boot_fn.strip_edges())
	_check("the debug bypass never touches the routing guard",
		not hub_src.contains("_routing"))
	_check("the debug bypass is scheduled exactly once per launch",
		hub_src.count("call_deferred(\"_boot_park\")") == 1)

	for i in 5:
		await get_tree().process_frame
	var game = get_tree().current_scene
	while game == null or not game.has_method("is_in_bush"):
		await get_tree().process_frame
		game = get_tree().current_scene

	var player = get_tree().get_first_node_in_group("player")
	_check("player spawned", player != null)
	# R0-E1: capture the ids the park actually spawned, straight off the live
	# acorn nodes before any pickup can collect them. The journal probe later
	# compares these against the projection instead of any source text.
	var spawned_slot_ids: Array = []
	for acorn in get_tree().get_nodes_in_group("acorns"):
		if acorn.has_meta("slot"):
			spawned_slot_ids.append(int(acorn.get_meta("slot")))
	# Presence, not behaviour: the headless display server accepts the call and
	# still reports the screen as not kept on, so this can only be proven on a
	# device. The pin guards against the line being dropped in a refactor.
	# Flat lighting is the tell that separates a drawn park from a sunlit one.
	var warm_c: Color = SunGrade.tint(0.0, 0.0)
	var cool_c: Color = SunGrade.tint(1.0, 1.0)
	var mid_c: Color = SunGrade.tint(0.5, 0.5)
	_check("the park is lit from one side, not evenly",
		warm_c.r > warm_c.b + 0.03 and cool_c.b > cool_c.r + 0.05,
		"warm=%s cool=%s" % [warm_c, cool_c])
	# Shade must never become mud, and the middle of the park stays bright.
	var darkest: float = minf(minf(warm_c.r, minf(warm_c.g, warm_c.b)),
		minf(cool_c.r, minf(cool_c.g, cool_c.b)))
	# The open middle of the park is the brightest part - only the corners are
	# vignetted - and warmth must fall off steadily from the lit corner to the
	# shaded one. A constant or inverted tint fails this; the FLOOR clamp means
	# "never crushes" is a guarantee of the function, not something a test can catch.
	var drift := true
	var prev_warm := 9.0
	for i in 5:
		var s := float(i) / 4.0
		var c: Color = SunGrade.tint(s, s)
		var warmth := c.r - c.b
		if warmth >= prev_warm:
			drift = false
		prev_warm = warmth
	# The grade must tint, never dim: an un-normalised lerp quietly multiplies the
	# whole park by about 0.95, which is the opposite of sunlight.
	var bright_mid: float = maxf(mid_c.r, maxf(mid_c.g, mid_c.b))
	_check("the sun grade tints the park without dimming it", bright_mid >= 0.999,
		"brightest=%.3f at centre" % bright_mid)
	_check("warmth falls off steadily across the park", drift,
		"warm=%s cool=%s" % [warm_c, cool_c])
	# Cody: protecting layer 10 only protects today's HUD. Anything a future
	# canvas layer puts below the grade would be silently multiplied, so require
	# the grade to be the lowest canvas layer in the scene, whatever else exists.
	var sun := game.get_node_or_null("SunGrade")
	var above := 9999
	var others := 0
	for child in game.find_children("", "CanvasLayer", true, false):
		if child != sun:
			others += 1
			above = mini(above, (child as CanvasLayer).layer)
	_check("the sun grade is the lowest layer, so no interface is ever tinted",
		sun != null and others >= 2 and above > (sun as CanvasLayer).layer,
		"sun=%s next=%d layers=%d" % ["none" if sun == null else str((sun as CanvasLayer).layer), above, others])

	# Planie: the dirt track read as a ribbon because its edge ran unbroken.
	# The fringe must exist, stay near the edge, vary in size, and repeat exactly.
	var fr_a: Array[Vector3] = game.path_fringe(game.path_geometry())
	var fr_b: Array[Vector3] = game.path_fringe(game.path_geometry())
	var radii := {}
	var sides_up := 0
	var sides_down := 0
	var near_edge := true
	for f in fr_a:
		radii[snappedf(absf(f.z), 0.25)] = true
		if f.z > 0.0:
			sides_up += 1
		else:
			sides_down += 1
		if absf(f.z) < 3.0 or absf(f.z) > 9.0:
			near_edge = false
	_check("the trail edge is bitten by grass, not ruled",
		fr_a.size() >= 25 and fr_a == fr_b and radii.size() >= 4
		and sides_up >= 5 and sides_down >= 5 and near_edge,
		"tufts=%d radii=%d up=%d down=%d near_edge=%s repeat=%s" % [
			fr_a.size(), radii.size(), sides_up, sides_down, near_edge, fr_a == fr_b])
	# Same 600 px of path: straight versus one hard corner. Any difference in
	# count can only come from the curvature rule, so this proves it is live.
	var straight := PackedVector2Array([Vector2(0, 0), Vector2(600, 0)])
	var corner := PackedVector2Array([Vector2(0, 0), Vector2(300, 0), Vector2(300, 300)])
	var n_straight: int = game.path_fringe(straight).size()
	var n_corner: int = game.path_fringe(corner).size()
	_check("a tight turn carries a thinner fringe than a straight run",
		n_corner < n_straight, "straight=%d corner=%d" % [n_straight, n_corner])
	_check("the fringe stays sparse enough for a bend",
		fr_a.size() <= 100, "tufts=%d" % fr_a.size())

	# The park must not read as a diorama: butterflies keep it alive, and they
	# must stay below every element the player has to see or touch.
	var ambient := game.get_node_or_null("Ambient")
	var motes: Array = ambient.get_children() if ambient != null else []
	_check("the park has butterflies", ambient != null and motes.size() >= 3,
		"layer=%s motes=%d" % ["none" if ambient == null else "ok", motes.size()])
	var acorn_top: float = float(_z_index_of("res://scripts/acorn.gd"))
	_check("butterflies never draw over the player or a pickup",
		ambient != null and ambient.z_index < player.z_index and ambient.z_index < acorn_top,
		"ambient=%s player=%s acorn=%s" % [
			"none" if ambient == null else str(ambient.z_index),
			str(player.z_index), str(acorn_top)])
	var flew := 0
	var inside := true
	var mote_start: Array[Vector2] = []
	for m in motes:
		mote_start.append((m as Sprite2D).position)
	for i in 40:
		await get_tree().process_frame
	for i in motes.size():
		var spr := motes[i] as Sprite2D
		if spr.position.distance_to(mote_start[i]) > 0.5:
			flew += 1
		if not Ambient.FLIT.grow(1.0).has_point(spr.position):
			inside = false
	# Zero butterflies would pass a bare "all of them moved" loop, so demand a
	# layer with something in it.
	# A stalled frame is what breaks naive drift code: with a five-second delta,
	# one step is hundreds of pixels and only the clamp keeps the park tidy.
	var stall_spr := motes[0] as Sprite2D
	var stall_keep: Vector2 = stall_spr.position
	stall_spr.position = Ambient.FLIT.end + Vector2(200, 200)
	ambient._process(5.0)
	var held: bool = Ambient.FLIT.grow(-Ambient.MARGIN + 1.0).has_point(stall_spr.position)
	stall_spr.position = stall_keep
	_check("a long stall cannot fling a butterfly out of the park", held,
		"probe=%s" % str(stall_spr.position))

	_check("butterflies drift and stay inside the park",
		motes.size() >= 3 and flew == motes.size() and inside,
		"flew=%d/%d inside=%s" % [flew, motes.size(), inside])

	_check("the screen is held awake while playing",
		FileAccess.get_file_as_string("res://scripts/game.gd").contains("screen_set_keep_on(true)"))
	var guards = get_tree().get_nodes_in_group("guards")
	_check("two guards present", guards.size() == 2, "found %d" % guards.size())

	var acorns = get_tree().get_nodes_in_group("acorns")
	_check("six acorns placed", acorns.size() == 6, "found %d" % acorns.size())

	# --- V2 park polish: contract probes --------------------------------
	# Negatives against regressions. Each fails if a later change lets the
	# draw drift from the logic, moves a pickup, or shimmers the park between
	# identical frames, locking in the visible contracts the V2 pass relies on.

	# #2 Cone - the drawn wedge must never imply detection outside the logical
	# FOV. drawn_half_angle() is the analytic detection half-angle, so it has
	# to equal FOV scaled by the same sneak factor _can_see() applies.
	var cone_probe := guards[0] as ParkGuard
	var logical_half := ParkGuard.FOV * (0.75 if player.sneak else 1.0) * 0.5
	_check("cone draw envelope matches the logical detection arc",
		is_equal_approx(cone_probe.drawn_half_angle(), logical_half),
		"drawn=%.4f logical=%.4f sneak=%s" % [
			cone_probe.drawn_half_angle(), logical_half, str(player.sneak)])

	# #7 Acorn - the warm halo is additive art; the pickup under it must not
	# move. The collision radius is the contract the halo has to preserve.
	var acorn_radius_ok := true
	for a in acorns:
		var shape: CollisionShape2D = null
		for c in a.get_children():
			if c is CollisionShape2D:
				shape = c
		if shape == null or not (shape.shape is CircleShape2D) \
				or not is_equal_approx((shape.shape as CircleShape2D).radius, 26.0):
			acorn_radius_ok = false
	_check("acorn pickup radius is pinned at 26 px", acorn_radius_ok,
		"halo must never move the pickup")

	# #6 Foliage - cover silhouettes are a pure function of position, so two
	# identical frames pick the same tree. An RNG here would shimmer. (Count
	# 3 mirrors TREE_VARIANTS.size(); the contract is the purity, not the N.)
	var foliage_samples: Array[Vector2] = [
		Vector2(120, 240), Vector2(560, 720), Vector2(980, 380),
		Vector2(1420, 1120), Vector2(1880, 1360)]
	var foliage_ok := true
	for p in foliage_samples:
		var tv_a = game._tree_variant(p, 3)
		var tv_b = game._tree_variant(p, 3)
		if tv_a != tv_b or tv_a < 0 or tv_a >= 3:
			foliage_ok = false
	_check("tree silhouettes are deterministic from position", foliage_ok,
		"stable cover across identical frames")

	# #4 Depth - props draw nearest-last by foot depth (sort_y ascending), so
	# a bench in front occludes one behind. A stable order is the contract.
	var depth_ok := true
	var prev_depth := -1.0
	for d in game._props:
		var sy := float(d["sort_y"])
		if sy < prev_depth:
			depth_ok = false
		prev_depth = sy
	_check("props draw in stable foot-depth order", depth_ok,
		"sort_y ascending; nearer props occlude farther ones")

	# #4b Actor/bench depth - the review rejected sorted prop metadata as proof.
	# The bench must leave the base canvas and repaint in the foreground pass
	# exactly when Maxun's feet are behind its foot line, with a deterministic
	# tie, and the pass has to live between the player and the canopy.
	var bench_props: Array = []
	for d in game._props:
		if String(d["name"]) == "bench":
			bench_props.append(d)
	_check("two benches carry actor-depth metadata", bench_props.size() == 2,
		"benches=%d" % bench_props.size())
	var bench_a: Dictionary = bench_props[0]
	var bench_y := float(bench_a["sort_y"])
	var bench_x := (bench_a["pos"] as Vector2).x
	var feet_off: float = PlayerMeta.FEET_OFFSET
	_check("bench depth rule: a nearer foot line occludes a farther actor",
		BenchFront.in_front(bench_y, bench_y - 40.0) and not BenchFront.in_front(bench_y, bench_y + 40.0),
		"strict bench_y > foot_y")
	_check("bench depth tie is deterministic and keeps the actor on top",
		not BenchFront.in_front(bench_y, bench_y),
		"equal foot lines are not foreground")
	var bench_saved: Vector2 = game.player.global_position
	game.player.global_position = Vector2(bench_x, bench_y - feet_off - 40.0)
	game.sync_bench_layer()
	_check("player behind the bench puts the bench in the foreground pass",
		game._bench_layer.is_foreground(bench_y) and game._bench_layer.foreground_count() == 2,
		"bench_a=%s count=%d" % [str(game._bench_layer.is_foreground(bench_y)),
			game._bench_layer.foreground_count()])
	var redraws_behind: int = game.bench_base_redraws
	game.player.global_position = Vector2(bench_x, bench_y - feet_off + 40.0)
	game.sync_bench_layer()
	_check("player in front of the bench leaves it in the base pass",
		not game._bench_layer.is_foreground(bench_y) and game._bench_layer.foreground_count() == 0,
		"count=%d" % game._bench_layer.foreground_count())
	_check("crossing behind->front invalidates the cached base canvas exactly once",
		game.bench_base_redraws == redraws_behind + 1,
		"redraws=%d expected=%d" % [game.bench_base_redraws, redraws_behind + 1])
	var redraws_front: int = game.bench_base_redraws
	game.player.global_position = Vector2(bench_x, bench_y - feet_off - 40.0)
	game.sync_bench_layer()
	_check("crossing front->behind restores the foreground pass and invalidates the base canvas",
		game._bench_layer.is_foreground(bench_y) and game.bench_base_redraws == redraws_front + 1,
		"foreground=%s redraws=%d expected=%d" % [str(game._bench_layer.is_foreground(bench_y)),
			game.bench_base_redraws, redraws_front + 1])
	var redraws_reset: int = game.bench_base_redraws
	game.player.global_position = Vector2(bench_x, bench_y - feet_off)
	game.sync_bench_layer()
	_check("exact foot tie keeps the player in front of the bench",
		not game._bench_layer.is_foreground(bench_y),
		"count=%d (the farther bench may still be foreground)" % game._bench_layer.foreground_count())
	_check("crossing behind->tie invalidates the base canvas",
		game.bench_base_redraws == redraws_reset + 1,
		"redraws=%d expected=%d" % [game.bench_base_redraws, redraws_reset + 1])
	var redraws_tie: int = game.bench_base_redraws
	game.player.global_position = Vector2(bench_x, bench_y - feet_off + 10.0)
	game.sync_bench_layer()
	_check("moving within one side of the foot line does not repaint the park",
		game.bench_base_redraws == redraws_tie,
		"redraws=%d expected=%d" % [game.bench_base_redraws, redraws_tie])
	_check("bench foreground layer sits between the player and the canopy",
		game._bench_layer.z_index > game.player.z_index
			and game._canopy != null and game._bench_layer.z_index < game._canopy.z_index,
		"player=%d bench=%d canopy=%d" % [game.player.z_index, game._bench_layer.z_index,
			0 if game._canopy == null else game._canopy.z_index])
	game.player.global_position = bench_saved
	game.sync_bench_layer()

	# #1 Ground cover - the tile-aligned read came from fixed-size repetition on
	# a 64 px grid, not from the stamp art. The scatter is now density-driven,
	# two-tier and off-grid; pin the contract so a future tweak cannot quietly
	# re-tile the lawn or shimmer between builds.
	game._make_ground_detail()
	var gt_scatter_a: Array = game._grass_tiles.duplicate(true)
	game._make_ground_detail()
	var gt_scatter_b: Array = game._grass_tiles.duplicate(true)
	var gt_tiles: Array = game._grass_tiles
	_check("grass scatter is density-driven, not a fixed stamp count",
		gt_tiles.size() > 40, "stamps=%d" % gt_tiles.size())
	var gt_tiers_ok := true
	var gt_big := 0
	for gt_t in gt_scatter_a:
		var gt_s: float = gt_t["size"]
		if gt_s >= 1.9:
			gt_big += 1
			if gt_s > 2.8:
				gt_tiers_ok = false
		elif gt_s < 0.7 or gt_s > 1.7:
			gt_tiers_ok = false
	_check("grass scatter carries two size tiers that break the 64 px rhythm",
		gt_tiers_ok and gt_big >= 1, "big tier stamps=%d" % gt_big)
	var gt_soft_ok := true
	var gt_soft_why := ""
	for gt_path in ["res://assets/pilot/environment/grass_02_soft.png",
			"res://assets/pilot/environment/grass_03_soft.png"]:
		var gt_f := FileAccess.open(gt_path, FileAccess.READ)
		if gt_f == null:
			gt_soft_ok = false
			gt_soft_why = "missing %s" % gt_path
			break
		var gt_img := Image.new()
		if gt_img.load_png_from_buffer(gt_f.get_buffer(gt_f.get_length())) != OK:
			gt_soft_ok = false
			gt_soft_why = "undecodable %s" % gt_path
			break
		var gt_w := gt_img.get_width()
		var gt_h := gt_img.get_height()
		for gt_i in range(gt_w):
			if gt_img.get_pixel(gt_i, 0).a > 16.0 / 255.0:
				gt_soft_ok = false
				gt_soft_why = "hard top edge on %s" % gt_path
			if gt_img.get_pixel(gt_i, gt_h - 1).a > 16.0 / 255.0:
				gt_soft_ok = false
				gt_soft_why = "hard bottom edge on %s" % gt_path
		for gt_j in range(gt_h):
			if gt_img.get_pixel(0, gt_j).a > 16.0 / 255.0:
				gt_soft_ok = false
				gt_soft_why = "hard left edge on %s" % gt_path
			if gt_img.get_pixel(gt_w - 1, gt_j).a > 16.0 / 255.0:
				gt_soft_ok = false
				gt_soft_why = "hard right edge on %s" % gt_path
	_check("grass stamps are feathered at the edges, no outlines",
		gt_soft_ok, gt_soft_why)
	_check("grass scatter is deterministic across identical builds",
		gt_scatter_a == gt_scatter_b, "seed 7719; no shimmer between builds")

	# Walkability first: no teleports. If a fence, hedge or invisible collider
	# seals an acorn off, a thumb can never reach it and the run is unwinnable.
	Globals.phase = "collect"
	player.invuln = 999.0
	# Guards and the detection loop are held still for this leg: being caught
	# halfway would freeze the player and turn a walkability result into a
	# stealth result. Detection has its own checks further down.
	var held_guards := get_tree().get_nodes_in_group("guards")
	for g in held_guards:
		g.set_physics_process(false)
		g.set_process(false)
	game.set_process(false)
	var scale_before := Engine.time_scale
	Engine.time_scale = 4.0
	# A pickup mid-walk would free the node being steered at; reachability is
	# what this leg measures, not collection (the reload below restores them).
	for a in acorns:
		a.monitoring = false
	var reached := 0
	var unreachable: Array[String] = []
	for a in acorns:
		var at: Vector2 = a.global_position
		if await _walk_near(player, at, 900):
			reached += 1
		else:
			unreachable.append(str(at.round()))
	Engine.time_scale = scale_before
	game.set_process(true)
	for g in held_guards:
		g.set_physics_process(true)
		g.set_process(true)
	Globals.alert = 0.0
	Globals.touch_move = Vector2.ZERO
	player.global_position = game.SPAWN
	player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	_check("every acorn is reachable on foot", reached == acorns.size(),
		"reached=%d/%d unreachable=%s" % [reached, acorns.size(), str(unreachable)])
	_check("the gate is reachable on foot", await _walk_near(player, game.GATE_POS, 900), "from=%s" % str(player.global_position.round()))

	# Reachable is not the same as finishable: walk the whole park again with a
	# full bag and require the run to actually end at the gate.
	player.global_position = game.SPAWN
	player.velocity = Vector2.ZERO
	Globals.acorns = 6
	Globals.phase = "collect"
	var walked_win := await _walk_near(player, game.GATE_POS, 900, 18.0,
		func() -> bool: return Globals.phase == "won")
	_check("walking to the gate with six acorns ends the run",
		walked_win and Globals.phase == "won",
		"phase=%s at=%s" % [Globals.phase, str(player.global_position.round())])

	# The walk picked acorns up on the way past, so the rest of the suite starts
	# from a freshly loaded park. This also proves the scene boots twice.
	game.reset_run_state()
	# R0-E1: the reload destroys this park while the walk may have left the
	# escape, caught or alert cues still playing; stop them first so no
	# playback is freed underneath the audio server (the shutdown leak).
	game._sfx.stop_all()
	get_tree().reload_current_scene()
	for i in 4:
		await get_tree().process_frame
	game = get_tree().current_scene
	while game == null or not game.has_method("is_in_bush"):
		await get_tree().process_frame
		game = get_tree().current_scene
	player = get_tree().get_first_node_in_group("player")
	acorns = get_tree().get_nodes_in_group("acorns")
	guards = get_tree().get_nodes_in_group("guards")
	if player != null:
		player.invuln = 0.0
	Globals.phase = "collect"

	# Bush cover is real: acorn #1 sits inside a bush.
	_check("bush cover active", game.is_in_bush(acorns[0].global_position))
	_check("open ground is not cover", not game.is_in_bush(Vector2(720, 1160)))

	# R0-C: back in a live park leaves for the hub through the router; only
	# the legacy UNSTARTED title overlay (dev-only --show-title) still quits.
	# This replaces the old check, which expected mid-run back to return to
	# the card: the card is a dev-only relic now, so a live park returns
	# "hub" and only an unstarted card quits. The suite has no card of its
	# own, so build one: no card is "hub", an unstarted card is "quit", and
	# a started card is "hub" again.
	var back_no_card: String = game.back_action()
	var title_script := load("res://scripts/title_screen.gd")
	var card = title_script.new()
	add_child(card)
	var back_on_card: String = game.back_action()
	card._start()
	var back_midrun: String = game.back_action()
	_check("back in a live park returns to the hub; the legacy unstarted overlay quits",
		back_no_card == "hub" and back_on_card == "quit" and back_midrun == "hub",
		"none=%s card=%s midrun=%s" % [back_no_card, back_on_card, back_midrun])
	card.queue_free()
	# Source-level on purpose: actually pressing Esc would quit or reload the
	# scene in the middle of the suite, so the decision above is behavioural and
	# the wiring it feeds is asserted here.
	var back_src := FileAccess.get_file_as_string("res://scripts/game.gd")
	_check("back is wired to the key and the Android button",
		back_src.contains("is_action_pressed(\"ui_cancel\")") and back_src.contains("NOTIFICATION_WM_GO_BACK_REQUEST"),
		"key=%s android=%s" % [back_src.contains("ui_cancel"), back_src.contains("GO_BACK_REQUEST")])
	# R0-C: all three back inputs share ONE handler that routes home; inside
	# that handler the park is never reloaded and run state is never cleared -
	# a refused route keeps every bit of state, and the next park _ready()
	# runs Globals.reset() for a fresh attempt.
	var handler_at := back_src.find("func _handle_back()")
	var button_at := back_src.find("func _on_back_to_hub_pressed()")
	var handler_src := ""
	if handler_at >= 0 and button_at > handler_at:
		handler_src = back_src.substr(handler_at, button_at - handler_at)
	_check("button, Esc and Android back share one hub-return handler",
		back_src.contains("_back_button.pressed.connect(_on_back_to_hub_pressed)")
		and back_src.contains("func _on_back_to_hub_pressed()")
		and back_src.count("_handle_back()") == 4
		and handler_src.contains("Globals.request_zone(\"hub\")")
		and not handler_src.contains("reload_current_scene")
		and not handler_src.contains("reset_run_state")
		and not back_src.contains("reload_current_scene"),
		"handler=%s count=%d reload=%s reset_in_handler=%s" % [
			back_src.contains("_on_back_to_hub_pressed"), back_src.count("_handle_back()"),
			back_src.contains("reload_current_scene"), handler_src.contains("reset_run_state")])

	# A fresh run must not inherit the last one's acorns or message.
	Globals.acorns = 4
	Globals.alert = 0.8
	Globals.message = "leftover"
	game.reset_run_state()
	_check("a fresh run starts from zero",
		Globals.acorns == 0 and Globals.alert == 0.0 and Globals.message == "",
		"acorns=%d alert=%.2f msg=%s" % [Globals.acorns, Globals.alert, Globals.message])
	Globals.phase = "collect"

	# The gate has to refuse an early visit. Without this pin, deleting the acorn
	# check makes the run winnable in five seconds and every other check still
	# passes, because they all collect first.
	Globals.acorns = 0
	Globals.phase = "collect"
	player.invuln = 999.0
	player.global_position = game.GATE_POS
	for i in 8:
		await get_tree().physics_frame
	_check("a shut gate refuses to end the run", Globals.phase != "won", "phase=%s" % Globals.phase)
	player.global_position = Vector2(720, 1160)
	await get_tree().physics_frame

	# A pickup must count exactly once and pop before it disappears. The old
	# code freed the node inside the handler, so a double body_entered could
	# double count and the acorn blinked out with no reward beat at all.
	var probe: AcornPickup = acorns[0]
	var before := Globals.acorns
	probe._on_body_entered(player)
	probe._on_body_entered(player)
	# queue_free() is deferred, so "still valid" proves nothing on its own: step
	# into the tween and require the sprite to have grown. A fixed six-frame
	# window made this flaky - the pop is time-based, so frame pacing decided
	# whether it passed. Watch for the peak instead, and stop as soon as it shows.
	var peak := 0.0
	var collected := false
	var stopped := false
	for i in 90:
		await get_tree().process_frame
		if is_instance_valid(probe):
			if is_instance_valid(probe._sprite):
				peak = maxf(peak, probe._sprite.scale.x)
			collected = probe._collected
			stopped = not probe.monitoring
		if peak > 0.6:
			break
	var grew := peak > 0.6
	var popped := grew and collected and stopped
	_check("a collected acorn pops and counts once",
		Globals.acorns == before + 1 and popped,
		"acorns=%d peak=%.2f collected=%s stopped=%s" % [Globals.acorns, peak, str(collected), str(stopped)])

	# Collect every acorn by walking the body onto it.
	player.invuln = 999.0
	for acorn in acorns:
		if not is_instance_valid(acorn):
			continue
		player.global_position = acorn.global_position
		await get_tree().physics_frame
		await get_tree().physics_frame
	_check("all acorns collected", Globals.acorns == 6, "acorns=%d" % Globals.acorns)
	_check("escape phase armed", Globals.phase == "escape", "phase=%s" % Globals.phase)

	# Gate entry should win.
	player.global_position = game.GATE_POS
	for i in 8:
		await get_tree().physics_frame
	_check("gate completes the run", Globals.phase == "won", "phase=%s" % Globals.phase)
	# The win must leave a durable trace: profile written, run counted, and a
	# best time recorded. A save that only exists in memory is not a save.
	var saved_win: Dictionary = SaveStore.load_profile(Globals.profile_path)
	_check("a win writes the profile to disk",
		FileAccess.file_exists(Globals.profile_path)
		and int(saved_win.get("wins", 0)) >= 1
		and float(saved_win.get("best_time", 0.0)) > 0.0,
		"file=%s wins=%s best=%s" % [str(FileAccess.file_exists(Globals.profile_path)),
			saved_win.get("wins", "?"), saved_win.get("best_time", "?")])

	# Reset to escape, stand in a guard's sight line, and let the meter fill.
	Globals.phase = "escape"
	Globals.alert = 0.0
	player.invuln = 0.0
	var guard = guards[0]
	guard.waypoints = []
	var watch_spot := Vector2(1300, 400)
	for i in 180:
		if Globals.phase == "caught":
			break
		guard.global_position = watch_spot
		guard.facing = Vector2.RIGHT
		player.global_position = watch_spot + Vector2(120, 0)
		await get_tree().physics_frame
	_check("detection triggers caught", Globals.phase == "caught", "phase=%s" % Globals.phase)
	# The capture has to be felt as well as read: the camera takes a knock and
	# must settle back exactly, or every later frame sits a few pixels off.
	var shake_armed: bool = player._shake_left > 0.0
	for i in 30:
		await get_tree().physics_frame
	_check("a capture knocks the camera and it settles",
		shake_armed and player._shake_left == 0.0 and player.camera.offset == Vector2.ZERO,
		"armed=%s left=%.2f offset=%s" % [shake_armed, player._shake_left, str(player.camera.offset)])
	await get_tree().create_timer(1.6).timeout
	_check("player respawns at start", player.global_position.distance_to(Vector2(720, 1160)) < 8.0,
		"pos=%s" % player.global_position)
	_check("alert cleared after respawn", Globals.alert < 0.01, "alert=%f" % Globals.alert)

	# Regression: a guard that has just spotted you used to move slower than its
	# own patrol, because chase speed was multiplied by an alert that starts at
	# 0.3. Assert pursuit keeps pace at the lowest alert that chases.
	Globals.phase = "playing"
	guard.global_position = watch_spot
	guard.facing = Vector2.RIGHT
	player.global_position = watch_spot + Vector2(140, 0)
	player.invuln = 0.0
	Globals.alert = 0.31
	await get_tree().physics_frame
	await get_tree().physics_frame
	var chase: float = guard.velocity.length()
	_check("guard spots the player to chase", guard.seen, "seen=%s alert=%.2f" % [guard.seen, Globals.alert])
	_check("chase beats patrol at low alert", chase > guard.PATROL_SPEED, "chase=%.1f patrol=%.1f" % [chase, guard.PATROL_SPEED])

	# Regression: the drawn cone was always full FOV while the detection check
	# narrows it to 0.75 while sneaking, so the outer edges of the wedge lied.
	guard.facing = Vector2.RIGHT
	player.global_position = watch_spot + Vector2(120, 0)
	Globals.alert = 0.0
	Globals.touch_sneak = false
	await get_tree().physics_frame
	_check("cone is honest when standing", guard._can_see(player), "should see an upright player in front")
	Globals.touch_sneak = true
	await get_tree().physics_frame
	# 30 deg off axis: inside the full 72 deg cone, outside the narrowed 54 deg.
	player.global_position = watch_spot + Vector2(cos(deg_to_rad(30)), sin(deg_to_rad(30))) * 120.0
	await get_tree().physics_frame
	_check("sneaking narrows the sight arc", not guard._can_see(player), "30 deg off axis should be hidden while crouched")
	# The drawn wedge must narrow with it, not just the check.
	_check("drawn cone matches the crouched arc", guard.drawn_half_angle() < guard.FOV * 0.5,
		"half=%.1f full=%.1f" % [guard.drawn_half_angle(), guard.FOV * 0.5])
	Globals.touch_sneak = false

	# #13 Threat - a frozen capture is what a reviewer sees, and the old freeze
	# left _last_distance at its 9999 default, so the cone filled to a fraction
	# of its real reach and the parked ranger read as harmless. Pin the fill to
	# the true player distance; patrol, spawn, AI and collision stay untouched.
	var fz_pos_keep: Vector2 = guard.global_position
	var fz_dist_keep: float = guard._last_distance
	var fz_seen_keep: bool = guard.seen
	var fz_facing_keep: Vector2 = guard.facing
	var fz_rot_keep: float = guard.rotation
	Globals.debug_freeze = true
	Globals.debug_conecheck = false
	guard._physics_process(0.016)
	var fz_expected: float = guard.global_position.distance_to(player.global_position)
	var fz_normal: float = guard._last_distance
	var fz_pinned: bool = is_equal_approx(fz_normal, fz_expected)
	Globals.debug_conecheck = true
	guard._physics_process(0.016)
	var fz_cone_pinned: bool = is_equal_approx(guard._last_distance, 150.0)
	Globals.debug_conecheck = false
	Globals.debug_freeze = false
	guard.global_position = fz_pos_keep
	guard._last_distance = fz_dist_keep
	guard.seen = fz_seen_keep
	guard.facing = fz_facing_keep
	guard.rotation = fz_rot_keep
	_check("frozen ranger cone fill tells the truth about distance",
		fz_pinned and fz_expected < 9000.0,
		"pinned=%.1f expected=%.1f; stale default would read 9999" % [fz_normal, fz_expected])
	_check("conecheck freeze pins the fill to its 150 px reference pose",
		fz_cone_pinned, "last_distance=%.1f" % guard._last_distance)

	# The HUD must keep clear of display cutouts, so it tracks a safe inset.
	var hud: Node = get_tree().get_first_node_in_group("hud")
	_check("hud tracks a safe-area inset", hud != null and hud._inset.y >= 4.0, "inset=%s" % (hud._inset if hud else "no hud"))
	# The safe area is reported in window pixels but applied in canvas units, so
	# an unscaled inset over-shifts by the device scale factor on a phone.
	if hud != null:
		_check("inset is in canvas units, not window pixels", hud._inset.x < 120.0,
			"inset=%s (should be a small pad, not device pixels)" % hud._inset)

	# Regression: the inset nudge used to derive from the widget's current
	# offset, so it compounded every frame and slid the widget off screen.
	# Sample the acorn group across many frames and demand it stay put.
	if hud != null:
		var grp: Control = hud._acorn_group
		var first := Vector2(grp.offset_left, grp.offset_top)
		for _i in 90:
			await get_tree().process_frame
		var now := Vector2(grp.offset_left, grp.offset_top)
		_check("hud widget does not drift per frame", now.distance_to(first) < 0.6,
			"first=%s now=%s" % [first, now])
		_check("hud widget stays on screen", now.y > -8.0 and now.x > -8.0,
			"offset=%s" % now)

	# #8 Detection meter - the old 8 px hairline with a 13 px label was the one
	# HUD element a child could not read at a glance. Bigger bar, darker backing,
	# and a state word that carries the meaning without relying on colour.
	if hud != null:
		var mt_consts = load("res://scripts/hud.gd")
		_check("detection meter is a readable bar, not a hairline",
			mt_consts.BAR_H >= 14.0 and mt_consts.BAR_W >= 260.0,
			"BAR_W=%.0f BAR_H=%.0f" % [mt_consts.BAR_W, mt_consts.BAR_H])
		var mt_win := hud.get_window()
		var mt_orig: Vector2i = mt_win.size
		var mt_alert_keep: float = Globals.alert
		var mt_touch_keep: bool = Globals.touch_sneak
		# Sneak flag on so no ranger can bump alert mid-measurement.
		Globals.touch_sneak = true
		var mt_bounds_ok := true
		var mt_words_ok := true
		var mt_why := ""
		for mt_size in [Vector2i(1280, 720), Vector2i(1280, 854)]:
			mt_win.size = mt_size
			await get_tree().process_frame
			await get_tree().process_frame
			var mt_view: Vector2 = hud.get_viewport().get_visible_rect().size
			for mt_alert in [0.0, 0.15, 0.4, 0.8]:
				Globals.alert = mt_alert
				hud._process(0.016)
				var mt_pill: Rect2 = hud._alert_pill.get_global_rect()
				var mt_off_x: bool = mt_pill.position.x < 0.0 or mt_pill.end.x > mt_view.x
				var mt_off_y: bool = mt_pill.position.y < 0.0 or mt_pill.end.y > mt_view.y
				if mt_off_x or mt_off_y:
					mt_bounds_ok = false
					mt_why += "pill out of bounds at %s alert %.2f; " % [mt_size, mt_alert]
				if mt_pill.intersects(hud._acorn_group.get_global_rect()):
					mt_bounds_ok = false
					mt_why += "pill overlaps acorn group at %s alert %.2f; " % [mt_size, mt_alert]
				if mt_pill.intersects(hud._clock_icon.get_global_rect()):
					mt_bounds_ok = false
					mt_why += "pill overlaps clock at %s alert %.2f; " % [mt_size, mt_alert]
				var mt_expect := ""
				if mt_alert > 0.66:
					mt_expect = "SPOTTED"
				elif mt_alert > 0.30:
					mt_expect = "SEEN"
				elif mt_alert > 0.05:
					mt_expect = "WARY"
				var mt_label = hud._alert_label
				var mt_text := str(mt_label.text)
				var mt_shown: bool = mt_alert > 0.055 and bool(mt_label.visible)
				var mt_word_bad: bool = mt_shown != (mt_expect != "")
				if mt_expect != "" and not mt_word_bad:
					mt_word_bad = mt_text != mt_expect
				if mt_word_bad:
					mt_words_ok = false
					mt_why += "state '%s' expected at %.2f, got '%s' visible=%s; " % [mt_expect, mt_alert, mt_text, mt_shown]
		mt_win.size = mt_orig
		Globals.alert = mt_alert_keep
		Globals.touch_sneak = mt_touch_keep
		await get_tree().process_frame
		_check("detection meter stays inside the safe view at both park sizes",
			mt_bounds_ok, mt_why)
		_check("detection meter names its state independently of colour",
			mt_words_ok, mt_why)

	# Guard the production draw block, not a copy of its old corner solver.
	var source := FileAccess.get_file_as_string("res://scripts/game.gd")
	var start := source.find("# Dirt path from spawn toward the gate.")
	var end := source.find("# Walls / fences.", maxi(start, 0))
	var markers_valid := start >= 0 and end > start
	_check("path source markers exist", markers_valid)
	if markers_valid:
		var block := source.substr(start, end - start)
		_check("path renderer has no circle overlays", not block.contains("draw_circle("))
	var spine: PackedVector2Array = game.path_spine()
	var smooth: PackedVector2Array = game.path_geometry()
	_check("production smoothing preserves endpoints", smooth[0] == spine[0] and smooth[-1] == spine[-1])

	var max_turn := 0.0
	var max_gap := 0.0
	for i in range(1, smooth.size()):
		max_gap = maxf(max_gap, smooth[i].distance_to(smooth[i - 1]))
		if i < smooth.size() - 1:
			max_turn = maxf(max_turn, absf((smooth[i] - smooth[i - 1]).angle_to(smooth[i + 1] - smooth[i])))
	_check("production path segments stay connected", max_gap < 48.0, "max gap=%f" % max_gap)
	_check("production path bends stay smooth", max_turn < deg_to_rad(5.0), "max degrees=%f" % rad_to_deg(max_turn))

	# The clearing has to stay a clearing: two nested sward layers, both wider
	# than the 280x140 soil patch they sit under, and the outer one larger than
	# the inner. If the mown area ever shrinks inside the wear, the furniture is
	# standing in a bald patch instead of on a maintained lawn.
	var clearing: Array = game.picnic_clearing()
	var c0: Vector2 = clearing[0]["size"]
	var c1: Vector2 = clearing[1]["size"]
	_check("picnic clearing stays a mown clearing",
		clearing.size() == 2 and c0.x > c1.x and c1.x > 300.0 and c1.y > 180.0,
		"layers=%d outer=%s inner=%s" % [clearing.size(), str(c0), str(c1)])
	var patch: ArrayMesh = game.picnic_patch_mesh()
	_check("picnic patch reuses cached mesh", patch == game.picnic_patch_mesh())
	var arrays: Array = patch.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var bounded := verts.size() == 65
	var feather_bad := -1
	var feather_got := -1.0
	for i in verts.size():
		# 140 keeps the wear clear of the fence run at x=1500-1536; the basket
		# sits on the far side of it and must not stand on bare dirt.
		bounded = bounded and absf(verts[i].x) <= 140.01 and absf(verts[i].y) <= 70.01
		# Vertex colours are packed to 8 bits, so 0.26 comes back as 66/255
		# (0.2588). Compare within a quantisation step, not exactly — the old
		# 0.20 only passed because it happens to land on 51/255.
		var want_a := 0.26 if i < 33 else 0.0
		if feather_bad < 0 and absf(colors[i].a - want_a) > 0.005:
			feather_bad = i
			feather_got = colors[i].a
	_check("picnic patch stays inside planned footprint", bounded)
	_check("picnic patch fades to transparent perimeter", feather_bad < 0,
		"first bad vertex i=%d alpha=%f" % [feather_bad, feather_got])

	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var topology_ok := idx.size() == 288
	for i in range(32):
		var a := 1 + i
		var b := 1 + (i + 1) % 32
		var expected := PackedInt32Array([0, a, b, a, a + 32, b + 32, a, b + 32, b])
		for j in range(9):
			var k := i * 9 + j
			topology_ok = topology_ok and k < idx.size() and idx[k] == expected[j]
	_check("picnic mesh covers fan and feather band", topology_ok)
	var foot := Rect2(game.PICNIC_PATCH_POS - Vector2(128, 55), Vector2(256, 110))
	_check("picnic patch stays east of basket fence", foot.position.x > 1536.0)
	_check("cooler shadow touches opaque base", game.prop_shadow_offset("cooler", Vector2(32, 59), 0.9).is_equal_approx(Vector2(2, -2.7)))
	_check("basket shadow touches opaque base", game.prop_shadow_offset("basket", Vector2(32, 60), 0.9).is_equal_approx(Vector2(2, -1.8)))
	_check("radio shadow sits on its opaque base", game.prop_shadow_offset("radio", Vector2(32, 57), 0.5).is_equal_approx(Vector2(2, -1.5)))

	var shadow_image: Image = Art.tex("characters/contact_shadow.png").get_image()
	var peak_alpha := 0.0
	for y in shadow_image.get_height():
		for x in shadow_image.get_width():
			peak_alpha = maxf(peak_alpha, shadow_image.get_pixel(x, y).a)
	var opacity: Vector2 = game.furniture_shadow_opacity()
	var composite := 1.0 - (1.0 - opacity.x) * pow(1.0 - peak_alpha * 0.72 * opacity.y, 2) * (1.0 - peak_alpha * 0.70 * opacity.y)
	_check("furniture shadow retains soft visible contact", composite >= 0.30 and composite <= 0.50)

	for furniture_name in ["picnic_table", "bench"]:
		var anchor := Vector2(96, 110) if furniture_name == "picnic_table" else Vector2(64, 93)
		var tex: Texture2D = Art.tex("environment/%s.png" % furniture_name)
		var image := tex.get_image()
		var centre: Vector2 = anchor + game.prop_shadow_offset(furniture_name, anchor, 1.0)
		var core: PackedVector2Array = game.furniture_shadow_core(tex.get_width() * 0.72, tex.get_height() * 0.22)
		var left_contact := false
		var right_contact := false
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				if image.get_pixel(x, y).a >= 0.5 and Geometry2D.is_point_in_polygon(Vector2(x, y) - centre, core):
					left_contact = left_contact or x < anchor.x
					right_contact = right_contact or x > anchor.x
		_check("%s shadow overlaps feet on both sides" % furniture_name, left_contact and right_contact)

	var saved_phase: String = Globals.phase
	var saved_message: String = Globals.message
	Globals.acorns = 5
	game._on_acorn_collected(null)
	var escape_message: String = Globals.message
	for phase in ["won", "caught", "escape"]:
		Globals.phase = phase
		Globals.message = escape_message if phase == "escape" else ""
		hud._process(0.0)
		await get_tree().process_frame
		var label: Label = hud._message
		var panel: Panel = hud._message_panel
		var inner := Rect2(Vector2(48, 30), panel.size - Vector2(96, 60))
		_check("%s message respects panel padding" % phase, inner.encloses(label.get_rect()))
		_check("%s message text fits label" % phase, label.get_minimum_size().x <= inner.size.x and label.get_minimum_size().y <= inner.size.y)
		# The panel splits outcome from instruction: one line each, never both in
		# the headline, or the type hierarchy collapses again.
		_check("%s headline holds only the outcome" % phase, not label.text.contains("\n"), "text=%s" % label.text)
		_check("%s card labels drop the world outline" % phase, label.get_theme_constant("outline_size") == 0 and hud._message_body.get_theme_constant("outline_size") == 0)
		if phase == "escape":
			_check("escape detail drops to the body", hud._message_body.visible and hud._message_body.text != "", hud._message_body.text)
		var body: Label = hud._message_body
		_check("%s body respects panel padding" % phase, inner.encloses(body.get_rect()))
		_check("%s body text fits label" % phase, body.get_minimum_size().x <= inner.size.x and body.get_minimum_size().y <= inner.size.y)
	Globals.phase = saved_phase
	Globals.message = saved_message

	# Capture hook: --phase=caught/escape must still hold after frames run.
	# Park the hero away from the gate with an empty bag first: with six acorns
	# in hand at the gate the game legitimately flips to escape, and an override
	# that loses to that is the override's bug, not the world's.
	var saved_bag := Globals.acorns
	Globals.acorns = 0
	player.global_position = Vector2(720, 1160)
	game.apply_phase_state("caught")
	# 60 headless frames is roughly the caught window itself, so the old check was
	# racing the respawn rather than testing the override. Give it capture-length
	# headroom: what is under test is whether anything else flips the phase.
	game._caught_timer = 30.0
	for i in 60:
		await get_tree().process_frame
	_check("phase override caught holds", Globals.phase == "caught", "phase=%s" % Globals.phase)
	Globals.acorns = saved_bag
	# A capture run renders slowly, so the caught timer must not run down before
	# the screenshot lands, or the SPOTTED panel is never in frame.
	game._capture_mode = true
	game._caught_timer = 0.05
	game._tick_caught(1.0)
	_check("caught timer holds during capture", is_equal_approx(game._caught_timer, 0.05), "timer=%.3f" % game._caught_timer)
	game._capture_mode = false
	game._tick_caught(0.01)
	_check("caught timer runs during play", game._caught_timer < 0.05, "timer=%.3f" % game._caught_timer)
	game._caught_timer = 0.0
	game.apply_phase_state("escape")
	# Read the message the override just wrote, before the HUD's own clear timer
	# can age it out: the subject is the override, not the message's lifetime.
	var esc_msg := Globals.message
	for i in 60:
		await get_tree().process_frame
	_check("phase override escape holds", Globals.phase == "escape" and Globals.acorns == 6, "phase=%s acorns=%d" % [Globals.phase, Globals.acorns])
	# Each outcome owns a tone: success reads green, failure reads rust.
	_check("outcome headlines carry distinct tones", hud.ESCAPED_INK != hud.SPOTTED_INK and hud.ESCAPED_INK != hud.HEADLINE_INK)
	_check("body copy is not headline ink", hud.BODY_INK != hud.HEADLINE_INK)
	_check("phase override escape message set", esc_msg == escape_message and esc_msg != "", "message=%s" % esc_msg)

	# Crouch cue must be visible: ring clears the 88 px body and is thick enough.
	var ring_r: float = player.CROUCH_RING_RADIUS
	var ring_w: float = player.CROUCH_RING_WIDTH
	_check("crouch ring clears body footprint", ring_r - ring_w * 0.5 > 44.0, "inner=%.1f" % (ring_r - ring_w * 0.5))
	_check("crouch ring stroke is visible", ring_w >= 3.0, "width=%.1f" % ring_w)

	# Crouch squash: sprite gets shorter and wider while sneaking, back to base when standing.
	player.set_physics_process(false)
	Globals.phase = "collect"
	Globals.touch_move = Vector2.ZERO
	Globals.touch_sneak = false
	player._physics_process(0.0)
	var standing_scale: Vector2 = player._sprite.scale
	var standing_feet: Vector2 = player._sprite.position + Vector2(80, 160) * standing_scale
	Globals.touch_sneak = true
	player._physics_process(0.0)
	var crouch_scale: Vector2 = player._sprite.scale
	var crouch_feet: Vector2 = player._sprite.position + Vector2(80, 160) * crouch_scale
	_check("crouch preserves sprite foot anchor", standing_feet.distance_to(crouch_feet) < 0.01, "%s -> %s" % [standing_feet, crouch_feet])
	Globals.touch_sneak = false
	player._physics_process(0.0)
	_check("release resets visible stance immediately", player._sprite.scale == standing_scale)
	for end_phase in ["won", "caught"]:
		Globals.phase = "collect"
		Globals.touch_sneak = true
		player._physics_process(0.0)
		# Simulate ending a run while concealed and sneaking.
		player.is_hidden = true
		Globals.hidden = true
		Globals.phase = end_phase
		player._physics_process(0.0)
		_check("%s clears stealth flags" % end_phase, not Globals.sneaking and not Globals.hidden and not player.is_hidden)
		_check("%s restores opaque sprite" % end_phase, is_equal_approx(player._sprite.modulate.a, 1.0))
		_check("%s resets visible stance immediately" % end_phase, player._sprite.scale == standing_scale)
	Globals.touch_sneak = false
	Globals.phase = saved_phase
	player.set_physics_process(true)
	_check("sneak squashes sprite shorter", crouch_scale.y < standing_scale.y, "stand=%s crouch=%s" % [standing_scale, crouch_scale])
	_check("sneak squash widens sprite", crouch_scale.x > standing_scale.x, "stand=%s crouch=%s" % [standing_scale, crouch_scale])

	# Softer calm overlays retain full warning contrast and detection geometry.
	var cue_guard = get_tree().get_first_node_in_group("guards")
	var saved_alert: float = Globals.alert
	Globals.alert = 0.0
	var calm_cue: Vector2 = cue_guard.vision_opacity()
	var calm_angle: float = cue_guard.drawn_half_angle()
	Globals.alert = 1.0
	var urgent_cue: Vector2 = cue_guard.vision_opacity()
	_check("calm guard overlay stays subtle but visible", calm_cue.is_equal_approx(Vector2(ParkGuard.CONE_FILL_CALM, ParkGuard.CONE_FILL_CALM_Y)),
		"calm=%s" % str(calm_cue))
	Globals.alert = 0.5
	_check("mid-alert cue follows intended blend", cue_guard.vision_opacity().is_equal_approx(Vector2((ParkGuard.CONE_FILL_CALM + ParkGuard.CONE_FILL_ALERT) * 0.5, (ParkGuard.CONE_FILL_CALM_Y + ParkGuard.CONE_FILL_ALERT_Y) * 0.5)),
		"mid=%s" % str(cue_guard.vision_opacity()))
	Globals.alert = -1.0
	_check("negative alert clamps calm cue", cue_guard.vision_opacity().is_equal_approx(calm_cue))
	Globals.alert = 2.0
	_check("excess alert clamps urgent cue", cue_guard.vision_opacity().is_equal_approx(urgent_cue))
	_check("urgent guard warning retains contrast", is_equal_approx(urgent_cue.x, ParkGuard.CONE_FILL_ALERT) and is_equal_approx(urgent_cue.y, ParkGuard.CONE_FILL_ALERT_Y))
	# Planie asked for a cone that fades radially into the lawn. Pin the SHAPE
	# of that fade, not just the peak: strictly decreasing, still solid near
	# the ranger, and effectively gone by the far edge.
	var fade_near: float = cue_guard.cone_band_falloff(0, 10)
	var fade_far: float = cue_guard.cone_band_falloff(9, 10)
	var fade_monotonic := true
	for band in range(1, 10):
		if cue_guard.cone_band_falloff(band, 10) >= cue_guard.cone_band_falloff(band - 1, 10):
			fade_monotonic = false
	_check("cone fill fades monotonically to the far edge",
		fade_monotonic and fade_near > 0.85 and fade_far < 0.06,
		"near=%.3f far=%.3f" % [fade_near, fade_far])
	# Smoothness, not just monotonicity: a straight ramp also decreases, but all
	# its steps are EQUAL, which is the flat-band seam Planie flagged. A curved
	# falloff steps big near the ranger and ever smaller toward the edge.
	var steps_shrink := true
	var previous_step := 100.0
	for band in range(1, 10):
		var step: float = cue_guard.cone_band_falloff(band - 1, 10) - cue_guard.cone_band_falloff(band, 10)
		if step >= previous_step - 0.000001:
			steps_shrink = false
		previous_step = step
	_check("cone fill falloff is curved, not a linear ramp", steps_shrink,
		"last_step=%.4f" % previous_step)
	_check("cone fill falloff survives a degenerate band count",
		is_equal_approx(cue_guard.cone_band_falloff(0, 0), 0.0))
	_check("cue urgency preserves cone geometry", is_equal_approx(calm_angle, cue_guard.drawn_half_angle()))
	Globals.alert = saved_alert

	# Pin the production draw wiring as well as helper output values.
	var guard_source := FileAccess.get_file_as_string("res://scripts/guard.gd")
	var draw_start := guard_source.find("func _draw() -> void:")
	_check("guard draw source exists", draw_start >= 0)
	if draw_start >= 0:
		var draw_source := guard_source.substr(draw_start)
		_check("guard fill consumes opacity helper", draw_source.contains("var base_alpha := vision_opacity().x") and draw_source.contains("var a_here := base_alpha *") and draw_source.contains("draw_colored_polygon(poly, Color(1.0, 0.84, 0.26, a_here))"))
		_check("guard rays use the exposure helper",
			draw_source.contains("var ink := cone_edge_ink(Globals.alert)")
			and draw_source.contains("Color(1.0, 0.90, 0.40, cone_ray_alpha(Globals.alert, (from_t + to_t) * 0.5))")
			and not draw_source.contains("Color(1.0, 0.90, 0.40, ink.x)"),
			"helper wired=%s" % draw_source.contains("cone_ray_alpha"))

	# Globals.reset() zeroes touch values but cannot clear finger ownership, so it
	# may only run before the controls exist. A mid-run reset would leave a held
	# finger owning a control forever.
	var game_source := FileAccess.get_file_as_string("res://scripts/game.gd")
	var ready_start := game_source.find("func _ready() -> void:")
	_check("game ready source exists", ready_start >= 0)
	if ready_start >= 0:
		var ready_block := game_source.substr(ready_start, game_source.find("\nfunc ", ready_start + 1) - ready_start)
		var reset_at := ready_block.find("Globals.reset()")
		var controls_at := ready_block.find("_add_touch_controls()")
		_check("globals reset precedes touch control creation", reset_at >= 0 and controls_at >= 0 and reset_at < controls_at)
	var reset_sites := 0
	for file_name in DirAccess.get_files_at("res://scripts"):
		# The harness itself names the symbol, so it is not a production call site.
		if not file_name.ends_with(".gd") or file_name == "dev_selftest.gd":
			continue
		var text := FileAccess.get_file_as_string("res://scripts/" + file_name)
		var cursor := text.find("Globals.reset(")
		while cursor >= 0:
			reset_sites += 1
			cursor = text.find("Globals.reset(", cursor + 1)
	_check("globals reset has a single call site", reset_sites == 1)

	# Focus loss can swallow releases: neither finger ownership nor input may stick.
	var touch_probe = load("res://scripts/touch_controls.gd").new()
	add_child(touch_probe)
	touch_probe._joy_index = 3
	touch_probe._sneak_index = 4
	Globals.touch_move = Vector2.RIGHT
	Globals.touch_sneak = true
	Globals.touch_interact = true
	touch_probe.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("focus loss clears touch input", Globals.touch_move == Vector2.ZERO and not Globals.touch_sneak and not Globals.touch_interact)
	_check("focus loss releases finger ownership", touch_probe._joy_index == -1 and touch_probe._sneak_index == -1)
	touch_probe._joy_index = 5
	touch_probe._sneak_index = 6
	Globals.touch_move = Vector2.LEFT
	Globals.touch_sneak = true
	Globals.touch_interact = true
	touch_probe.notification(NOTIFICATION_APPLICATION_PAUSED)
	_check("app pause clears touch input", Globals.touch_move == Vector2.ZERO and not Globals.touch_sneak and not Globals.touch_interact)
	_check("app pause releases finger ownership", touch_probe._joy_index == -1 and touch_probe._sneak_index == -1)
	touch_probe.queue_free()

	# Ground contact has to sit on the art's opaque base. A positive offset puts
	# the shadow below the placement point while the art ends above it, which is
	# what made props read as hovering.
	var game_node = get_tree().get_current_scene()
	if game_node == null or not game_node.has_method("prop_shadow_offset"):
		# The old path here named scenes/game.tscn, which does not exist; the
		# constant above is asserted on every run so that drift cannot hide.
		game_node = load(FALLBACK_SCENE).instantiate()
		add_child(game_node)
	var prop_specs := [
		["park_sign", Vector2(64, 120), 0.95],
		["bench", Vector2(64, 93), 1.0],
		["lamp_post", Vector2(32, 171), 0.95],
		["picnic_table", Vector2(96, 110), 1.0],
		["radio", Vector2(32, 57), 0.5],
		["basket", Vector2(32, 60), 0.9],
		["cooler", Vector2(32, 59), 0.9],
		["rock_01", Vector2(32, 56), 1.0],
		["stump", Vector2(36, 58), 1.0],
		["log", Vector2(64, 61), 0.9],
	]
	var hovering := []
	for spec in prop_specs:
		var off: Vector2 = game_node.prop_shadow_offset(spec[0], spec[1], spec[2])
		if off.y > -1.0 * float(spec[2]):
			hovering.append(spec[0])
	_check("prop shadows hug the art base", hovering.is_empty())
	# V2b #10: the standalone rock_01 dressing must stay clear of the touch
	# joystick's default-capture zone. The joystick sits at screen (150, H-150);
	# with the camera bottom-clamped at spawn that is world (230, 1350) at both
	# 1280x720 and 1280x854. Decorative art only - the rock carries no collider.
	# NOTE: bed scatter shares the rock_01 name and sorts earlier (smaller
	# sort_y), so first-match would probe a bed rock instead of the standalone
	# dressing. Check EVERY rock_01 against the halo; the moved standalone is
	# the only one anywhere near the anchor, so a regression there goes red.
	var v2b_joy_world := Vector2(230.0, 1350.0)
	var v2b_rock_found := false
	var v2b_rock_clear := true
	var v2b_rock_detail := "rock_01 not found in _props"
	for v2b_prop in game_node._props:
		if v2b_prop.get("name") == "rock_01":
			v2b_rock_found = true
			var v2b_dist: float = (v2b_prop["pos"] as Vector2).distance_to(v2b_joy_world)
			# touch hit radius 112 + rock art half-width 32 + 16 px of breathing room
			if v2b_dist < 160.0:
				v2b_rock_clear = false
				v2b_rock_detail = "rock_01 at %s is %.0f px from the joystick anchor (need >=160)" % [str(v2b_prop["pos"]), v2b_dist]
	if v2b_rock_found and v2b_rock_clear:
		v2b_rock_detail = "every rock_01 dressing clears the joystick halo"
	_check("rock_01 dressing stays clear of the touch joystick at spawn", v2b_rock_found and v2b_rock_clear, v2b_rock_detail)
	var tree_contact: Vector3 = game_node.tree_shadow_geometry(0.5)
	var measured_roots: float = game_node._art_base_width("environment/tree_large.png")
	_check("tree root spread is measured from art", measured_roots >= 30.0 and measured_roots <= 90.0)
	_check("tree contact patch tracks root spread", tree_contact.x >= measured_roots * 0.5 * 1.0 and tree_contact.x <= measured_roots * 0.5 * 1.7)
	_check("tree contact patch stays flat against ground", tree_contact.y <= tree_contact.x * 0.6 and absf(tree_contact.z) <= 2.0)
	# Pin the drawing call site, not just the helper: a passing helper with a
	# hardcoded offset at the draw site was the original defect.
	var game_src := FileAccess.get_file_as_string("res://scripts/game.gd")
	_check("bush draw uses measured base offset", game_src.contains("_draw_shadow(shadow_tex, pos + boff"))
	_check("bush draw has no fixed offset", not game_src.contains("pos + Vector2(3, 9)"))
	# Depth order: scenery is one canvas item, so trees in front of the player
	# need a separate layer above the characters or Maxun draws over them.
	var canopy_script := load("res://scripts/canopy.gd")
	_check("canopy occludes when tree is nearer", canopy_script.occludes(1300.0, 1200.0))
	_check("canopy opens when tree is farther", not canopy_script.occludes(1100.0, 1200.0))
	# Hiding only reads as hiding if the bush draws over Maxun once he is inside.
	_check("bush covers a player inside it", canopy_script.covers(Vector2(900, 840), 92.0, Vector2(930, 860)))
	_check("bush ignores a player outside it", not canopy_script.covers(Vector2(900, 840), 92.0, Vector2(900, 1080)))
	var player_src := FileAccess.get_file_as_string("res://scripts/player.gd")
	var player_z := 0.0
	var sprite_z := 0.0
	var ring_z := 0.0
	for line in player_src.split("\n"):
		var text := line.strip_edges()
		if text.begins_with("_sprite.z_index"):
			sprite_z = text.split("=")[1].strip_edges().to_float()
		elif text.begins_with("z_index ="):
			player_z = text.split("=")[1].strip_edges().to_float()
		elif text.begins_with("_ring.z_index"):
			ring_z = text.split("=")[1].strip_edges().to_float()
	var canopy_z := 0.0
	for line in game_src.split("\n"):
		if line.strip_edges().begins_with("_canopy.z_index"):
			canopy_z = line.strip_edges().split("=")[1].strip_edges().to_float()
	var body_z := player_z + sprite_z
	_check("canopy sits above the character", canopy_z > body_z, "canopy=%.0f body=%.0f" % [canopy_z, body_z])
	_check("stance ring sits above cover", ring_z > canopy_z, "ring=%.0f canopy=%.0f" % [ring_z, canopy_z])
	# A guard, its vision cone or an acorn hidden by cover would be a gameplay bug.
	var guard_z := float(_z_index_of("res://scripts/guard.gd"))
	var acorn_z := float(_z_index_of("res://scripts/acorn.gd"))
	_check("guards draw above cover", guard_z > canopy_z, "guard=%.0f canopy=%.0f" % [guard_z, canopy_z])
	_check("acorns draw above cover", acorn_z > canopy_z, "acorn=%.0f canopy=%.0f" % [acorn_z, canopy_z])
	# The pixel scan is expensive (a full image copy); it must run once per texture.
	game_node._art_base_widths.clear()
	var base_w: float = game_node._art_base_width("environment/bush_large.png")
	_check("art base width is cached", base_w > 0.0 and game_node._art_base_widths.has("environment/bush_large.png"))
	# A tree is drawn twice (scenery and overlay); both must take their geometry
	# from Art.tree_rect or the overlay stops lining up with the base tree.
	var canopy_src := FileAccess.get_file_as_string("res://scripts/canopy.gd")
	_check("scenery draws the shared tree rect", game_src.contains("Art.tree_rect(pos, r)"))
	_check("overlay draws the shared tree rect", canopy_src.contains("Art.tree_rect(pos, r)"))
	# tree_large.png is a 192 px cell whose trunk base sits at y=175.
	var anchor := Vector2(900, 800)
	for tree_r in [63.0, 70.0, 98.0]:
		var expect_ts := clampf(tree_r / 70.0, 0.45, 0.70)
		var expect := Rect2(anchor - Vector2(96, 175) * expect_ts, Vector2(192, 192) * expect_ts)
		_check("tree rect matches the base draw at r=%.0f" % tree_r, Art.tree_rect(anchor, tree_r).is_equal_approx(expect))
	_check("tree geometry is not duplicated",
		not game_src.contains("Vector2(96, 175)") and not canopy_src.contains("Vector2(96, 175)"))
	_check("canopy refreshes with player depth", game_src.contains("_canopy.refresh(trees, bushes"))
	_check("canopy sorts on the feet, not the origin", game_src.contains("player.FEET_OFFSET"))
	# Fences are the perimeter; unshadowed rails read as a decal on the grass.
	_check("fence run draws contact shading", game_src.contains("_draw_fence_shadow(rect)"))
	_check("fence tiles shadow before rails", game_src.find("_draw_fence_shadow(rect)") < game_src.find("draw_texture_rect_region(fence_h"))
	# The band is tiled along the wall, so any variation along that axis would
	# repeat as visible seams every texture width.
	var strip_h := Image.load_from_file("res://assets/pilot/characters/fence_shadow_h.png")
	var flat_along := strip_h != null
	if strip_h != null:
		for x in strip_h.get_width():
			for y in strip_h.get_height():
				if not strip_h.get_pixel(x, y).is_equal_approx(strip_h.get_pixel(0, y)):
					flat_along = false
	_check("fence shadow strip is flat along the wall", flat_along)
	var strip_v := Image.load_from_file("res://assets/pilot/characters/fence_shadow_v.png")
	var flat_across := strip_v != null
	if strip_v != null:
		for y in strip_v.get_height():
			for x in strip_v.get_width():
				if not strip_v.get_pixel(x, y).is_equal_approx(strip_v.get_pixel(x, 0)):
					flat_across = false
	_check("fence shadow strip is flat across repeats", flat_across)
	# Canopy volume comes from a real gradient: the two upper layers must be
	# filled by reference, and the accents softened, or the art flattens again.
	var park_src := FileAccess.get_file_as_string("res://assets/source/park.py")
	var crowns_expect: int = game.TREE_VARIANTS.size()
	_check("canopy declares the gradient", park_src.contains("linear_gradient('canopy_lit'") and park_src.contains("linear_gradient('canopy_warm'"))
	_check("canopy upper layers are gradient-filled", park_src.count("'url(#canopy_lit)'") >= crowns_expect + 1 and park_src.count("'url(#canopy_warm)'") >= crowns_expect,
		"lit=%d warm=%d crowns=%d" % [park_src.count("'url(#canopy_lit)'"), park_src.count("'url(#canopy_warm)'"), crowns_expect])
	_check("canopy accent leaves are softened", park_src.contains("o=.65"))
	# A prop shadow is laid down by _draw_shadow; a second pass doubles it into a halo.
	# Tiling repeats the strip at its native size, which clips the cross-wall ramp
	# to a hard edge; stretching a flat axis is both seamless and correctly sized.
	var fence_body := game_src.substr(game_src.find("func _draw_fence_shadow"), 1200)
	_check("fence band stretches instead of tiling", not fence_body.contains(", true,"), "tiled=%s" % fence_body.contains(", true,"))
	# Contact shadows stay inside the light band the art assumes; stacked passes
	# at full strength read as a halo around every prop.
	_check("contact shadows stay light", game.SHADOW_CORE_A <= 0.18 and game.SHADOW_PASS_A <= 0.42,
		"core=%.2f pass=%.2f" % [game.SHADOW_CORE_A, game.SHADOW_PASS_A])
	# Same crown everywhere is what makes a park look stamped, so assert the three
	# sprites really differ rather than trusting the file names.
	var crowns: Array[PackedByteArray] = []
	for variant in game.TREE_VARIANTS:
		var crown := Image.load_from_file("res://assets/pilot/environment/%s.png" % variant)
		crowns.append(PackedByteArray() if crown == null else crown.get_data())
	var distinct := true
	for i in crowns.size():
		for j in range(i + 1, crowns.size()):
			if crowns[i] == crowns[j]:
				distinct = false
	# The straight run is one sprite stamped every 48 px, so identical stones in
	# every tile read as a repeat along the whole track.
	var stones: Array[PackedByteArray] = []
	for suffix in ["", "_b", "_c"]:
		var tile := Image.load_from_file("res://assets/pilot/environment/path_straight_h%s.png" % suffix)
		stones.append(PackedByteArray() if tile == null else tile.get_data())
	var stones_vary := true
	for i in stones.size():
		for j in range(i + 1, stones.size()):
			if stones[i] == stones[j]:
				stones_vary = false
	_check("path stones vary between stamps", stones_vary, "tiles=%d" % stones.size())
	# The pixel check above reads committed art, so it cannot notice the generator
	# quietly dropping to one scatter: assert the build really emits all three.
	var build_src := FileAccess.get_file_as_string("res://assets/source/build.py")
	# Lawn depth: a single tone reads as a mat, so the field needs both warm and
	# cool pools, spread across the map, and all of them faint.
	var patch_warm := 0
	var patch_cool := 0
	var patch_alpha := 0.0
	var patch_min := 1.0e9
	var patch_max := -1.0e9
	for pool in game.lawn_patches():
		var ink: Color = pool["ink"]
		if ink.r > 0.9:
			patch_warm += 1
		else:
			patch_cool += 1
		patch_alpha = maxf(patch_alpha, ink.a)
		patch_min = minf(patch_min, pool["pos"].x)
		patch_max = maxf(patch_max, pool["pos"].x)
	_check("lawn patches break up the flat green",
		game.lawn_patches().size() >= 10 and patch_warm >= 4 and patch_cool >= 4
		and patch_alpha <= 0.09 and patch_max - patch_min > 1200.0,
		"n=%d warm=%d cool=%d a=%.3f span=%.0f" % [game.lawn_patches().size(), patch_warm, patch_cool, patch_alpha, patch_max - patch_min])
	# Guards are rotated to face their cone; the shadow has to land in the same
	# world spot whatever way he faces, or it swings around his feet.
	var shadow_ok := true
	for rot in [0.0, 0.7, -2.1, PI]:
		var world: Vector2 = guard.shadow_center(rot).rotated(rot)
		if (world - (Vector2(0, 30) + GroundShadow.DROP)).length() > 0.01:
			shadow_ok = false
	_check("guard shadow lands in one world spot however he faces", shadow_ok,
		"rot0=%s rot2=%s" % [str(guard.shadow_center(0.0)), str(guard.shadow_center(-2.1))])
	# A centred disc reads as a sticker: the sun is upper left, so shade falls
	# lower right, and it flattens on the ground instead of ringing the feet.
	_check("every shadow falls away from the sun, not straight down",
		GroundShadow.DROP.x > 0.0 and GroundShadow.DROP.y > 0.0
		and GroundShadow.DROP.length() >= 8.0,
		"drop=%s" % str(GroundShadow.DROP))
	# One hard polygon reads as a cut-out: the edge has to fade, so layers shrink
	# inward while their alpha climbs, and the stack stays out of "hole" territory.
	var soft := GroundShadow.STEPS.size() >= 3
	var prev_r := 9999.0
	var prev_a := -1.0
	for step in GroundShadow.STEPS:
		var sr: Vector2 = step["r"]
		var sa: float = step["a"]
		if sr.x >= prev_r or sa <= prev_a or sr.y >= sr.x:
			soft = false
		prev_r = sr.x
		prev_a = sa
	_check("a shadow is squashed flat and fades at the edge",
		soft and GroundShadow.centre_alpha() >= 0.24 and GroundShadow.centre_alpha() <= 0.34,
		"layers=%d alpha=%.2f" % [GroundShadow.STEPS.size(), GroundShadow.centre_alpha()])
	# Planie: the cone's outline must appear over the trail and nowhere else.
	# Measured against a controlled segment so the real trail's shape cannot
	# accidentally satisfy or defeat the taper.
	var seg := PackedVector2Array([Vector2(0, 0), Vector2(400, 0)])
	_check("distance to the trail is measured against the segment, not its line",
		absf(Geom.dist_to_polyline(seg, Vector2(200, 7)) - 7.0) < 0.01
		and absf(Geom.dist_to_polyline(seg, Vector2(-10, 0)) - 10.0) < 0.01
		and absf(Geom.dist_to_polyline(seg, Vector2(410, 0)) - 10.0) < 0.01,
		"mid=%.2f before=%.2f after=%.2f" % [
			Geom.dist_to_polyline(seg, Vector2(200, 7)),
			Geom.dist_to_polyline(seg, Vector2(-10, 0)),
			Geom.dist_to_polyline(seg, Vector2(410, 0))])
	guard._trail = seg
	guard._trail_half = 56.0
	# Stand him near the stretch being measured: the outline is only ever drawn
	# for cone points, and the scan is windowed to the trail around HIM.
	guard.global_position = Vector2(200, -100)
	guard._edge_at = Vector2(INF, INF)
	var on_trail: float = guard.trail_edge_alpha(Vector2(200, 0))
	var on_verge: float = guard.trail_edge_alpha(Vector2(200, 51))
	var on_grass: float = guard.trail_edge_alpha(Vector2(200, 57))
	guard._trail = PackedVector2Array()
	_check("acorn glow phase is derived from position, not the global RNG",
		is_equal_approx(AcornPickup.bob_phase(Vector2(120, 80)), AcornPickup.bob_phase(Vector2(120, 80)))
		and not is_equal_approx(AcornPickup.bob_phase(Vector2(120, 80)), AcornPickup.bob_phase(Vector2(400, 80)))
		and AcornPickup.bob_phase(Vector2(5, 5)) < TAU,
		"a=%.3f b=%.3f" % [AcornPickup.bob_phase(Vector2(120, 80)), AcornPickup.bob_phase(Vector2(400, 80))])

	# Two capture runs must render the same park, or no visual review can be
	# trusted. The patrol walks on accumulated frame time, so require the freeze
	# flag to actually hold the ranger still.
	# Drag him off his post first: asserting "he did not move" from wherever the
	# patrol happened to leave him proves nothing if he was already idle.
	guard.global_position = guard._spawn_pos + Vector2(430, 260)
	Globals.debug_freeze = true
	# The freeze snaps him home; measure from where he comes to rest.
	for i in 2:
		await get_tree().physics_frame
	var parked: Vector2 = guard.global_position
	for i in 20:
		await get_tree().physics_frame
	var parked_drift: float = guard.global_position.distance_to(parked)
	Globals.debug_freeze = false
	var home_drift: float = parked.distance_to(guard._spawn_pos)
	_check("capture freeze parks the ranger on his mark", parked_drift < 0.5 and home_drift < 0.5,
		"drift=%.2fpx from_mark=%.2fpx" % [parked_drift, home_drift])

	# Characters are the only objects in the park without a contact shadow, so
	# they read as hovering while every tree and prop is planted.
	var player_shadow: Node = game.player.get_node_or_null("ContactShadow")
	_check("Maxun is planted on the grass by a contact shadow", player_shadow != null, "no ContactShadow child")
	if player_shadow != null:
		_check("his shadow sits under the sprite, not over it",
			(player_shadow as Node2D).z_index < game.player._sprite.z_index,
			"shadow z=%d sprite z=%d" % [(player_shadow as Node2D).z_index, game.player._sprite.z_index])

	var ranger_shadow: Node = guard.get_node_or_null("ContactShadow")
	_check("the ranger is planted too", ranger_shadow != null, "no ContactShadow child")
	if ranger_shadow != null:
		var shadow_before: Vector2 = (ranger_shadow as Node2D).global_position
		guard.global_position += Vector2(120, 0)
		guard._update_sprite()
		var shadow_after: Vector2 = (ranger_shadow as Node2D).global_position
		_check("his shadow follows him across the lawn", absf((shadow_after - shadow_before).x - 120.0) < 0.5,
			"moved %.1f for a 120px walk" % (shadow_after - shadow_before).x)
		_check("his shadow never tips with his facing", (ranger_shadow as Node2D).rotation == 0.0,
			"rotation=%.3f" % (ranger_shadow as Node2D).rotation)
		_check("the character shadow uses the park's own recipe",
			is_equal_approx(load("res://scripts/contact_shadow.gd").CORE_A, game.SHADOW_CORE_A)
			and is_equal_approx(load("res://scripts/contact_shadow.gd").PASS_A, game.SHADOW_PASS_A),
			"core=%.2f pass=%.2f" % [load("res://scripts/contact_shadow.gd").CORE_A, load("res://scripts/contact_shadow.gd").PASS_A])
		guard.global_position -= Vector2(120, 0)
		guard._update_sprite()

	# The cone-check stance is the only way the wedge gets judged, so pin its
	# geometry: a hook that silently parks Maxun at the map origin (as it did
	# when it ran before the rangers existed) makes every capture meaningless.
	Globals.debug_conecheck = true
	Globals.debug_freeze = true
	game._conecheck_struck = false
	game._strike_conecheck_pose()
	# The ranger only takes the stance on his own frame, so let him.
	for i in 3:
		await get_tree().physics_frame
	var stance_ok := false
	var stance_detail := "not struck"
	if game._guard_a_ref != null and game.player != null:
		var want_g: Vector2 = game._guard_a_ref.global_position + Vector2(0, 150)
		var off: float = game.player.global_position.distance_to(want_g)
		var rot: float = game._guard_a_ref.rotation
		stance_ok = off < 0.5 and absf(rot - PI / 2.0) < 0.01
		stance_detail = "off=%.2f rot=%.3f" % [off, rot]
	Globals.debug_conecheck = false
	Globals.debug_freeze = false
	_check("the cone-check stance really stands Maxun inside the wedge", stance_ok, stance_detail)

	_check("the outline's fade spans several samples, not a cut",
		ParkGuard.TRAIL_FEATHER / ParkGuard.EDGE_STEP >= 4.0,
		"fade=%.0fpx samples=%.1f" % [ParkGuard.TRAIL_FEATHER, ParkGuard.TRAIL_FEATHER / ParkGuard.EDGE_STEP])
	_check("the cone outline is sampled finely enough to feather",
		ParkGuard.EDGE_STEP <= 6.0 and ParkGuard.BASE_VIEW_RANGE / ParkGuard.EDGE_STEP >= 40.0,
		"step=%.0f slices=%.0f" % [ParkGuard.EDGE_STEP, ParkGuard.BASE_VIEW_RANGE / ParkGuard.EDGE_STEP])
	_check("the cone outline never sprouts from the ranger's boots",
		ParkGuard.near_body(Vector2(10, 0), Vector2(20, 0))
		and not ParkGuard.near_body(Vector2(120, 0), Vector2(160, 0)),
		"clear=%.0f" % ParkGuard.EDGE_CLEAR)
	# Windowing the scan is only allowed if it cannot change a single answer.
	# Compare the shipped window against a full scan on a grid of cone points.
	var trail_pts: PackedVector2Array = game.path_geometry()
	# Probe the points the renderer actually asks about: midpoints along both
	# cone boundary rays, at every sampling step the fill uses.
	var probes: Array[Vector2] = []
	for sgn in [-1.0, 1.0]:
		for i in range(0, 76, 3):
			var t := float(i) / 75.0
			var off := Vector2(cos(0.53 * sgn), sin(0.53 * sgn)) * ParkGuard.BASE_VIEW_RANGE * t
			probes.append(guard.global_position + off)
			probes.append(guard.global_position + off + Vector2(0, 18))
	var windowed: Array[float] = []
	for q in probes:
		windowed.append(guard.trail_edge_alpha(q))
	var lo_kept: int = guard._edge_lo
	var hi_kept: int = guard._edge_hi
	guard._edge_lo = 0
	guard._edge_hi = trail_pts.size() - 1
	var widened: Array[float] = []
	for q in probes:
		widened.append(guard.trail_edge_alpha(q))
	_check("the windowed trail scan never changes an answer",
		windowed == widened,
		"window=%d..%d of %d" % [lo_kept, hi_kept, trail_pts.size()])
	_check("the window really is a fraction of the whole trail",
		hi_kept - lo_kept + 1 < trail_pts.size() * 0.6,
		"window=%d/%d" % [hi_kept - lo_kept + 1, trail_pts.size()])
	guard._edge_lo = lo_kept
	guard._edge_hi = hi_kept

	_check("the cone outline fades across the verge and stops on grass",
		on_trail >= 0.15 and on_verge > 0.0 and on_verge < on_trail and on_grass == 0.0,
		"trail=%.3f verge=%.3f grass=%.3f" % [on_trail, on_verge, on_grass])

	# Both figures must use the one recipe, or the park grows two shadow styles.
	var hero_src := FileAccess.get_file_as_string("res://scripts/player.gd")
	var ranger_src := FileAccess.get_file_as_string("res://scripts/guard.gd")
	_check("player and ranger share one shadow recipe",
		hero_src.contains("GroundShadow.draw_on") and ranger_src.contains("GroundShadow.draw_on"),
		"player=%s guard=%s" % [hero_src.contains("GroundShadow.draw_on"), ranger_src.contains("GroundShadow.draw_on")])
	# Clumps must be irregular: a fixed side or full coverage reads as a fringe.
	var tuft_sides: Array[int] = [0, 0, 0]
	var tuft_samples := 60
	for k in tuft_samples:
		var side: int = game.verge_tuft_side(float(k) * 17.0)
		tuft_sides[side + 1] += 1
	# Evenly spaced tufts read as a stamped border, which is exactly what the
	# verge art is there to avoid.
	# Walk the real sequence rather than sampling on a grid: a fixed 9 px sample
	# stride aliases with the hash (153 mod 15 == 3) and only ever sees 5 values.
	var steps: Array[float] = []
	var walk := 6.0
	for k in 24:
		var st: float = game.verge_tuft_step(walk)
		steps.append(st)
		walk += st
	var step_min: float = steps.min()
	var step_max: float = steps.max()
	var step_buckets := {}
	for v in steps:
		step_buckets[snappedf(v, 0.5)] = true
	_check("verge tufts are not evenly spaced", step_buckets.size() >= 6 and step_min >= 11.0 and step_max <= 26.0,
		"distinct=%d range=%.1f..%.1f" % [step_buckets.size(), step_min, step_max])

	_check("verge clumps break the path edge", tuft_sides[0] > 6 and tuft_sides[1] > 6 and tuft_sides[2] > 6
		and tuft_sides[0] < tuft_samples / 2,
		"left=%d none=%d right=%d" % [tuft_sides[0], tuft_sides[1], tuft_sides[2]])
	# Ragged verge: the outer wash must actually break, but never so much that the
	# track loses its edge. Sample the runs the route really uses.
	var verge_vals: Array[float] = []
	for k in 60:
		verge_vals.append(game.verge_alpha(float(k) * game.VERGE_RUN, game.PATH_EDGE_RAMP[0]))
	var verge_min: float = verge_vals.min()
	var verge_max: float = verge_vals.max()
	var verge_distinct := {}
	for v in verge_vals:
		verge_distinct[snappedf(v, 0.01)] = true
	_check("path verge breaks up into runs", verge_min == 0.0 and verge_max > 0.9 and verge_distinct.size() >= 20,
		"min=%.2f max=%.2f distinct=%d" % [verge_min, verge_max, verge_distinct.size()])
	# Whatever the ray does, the fill alone must still show where a calm ranger
	# can see: raising urgency has to keep brightening it, never dim it.
	var prev: float = 0.0
	var rising := true
	for u in [0.0, 0.5, 1.0]:
		Globals.alert = u
		var fill: float = guard.vision_opacity().x
		if u == 0.0 and fill < 0.12:
			rising = false
		if fill < prev:
			rising = false
		prev = fill
	Globals.alert = 0.0
	_check("calm cone fill stays readable", rising, "calm=%.3f" % guard.vision_opacity().x)
	# A calm cone still has to be visible, so the sight ray thins with range
	# rather than switching off; at full exposure the near end stays strong.
	_check("cone sight ray thins with range", guard.cone_ray_alpha(0.0, 0.0) > 0.03
		and guard.cone_ray_alpha(1.0, 1.0) < guard.cone_ray_alpha(1.0, 0.0) * 0.6
		and guard.cone_ray_alpha(1.0, 0.0) > 0.35,
		"calm=%.3f base=%.3f tip=%.3f" % [guard.cone_ray_alpha(0.0, 0.0), guard.cone_ray_alpha(1.0, 0.0), guard.cone_ray_alpha(1.0, 1.0)])
	# The undersweep must support the warning without outrunning the fill: it
	# ramps from nothing and dies off toward the tip instead of stepping on.
	_check("cone undersweep eases in and tapers", guard.cone_under_alpha(0.0, 0.0) <= 0.001
		and guard.cone_under_alpha(1.0, 0.0) > 0.20
		and guard.cone_under_alpha(1.0, 0.9) < 0.05
		and guard.cone_under_alpha(1.0, 0.2) > guard.cone_under_alpha(1.0, 0.6),
		"calm=%.3f base=%.3f tip=%.3f" % [guard.cone_under_alpha(0.0, 0.0), guard.cone_under_alpha(1.0, 0.0), guard.cone_under_alpha(1.0, 0.9)])
	# A capped tail and a bare head read as a path sliced off mid-lawn.
	# Source strings cannot see a reversed sign, so probe the rotation itself:
	# the tile's opening (its -y edge) must point into the route at both ends.
	var cap_probe := PackedVector2Array([Vector2.ZERO, Vector2(100, 0), Vector2(200, 0)])
	var head_open: Vector2 = Vector2.UP.rotated(game.path_cap_rotation(cap_probe, 0))
	var tail_open: Vector2 = Vector2.UP.rotated(game.path_cap_rotation(cap_probe, 2))
	_check("both path ends are capped", game_src.contains('Art.tex("environment/path_end.png")')
		and head_open.dot(Vector2.RIGHT) > 0.99 and tail_open.dot(Vector2.LEFT) > 0.99,
		"head=%s tail=%s" % [str(head_open), str(tail_open)])
	_check("path generator emits every scatter", build_src.contains("for v in range(3 if kind == 'straight_h' else 1):"))
	# The trailhead apron is a fixed, local feature: five soft wear blobs and
	# seven tread marks, all near spawn (720,1160). It is hand-placed, so if it
	# drifts across the map or loses a piece, that is a regression, not taste.
	var wear: Array = game.trailhead_wear()
	var wear_blobs := 0
	var wear_scuffs := 0
	var wear_far := 0
	for w in wear:
		if float(w["rot"]) != 0.0:
			wear_scuffs += 1
		else:
			wear_blobs += 1
		if Vector2(w["pos"]).distance_to(Vector2(720, 1160)) > 140.0:
			wear_far += 1
	_check("trailhead wear is a fixed local apron",
		wear_blobs == 5 and wear_scuffs == 7 and wear_far == 0,
		"blobs=%d scuffs=%d far=%d" % [wear_blobs, wear_scuffs, wear_far])
	# A bed per bench, not one bed printed four times: identical mixes would make
	# the two benches the same garden, which the roadmap explicitly calls for
	# differentiating.
	var beds: Array = game.bed_layout()
	var bed_sigs := {}
	for b in beds:
		bed_sigs["%d|%s" % [int(b[2]), str(b[3])]] = true
	_check("each bed has its own planting", beds.size() == 4 and bed_sigs.size() == 4,
		"beds=%d distinct=%d" % [beds.size(), bed_sigs.size()])
	_check("path textures cycle through the scatters",
		game_src.contains("path_hs[int(travelled / 34.0) % path_hs.size()]"),
		"texture bucket moved")
	# The quads must be built from the same offsets as the strip polygon: free
	# stamps wider than the track are what cut an angular step into the lawn at
	# every bend.
	_check("path texture shares the outline that clips it",
		game_src.contains("var track_l: PackedVector2Array = track_sides[0]")
		and game_src.contains("lside.append(path[i].lerp(track_l[i], band_frac))"),
		"quads no longer derived from the strip offsets")
	# Threat clarity is gameplay, not decoration: the edge ray must actually
	# strengthen as exposure rises, or a hunting ranger's cone reads as calm.
	var calm_ink: Vector2 = guard.cone_edge_ink(0.0)
	var hot_ink: Vector2 = guard.cone_edge_ink(1.0)
	_check("cone edge sharpens with exposure", hot_ink.x >= calm_ink.x * 3.0 and hot_ink.y > calm_ink.y,
		"calm=%.2f/%.1f hot=%.2f/%.1f" % [calm_ink.x, calm_ink.y, hot_ink.x, hot_ink.y])
	_check("tree crowns are distinct sprites", distinct, "crowns=%d" % crowns.size())
	_check("path edge ramps into the lawn", game_src.contains("for band in PATH_EDGE_RAMP"),
		"bands=%d" % game.PATH_EDGE_RAMP.size())
	_check("gate glow fades on the ground",
		not game_src.contains("draw_circle(GATE_POS + Vector2(0, 10), 104.0")
		and game_src.contains("_draw_ground_glow(GATE_POS + Vector2(0, 10)"))
	_check("prop shadow is drawn once", not game_src.contains("draw_texture_rect(shadow,"))
	_check("fence shadow draws the flat strips",
		game_src.contains('Art.tex("characters/fence_shadow_h.png")') and game_src.contains('Art.tex("characters/fence_shadow_v.png")'))
	# bush_large: last solid row 106, anchor 104 => 3 px of art below the anchor.
	# Pinned as a literal with a tight tolerance: if the art is redrawn the test
	# must fail so the number gets re-measured, not silently absorbed.
	for bush_scale in [0.9, 1.0, 1.15]:
		var bush_off: Vector2 = game_node.art_shadow_offset("environment/bush_large.png", Vector2(72, 104), bush_scale)
		var bush_base := 3.0
		_check("bush shadow sits on its base at scale %.2f" % bush_scale, absf(bush_off.y - bush_base * bush_scale) <= 0.01, "off=%.2f base=%.2f" % [bush_off.y, bush_base * bush_scale])

	# Vision cones must stay readable at their own reach and thin out when far,
	# otherwise the whole park sits under a yellow wash (device review note).
	var guard_script := load("res://scripts/guard.gd")
	_check("cone is full strength at close range", guard_script.cone_visibility(0.0) >= 0.99)
	_check("cone is full strength at its own reach", guard_script.cone_visibility(300.0) >= 0.99)
	_check("cone fades to a hint at long range", guard_script.cone_visibility(4000.0) <= 0.16)
	_check("cone fades monotonically", guard_script.cone_visibility(700.0) < guard_script.cone_visibility(400.0))
	_check("cone alpha uses the distance fade",
		FileAccess.get_file_as_string("res://scripts/guard.gd").contains("vision_opacity().x * cone_visibility(_last_distance)"))

	# Detection capsule should hug its contents and leave status text unobscured.
	var hud_node = get_tree().get_first_node_in_group("hud")
	# A calm park must not carry a labelled meter: at rest the widget is an eye
	# only, and the card has to come back as a ranger starts to notice.
	Globals.alert = 0.0
	hud_node._process(0.016)
	var calm_w: float = hud_node._alert_pill.size.x
	var calm_label: bool = hud_node._alert_label.visible
	Globals.alert = 0.5
	hud_node._process(0.016)
	var hot_w: float = hud_node._alert_pill.size.x
	var hot_label: bool = hud_node._alert_label.visible
	_check("calm detection is only an eye", calm_w <= 44.0 and not calm_label and hot_label and hot_w > calm_w + 100.0,
		"calm=%.0f hot=%.0f" % [calm_w, hot_w])
	# On the way up the card must never show text wider than the card: sweep the
	# ramp and prove the label always sits inside it.
	var fits := true
	var worst := ""
	for a in [0.0, 0.03, 0.06, 0.055, 0.09, 0.15, 0.35, 0.7, 1.0]:
		Globals.alert = a
		hud_node._process(0.016)
		if hud_node._alert_label.visible:
			var need: float = hud_node._alert_label.position.x + hud_node._alert_label.size.x
			if need > hud_node._alert_pill.size.x:
				fits = false
				worst = "a=%.3f need=%.0f w=%.0f" % [a, need, hud_node._alert_pill.size.x]
	Globals.alert = 0.0
	hud_node._process(0.016)
	_check("status label never outgrows the card", fits, worst)
	Globals.alert = 0.5
	hud_node._process(0.016)
	_check("detection capsule has balanced right padding", absf(hud_node._alert_pill.size.x - hud_node._alert_bg.position.x - hud_node._alert_bg.size.x - 12.0) < 0.1)
	Globals.alert = 0.0
	hud_node._process(0.016)
	Globals.alert = 0.0
	hud_node._process(0.016)
	# The pill has to wear the park's paper-and-ink recipe, not a smooth capsule:
	# small radius, a real border, near-opaque cream.
	var pill_style: StyleBoxFlat = hud_node._alert_pill.get_theme_stylebox("panel")
	# Planie caught "ESCAPED!" in forest green while every other surface used
	# warm ink. Both outcome headlines must stay in the warm family: green above
	# red, or a blue that rivals red, means a saturated colour crept back in.
	var hud_consts := load("res://scripts/hud.gd")
	var esc_ink: Color = hud_consts.ESCAPED_INK
	var spot_ink: Color = hud_consts.SPOTTED_INK
	var warm_ok: bool = esc_ink.g <= esc_ink.r and esc_ink.b <= esc_ink.r * 0.55 \
		and spot_ink.g <= spot_ink.r and spot_ink.b <= spot_ink.r * 0.55
	_check("outcome headlines are warm ink, not a saturated colour", warm_ok,
		"escaped=%s spotted=%s" % [str(esc_ink), str(spot_ink)])

	_check("detection pill wears the paper and ink recipe",
		pill_style is StyleBoxFlat and pill_style.corner_radius_top_left <= 8
		and pill_style.border_width_top >= 2 and pill_style.bg_color.a >= 0.9,
		"r=%d bw=%d a=%.2f" % [pill_style.corner_radius_top_left, pill_style.border_width_top, pill_style.bg_color.a])
	# The title used to be outlined lettering laid straight over the park, which
	# read as a poster next to the paper outcome cards. Keep the key art visible,
	# put the words on the card.
	var title_node = load("res://scripts/title_screen.gd").new()
	add_child(title_node)
	await get_tree().process_frame
	var shade_a: float = title_node._shade.color.a
	var on_paper: bool = title_node._title.get_parent() == title_node._card
	var slice_card: bool = title_node._card.get_theme_stylebox("panel") is StyleBoxTexture
	# Fixed pixel offsets put the card's top edge off-screen in a 720-px window,
	# and the suite's own window is 854 tall, so it would never see that. Shrink
	# to 720, measure, and put the window back.
	var win: Window = title_node.get_window()
	var orig_size: Vector2i = win.size
	win.size = Vector2i(1600, 720)
	await get_tree().process_frame
	await get_tree().process_frame
	var view: Rect2 = title_node.get_viewport().get_visible_rect()
	var cr: Rect2 = title_node._card.get_global_rect()
	var card_fits: bool = cr.position.x >= 0.0 and cr.position.y >= 0.0 \
		and cr.end.x <= view.size.x and cr.end.y <= view.size.y
	var short_h: float = view.size.y
	win.size = orig_size
	await get_tree().process_frame
	title_node.queue_free()
	# The card's _ready() pauses the tree; freeing it without tapping through
	# would leak that pause into every later check (GUI input stops reaching
	# paused controls), so restore the unpaused state the suite started in.
	get_tree().paused = false
	_check("title sits on the paper card", shade_a <= 0.20 and on_paper and slice_card,
		"shade=%.2f on_paper=%s slice=%s" % [shade_a, on_paper, slice_card])
	_check("the whole title card stays on screen in a 720-px window", card_fits,
		"card=%s viewport_h=%.0f" % [str(cr), short_h])
	# The win screen must offer a visible tap target, not just the words "tap the
	# screen": a child on a tablet needs something that looks pressable.
	# Sound: every cue must be a real, original file that actually plays. A
	# missing wav would fail silently in play() and the game would just be quiet.
	var cues_ok := Sfx.CUES.size() == 4
	var cue_note := ""
	for cue in Sfx.CUES:
		var path: String = Sfx.CUES[cue]
		var stream = load(path)
		if stream == null or FileAccess.get_file_as_bytes(path).size() < 2048:
			cues_ok = false
			cue_note += "%s missing; " % cue
	_check("every sound cue is a real file", cues_ok, cue_note)
	game._sfx.play("pickup")
	var pickup_heard: bool = game._sfx.is_playing("pickup")
	_check("a pickup is audible", pickup_heard, "playing=%s" % str(pickup_heard))
	# The alert cue must fire on the way up, not every frame the alert is high.
	Globals.phase = "collect"
	Globals.alert = 0.0
	game._alert_announced = false
	game._sfx.reset()
	game._process(0.016)
	Globals.alert = 0.6
	game._process(0.016)
	var alert_heard: bool = game._sfx.is_playing("alert")
	Globals.alert = 0.0
	game._process(0.016)
	_check("a rising alert is announced", alert_heard, "playing=%s" % str(alert_heard))
	# Suppression is per cue and only for cues that can oscillate: a bell must
	# restart on a fast second pickup, while an alert buzzing at its threshold
	# must not retrigger within its window.
	game._sfx.reset()
	var first_pickup: bool = game._sfx.play("pickup")
	var second_pickup: bool = game._sfx.play("pickup")
	game._sfx.reset()
	var first_alert: bool = game._sfx.play("alert")
	var second_alert: bool = game._sfx.play("alert")
	_check("a fast second pickup restarts but an alert does not buzz",
		first_pickup and second_pickup and first_alert and not second_alert,
		"pickup=%s/%s alert=%s/%s" % [first_pickup, second_pickup, first_alert, second_alert])
	# R0-E1 teardown: the suite's own cues must not linger. Stop every live
	# playback and let the audio server settle before anything else runs, so no
	# stream is ever freed underneath the mixer later in the run.
	game._sfx.stop_all()
	await get_tree().process_frame
	await get_tree().process_frame
	# An open gate must look open: same sprite in both states was the bug.
	var shut_img: Image = Art.tex(game.gate_texture_path(false)).get_image()
	var open_img: Image = Art.tex(game.gate_texture_path(true)).get_image()
	var differs: bool = shut_img.get_data() != open_img.get_data()
	_check("an open gate looks open", differs and game.gate_texture_path(true) != game.gate_texture_path(false),
		"differs=%s" % str(differs))
	# Collecting an acorn must be felt in the HUD, not just counted.
	Globals.acorns = 0
	hud_node._process(0.016)
	Globals.acorns = 1
	hud_node._process(0.016)
	var pop_top: float = hud_node._acorn_group.scale.x
	hud_node._process(0.20)
	var pop_later: float = hud_node._acorn_group.scale.x
	Globals.acorns = 0
	hud_node._process(0.016)
	_check("collected acorns pop the counter", pop_top > 1.20 and pop_later < pop_top and pop_later >= 1.0,
		"top=%.2f later=%.2f" % [pop_top, pop_later])
	# One long frame (a hitch) must still render the pop instead of eating it.
	Globals.acorns = 0
	hud_node._process(0.016)
	Globals.acorns = 2
	hud_node._process(0.5)
	var hitch_scale: float = hud_node._acorn_group.scale.x
	Globals.acorns = 0
	hud_node._process(0.016)
	_check("a hitch does not eat the pickup pop", hitch_scale > 1.2, "scale=%.2f" % hitch_scale)
	var again_h: float = 0.0
	var again_live := true
	var copy_ok := true
	Globals.summary_line = "BEST 00:42 · 9 ACORNS · 2 BADGES"
	for outcome in ["won", "caught"]:
		Globals.phase = outcome
		hud_node._process(0.0)
		again_h = hud_node._again.size.y
		if not hud_node._again.visible or hud_node._again.pressed.get_connections().is_empty():
			again_live = false
		# The win card's body carries totals, never an instruction; the caught
		# card still needs its one line telling the child what happens next.
		if outcome == "won":
			if not hud_node._message_body.visible or not hud_node._message_body.text.contains("BEST"):
				copy_ok = false
			if hud_node._message_body.text.contains("Back to the start"):
				copy_ok = false
		elif not hud_node._message_body.visible:
			copy_ok = false
	Globals.summary_line = ""
	Globals.phase = ""
	hud_node._process(0.0)
	_check("outcome panel offers a play again button", again_live and again_h >= 48.0,
		"h=%.0f live=%s" % [again_h, str(again_live)])
	_check("win card shows totals, caught card shows the next step", copy_ok)
	_check("status clears detection capsule", hud_node._status.position.y >= hud_node._alert_pill.position.y + hud_node._alert_pill.size.y + 8.0)

	# Sprite-sheet contract: every declared frame must lie inside its atlas.
	var maxun := Art.maxun_frames()
	var contract_ok := true
	var contract_detail := ""
	for anim in maxun.get_animation_names():
		for i in maxun.get_frame_count(anim):
			var at: AtlasTexture = maxun.get_frame_texture(anim, i)
			var end_x: float = at.region.end.x
			if end_x > at.atlas.get_width():
				contract_ok = false
				contract_detail = "%s[%d] ends %.0f > atlas %d" % [anim, i, end_x, at.atlas.get_width()]
	_check("maxun sprite frames stay inside atlas", contract_ok, contract_detail)

	# Save store: the contract every durable system will lean on.
	var test_path := "user://selftest_profile.json"
	for suffix in ["", ".tmp", ".old", ".corrupt"]:
		if FileAccess.file_exists(test_path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path + suffix))
	var missing: Dictionary = SaveStore.load_profile(test_path)
	_check("save store starts blank when no profile exists",
		int(missing.get("version", 0)) == SaveStore.VERSION and int(missing.get("tokens", -1)) == 0)
	var seeded := SaveStore.blank()
	seeded["tokens"] = 7
	seeded["best_time"] = 42.5
	seeded["flags"]["gate_open"] = true
	seeded["journal"].append("pond-fish")
	var saved_ok := SaveStore.save_profile(seeded, test_path)
	var loaded: Dictionary = SaveStore.load_profile(test_path)
	_check("save store round-trips a profile", saved_ok
		and int(loaded["tokens"]) == 7 and is_equal_approx(float(loaded["best_time"]), 42.5)
		and bool(loaded["flags"].get("gate_open", false)) and loaded["journal"].has("pond-fish"),
		"tokens=%s best=%s flags=%s" % [loaded["tokens"], loaded["best_time"], str(loaded["flags"])])
	_check("save store leaves no temp file behind", not FileAccess.file_exists(test_path + ".tmp"))
	SaveStore.save_profile(loaded, test_path)
	_check("save store keeps a previous save as .old", FileAccess.file_exists(test_path + ".old"))
	# Hand-edited profile: every field coerces, nothing crashes the title screen.
	var hostile := '{"version":1,"tokens":"12","best_time":-3,"flags":{"a":1},"journal":[1,"x","x"]}'
	var hf := FileAccess.open(test_path, FileAccess.WRITE)
	hf.store_string(hostile)
	hf.close()
	var coerced: Dictionary = SaveStore.load_profile(test_path)
	_check("save store coerces hand-edited fields",
		int(coerced["tokens"]) == 12 and float(coerced["best_time"]) == 0.0
		and coerced["flags"].is_empty() and coerced["journal"] == ["x"],
		"tokens=%s best=%s journal=%s" % [coerced["tokens"], coerced["best_time"], str(coerced["journal"])])
	# Corrupt profile: quarantine, never delete the evidence.
	var corrupt_path := test_path + ".corrupt"
	if FileAccess.file_exists(corrupt_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(corrupt_path))
	var cf := FileAccess.open(test_path, FileAccess.WRITE)
	cf.store_string("not json{{")
	cf.close()
	var from_corrupt: Dictionary = SaveStore.load_profile(test_path)
	_check("save store quarantines a corrupt profile",
		int(from_corrupt["tokens"]) == 0 and FileAccess.file_exists(corrupt_path))
	# Newer build wrote this: leave the file untouched and run blank.
	var nf := FileAccess.open(test_path, FileAccess.WRITE)
	nf.store_string('{"version":999,"tokens":5}')
	nf.close()
	var from_future: Dictionary = SaveStore.load_profile(test_path)
	_check("save store refuses to clobber a newer profile",
		int(from_future["tokens"]) == 0 and FileAccess.get_file_as_string(test_path).contains("999"))
	# Future-version save guard (R0-B2): the file above was hand-written by
	# a "newer build" (version 999). save_profile must refuse it: false, a
	# warning, and every byte untouched - including no .tmp and no .old.
	# Start from a clean slate: the round-trip above left a legitimate .old
	# behind, and the guard must neither create nor touch sidecar files.
	for sidecar in [".tmp", ".old"]:
		if FileAccess.file_exists(test_path + sidecar):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path + sidecar))
	var future_bytes := FileAccess.get_file_as_string(test_path)
	var future_save := SaveStore.save_profile(seeded, test_path)
	_check("save store refuses a future-version overwrite",
		future_save == false
		and FileAccess.get_file_as_string(test_path) == future_bytes
		and future_bytes.contains("999")
		and not FileAccess.file_exists(test_path + ".tmp")
		and not FileAccess.file_exists(test_path + ".old"),
		"save=%s" % str(future_save))
	# A current-version file must still save normally right after the refusal.
	var cur_path := "user://selftest_current_version.json"
	if FileAccess.file_exists(cur_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cur_path))
	var cur := SaveStore.blank()
	cur["tokens"] = 3
	var cur_saved := SaveStore.save_profile(cur, cur_path)
	var cur_back: Dictionary = SaveStore.load_profile(cur_path)
	_check("a normal save still works on a current-version file",
		cur_saved == true and int(cur_back.get("version", -1)) == SaveStore.VERSION
		and int(cur_back.get("tokens", -1)) == 3,
		"saved=%s version=%s tokens=%s" % [str(cur_saved), str(cur_back.get("version")), str(cur_back.get("tokens"))])
	# Rapid churn: ten commits in one frame must all land through the .old
	# rotation and leave a readable profile with no .tmp behind.
	var churn_path := "user://selftest_churn.json"
	var churn_ok := true
	var churn_note := ""
	for suffix in ["", ".tmp", ".old"]:
		if FileAccess.file_exists(churn_path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(churn_path + suffix))
	for i in 10:
		var churn := SaveStore.blank()
		churn["tokens"] = i + 1
		if not SaveStore.save_profile(churn, churn_path):
			churn_ok = false
			churn_note = "refused at %d" % i
			break
	var churn_back: Dictionary = SaveStore.load_profile(churn_path)
	_check("ten rapid saves commit with no temp left",
		churn_ok and int(churn_back.get("tokens", -1)) == 10
		and not FileAccess.file_exists(churn_path + ".tmp"),
		"%s tokens=%s" % [churn_note, str(churn_back.get("tokens"))])
	for suffix in ["", ".tmp", ".old"]:
		if FileAccess.file_exists(churn_path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(churn_path + suffix))
	for suffix in ["", ".tmp", ".old", ".corrupt"]:
		if FileAccess.file_exists(test_path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path + suffix))

	# Day clock: boundaries are the contract guards, HUD and tint all share.
	_check("day clock splits morning/day/dusk at 30% and 72%",
		Globals.phase_for(0.0) == "morning" and Globals.phase_for(0.29) == "morning"
		and Globals.phase_for(0.30) == "day" and Globals.phase_for(0.71) == "day"
		and Globals.phase_for(0.72) == "dusk" and Globals.phase_for(1.0) == "dusk")
	Globals.debug_day_time = -1.0
	Globals.debug_freeze = false
	Globals.reset()
	Globals.advance_day(Globals.DAY_LENGTH * 0.31)
	_check("day clock advances into day",
		Globals.day_phase == "day" and is_equal_approx(Globals.day_time, 0.31),
		"phase=%s t=%.3f" % [Globals.day_phase, Globals.day_time])
	Globals.advance_day(Globals.DAY_LENGTH * 5.0)
	_check("day clock clamps at dusk instead of wrapping",
		is_equal_approx(Globals.day_time, 1.0) and Globals.day_phase == "dusk",
		"t=%.3f phase=%s" % [Globals.day_time, Globals.day_phase])
	# Dusk has to cost the player something, not just change a colour.
	var ranger: Node = get_tree().get_first_node_in_group("guards")
	if ranger != null:
		var day_sight := ParkGuard.sight_for("day")
		var dusk_sight := ParkGuard.sight_for("dusk")
		Globals.day_phase = "dusk"
		_check("dusk widens ranger sight by 18% and the live guard agrees",
			is_equal_approx(dusk_sight, day_sight * ParkGuard.DUSK_SIGHT)
			and is_equal_approx(ranger._range(), dusk_sight),
			"day=%.1f dusk=%.1f live=%.1f" % [day_sight, dusk_sight, ranger._range()])
	else:
		_check("ranger exists for the dusk-sight check", false)
	var noon := Globals.day_tint(0.5)
	var dusk_col := Globals.day_tint(1.0)
	var dawn := Globals.day_tint(0.0)
	_check("day tint is neutral at noon, warm at dusk, cool at dawn",
		is_equal_approx(noon.r, 1.0) and is_equal_approx(noon.g, 1.0) and is_equal_approx(noon.b, 1.0)
		and dusk_col.r > dusk_col.b and dawn.b > dawn.r,
		"noon=%s dusk=%s dawn=%s" % [noon, dusk_col, dawn])
	var hud_day: Node = get_tree().get_first_node_in_group("hud")
	if hud_day != null:
		Globals.day_phase = "dusk"
		hud_day._process(0.0)
		_check("HUD names the time of day", hud_day._day_label.text == "DUSK",
			"label=%s" % hud_day._day_label.text)
	else:
		_check("HUD exists for the day label check", false)
	# A pinned clock beats delta, or captures would drift between runs.
	Globals.debug_day_time = 0.8
	Globals.advance_day(Globals.DAY_LENGTH)
	_check("a pinned clock ignores delta", is_equal_approx(Globals.day_time, 0.8) and Globals.day_phase == "dusk")
	Globals.debug_day_time = -1.0
	Globals.reset()

	# Progression: journal once per slot, badges once ever, junk healed on load.
	var prog := SaveStore.blank()
	var first := Progress.record_pickup(prog, 3)
	_check("a pickup counts and journals its slot",
		Progress.lifetime_acorns(prog) == 1 and prog["journal"].has("acorn:3") and first.has("first_pickup"),
		"count=%d journal=%s" % [Progress.lifetime_acorns(prog), str(prog["journal"])])
	var dup := Progress.record_pickup(prog, 3)
	_check("a repeated slot journals once and never re-awards",
		prog["journal"].count("acorn:3") == 1 and Progress.lifetime_acorns(prog) == 2 and dup.is_empty(),
		"journal=%s fresh=%s" % [str(prog["journal"]), str(dup)])
	var won_fresh := Progress.finish_run(prog, true, 45.0, 6, 6)
	_check("a fast full run earns escape, swift and full_basket",
		won_fresh.has("escape_artist") and won_fresh.has("swift_escape")
		and won_fresh.has("full_basket") and int(prog["wins"]) == 1, str(won_fresh))
	var repeat := Progress.finish_run(prog, true, 45.0, 6, 6)
	_check("re-earning a badge is silent",
		not repeat.has("escape_artist") and not repeat.has("full_basket") and int(prog["wins"]) == 2, str(repeat))
	var slow := Progress.finish_run(prog, true, 61.0, 1, 6)
	_check("a slow partial run misses swift and full_basket",
		not slow.has("swift_escape") and not slow.has("full_basket"), str(slow))
	Progress.finish_run(prog, true, 90.0, 1, 6)
	var fifth := Progress.finish_run(prog, true, 90.0, 1, 6)
	_check("five finished outings earn five_escapes", fifth.has("five_escapes"), str(fifth))
	# The store must heal junk rather than trust it.
	prog["counters"]["junk"] = "x"
	prog["badges"].append(7)
	var tmp := "user://selftest_progress.json"
	SaveStore.save_profile(prog, tmp)
	var back := SaveStore.load_profile(tmp)
	var all_strings := true
	for entry in back["badges"]:
		if not entry is String:
			all_strings = false
	_check("counters and badges survive a reload with junk dropped",
		Progress.lifetime_acorns(back) == 2 and not back["counters"].has("junk")
		and back["badges"].has("first_pickup") and all_strings,
		"counters=%s badges=%s" % [str(back["counters"]), str(back["badges"])])
	# R0-E1: the hub screens must read Progress's projections, never the raw
	# save. The probes address Progress through a Script-typed handle: a
	# const-preloaded class only accepts its static functions at parse time,
	# while the handle keeps the presence-guarded .call() probes parseable
	# whether or not the read model exists yet - RED is a failed assertion,
	# never a parse error.
	var progress_api: Script = Progress
	var has_journal_view := progress_api.has_method("journal_view")
	var has_badge_view := progress_api.has_method("badge_view")
	var progress_consts: Dictionary = progress_api.get_script_constant_map()
	var has_slot_count := progress_consts.has("PARK_ACORN_SLOT_COUNT")
	_check("Progress exposes the journal and badge projections and the slot count",
		has_journal_view and has_badge_view and has_slot_count,
		"journal_view=%s badge_view=%s slot_count=%s" % [has_journal_view, has_badge_view, has_slot_count])
	if has_journal_view and has_badge_view and has_slot_count:
		var slot_count: int = int(progress_consts["PARK_ACORN_SLOT_COUNT"])
		var badge_total: int = int(progress_api.call("badge_view", SaveStore.blank()).get("total", -1))
		# Canonical agreement: the ids the park actually spawned - captured off
		# the live acorn nodes before any pickup could collect them - are
		# exactly the slots the projection declares, and every one of them
		# round-trips through record_pickup into its own numbered row.
		var spawned_sorted: Array = spawned_slot_ids.duplicate()
		spawned_sorted.sort()
		var want_slots: Array = []
		for slot in slot_count:
			want_slots.append(slot)
		var round_trip := true
		var round_profile: Dictionary = SaveStore.blank()
		for slot in spawned_sorted:
			Progress.record_pickup(round_profile, slot)
			var each_view: Dictionary = progress_api.call("journal_view", round_profile)
			if int(each_view.get("total", -1)) != slot_count:
				round_trip = false
			var each_rows: Array = each_view.get("rows", [])
			if each_rows.size() != slot_count:
				round_trip = false
			elif not bool(each_rows[slot].get("completed", false)):
				round_trip = false
		_check("the park's spawned slot ids are exactly the projection's slots",
			spawned_sorted == want_slots
			and round_trip
			and int(progress_api.call("journal_view", round_profile).get("completed", -1)) == slot_count,
			"spawned=%s want=%s" % [str(spawned_slot_ids), str(want_slots)])
		# Blank profile: every row undiscovered, nothing counted.
		var blank_view: Dictionary = progress_api.call("journal_view", SaveStore.blank())
		var blank_rows_ok := true
		for row in blank_view.get("rows", []):
			if not (row is Dictionary) or row.get("label") != "Undiscovered acorn" \
					or bool(row.get("completed", true)):
				blank_rows_ok = false
		_check("an empty journal projects every slot as undiscovered",
			int(blank_view.get("total", -1)) == slot_count
			and int(blank_view.get("completed", -1)) == 0
			and blank_view.get("rows", []).size() == slot_count
			and blank_rows_ok,
			"view=%s" % str(blank_view))
		# Discovered rows carry 1-based names in numerical slot order, and a
		# duplicate entry counts once.
		var mixed_profile: Dictionary = SaveStore.blank()
		mixed_profile["journal"] = ["acorn:5", "acorn:2", "acorn:0", "acorn:2"]
		var mixed_view: Dictionary = progress_api.call("journal_view", mixed_profile)
		var mixed_rows: Array = mixed_view.get("rows", [])
		_check("the journal labels discovered slots 1-based in numerical order",
			mixed_rows.size() == slot_count
			and mixed_rows[0].get("label") == "Acorn 1" and bool(mixed_rows[0].get("completed", false))
			and mixed_rows[1].get("label") == "Undiscovered acorn" and not bool(mixed_rows[1].get("completed", true))
			and mixed_rows[2].get("label") == "Acorn 3" and bool(mixed_rows[2].get("completed", false))
			and mixed_rows[5].get("label") == "Acorn 6" and bool(mixed_rows[5].get("completed", false))
			and int(mixed_view.get("completed", -1)) == 3,
			"view=%s" % str(mixed_view))
		# Unknown, out-of-range and junk ids never add a row or a count: the
		# read side filters, the writer's acceptance is untouched.
		var junk_profile: Dictionary = SaveStore.blank()
		junk_profile["journal"] = ["acorn:%d" % slot_count, "acorn:99", "acorn:-1",
			"acorn:abc", "acorn:", "junk", 42]
		var junk_view: Dictionary = progress_api.call("journal_view", junk_profile)
		_check("unknown, out-of-range and junk journal ids are ignored on read",
			int(junk_view.get("total", -1)) == slot_count
			and int(junk_view.get("completed", -1)) == 0
			and junk_view.get("rows", []).size() == slot_count,
			"view=%s" % str(junk_view))
		# The writer is not narrowed: any slot >= 0 still journals and counts.
		var wide_profile: Dictionary = SaveStore.blank()
		Progress.record_pickup(wide_profile, 99)
		var wide_view: Dictionary = progress_api.call("journal_view", wide_profile)
		_check("a wide slot still journals and counts but never matches a row",
			wide_profile["journal"].has("acorn:99")
			and Progress.lifetime_acorns(wide_profile) == 1
			and int(wide_view.get("completed", -1)) == 0
			and wide_view.get("rows", []).size() == slot_count,
			"journal=%s view=%s" % [str(wide_profile["journal"]), str(wide_view)])
		# Wrong-type or missing lists degrade to safely-empty views.
		var wrong_profile: Dictionary = SaveStore.blank()
		wrong_profile["journal"] = "not-an-array"
		var wrong_view: Dictionary = progress_api.call("journal_view", wrong_profile)
		var no_journal_profile: Dictionary = SaveStore.blank()
		no_journal_profile.erase("journal")
		var no_journal_view: Dictionary = progress_api.call("journal_view", no_journal_profile)
		var degrade_ok := true
		for degrade_view in [wrong_view, no_journal_view]:
			if int(degrade_view.get("total", -1)) != slot_count \
					or int(degrade_view.get("completed", -1)) != 0:
				degrade_ok = false
			for row in degrade_view.get("rows", []):
				if row.get("label") != "Undiscovered acorn" or bool(row.get("completed", true)):
					degrade_ok = false
		_check("a wrong-type or missing journal degrades to undiscovered rows",
			degrade_ok, "wrong=%s none=%s" % [str(wrong_view), str(no_journal_view)])
		# Projections are pure and isolated: the profile is never mutated and
		# every call hands back fresh, independently mutable results.
		var iso_profile: Dictionary = SaveStore.blank()
		iso_profile["journal"] = ["acorn:1"]
		iso_profile["badges"] = ["first_pickup"]
		var iso_before: Dictionary = iso_profile.duplicate(true)
		var iso_j1: Dictionary = progress_api.call("journal_view", iso_profile)
		var iso_j2: Dictionary = progress_api.call("journal_view", iso_profile)
		var iso_b1: Dictionary = progress_api.call("badge_view", iso_profile)
		var iso_b2: Dictionary = progress_api.call("badge_view", iso_profile)
		var iso_j1_rows: Array = iso_j1.get("rows", [])
		var iso_b1_rows: Array = iso_b1.get("rows", [])
		iso_j1_rows.clear()
		iso_b1_rows[0]["completed"] = false
		var iso_j2_rows: Array = iso_j2.get("rows", [])
		var iso_b2_rows: Array = iso_b2.get("rows", [])
		_check("projections never mutate the profile and hand back fresh results",
			iso_profile == iso_before
			and iso_j2_rows.size() == slot_count
			and iso_j2_rows[0].get("label") == "Undiscovered acorn"
			and iso_j2_rows[1].get("label") == "Acorn 2"
			and iso_b2_rows.size() == badge_total
			and bool(iso_b2_rows[0].get("completed", false)),
			"profile=%s j2=%s b2=%s" % [str(iso_profile), str(iso_j2), str(iso_b2)])
		# Badge shelf: declaration order, earned names only for earned badges.
		var locked_view: Dictionary = progress_api.call("badge_view", SaveStore.blank())
		var locked_ok := int(locked_view.get("completed", -1)) == 0
		for row in locked_view.get("rows", []):
			if row.get("label") != "Locked badge" or bool(row.get("completed", true)):
				locked_ok = false
		_check("an empty badge shelf projects every badge as locked",
			locked_view.get("rows", []).size() == badge_total and locked_ok,
			"view=%s" % str(locked_view))
		var earned_profile: Dictionary = SaveStore.blank()
		earned_profile["badges"] = ["escape_artist", "first_pickup", "first_pickup"]
		var earned_view: Dictionary = progress_api.call("badge_view", earned_profile)
		var earned_rows: Array = earned_view.get("rows", [])
		_check("the badge shelf keeps declaration order and counts a duplicate once",
			earned_rows.size() == badge_total
			and earned_rows[0].get("label") == "First acorn" and bool(earned_rows[0].get("completed", false))
			and earned_rows[1].get("label") == "Locked badge" and not bool(earned_rows[1].get("completed", true))
			and earned_rows[2].get("label") == "Escaped the park" and bool(earned_rows[2].get("completed", true))
			and earned_rows[3].get("label") == "Locked badge"
			and earned_rows[4].get("label") == "Locked badge"
			and int(earned_view.get("completed", -1)) == 2,
			"view=%s" % str(earned_view))
		# Nonleakage: a locked row carries neither the real name nor the id.
		var badge_names_map: Dictionary = progress_consts.get("BADGE_NAMES", {})
		var leak_found := false
		for row in earned_view.get("rows", []):
			if bool(row.get("completed", false)):
				continue
			var row_label := row.get("label") as String
			if row_label != "Locked badge":
				leak_found = true
			for badge_id in badge_names_map:
				if row_label.contains(str(badge_names_map[badge_id])) or row_label.contains(str(badge_id)):
					leak_found = true
		_check("a locked badge row leaks neither its name nor its id", not leak_found,
			"view=%s" % str(earned_view))
		# An unknown badge id adds no row and no count.
		var mystery_profile: Dictionary = SaveStore.blank()
		mystery_profile["badges"] = ["first_pickup", "mystery_badge", "full_basket"]
		var mystery_view: Dictionary = progress_api.call("badge_view", mystery_profile)
		_check("an unknown badge id adds no row and no count",
			mystery_view.get("rows", []).size() == badge_total
			and int(mystery_view.get("completed", -1)) == 2,
			"view=%s" % str(mystery_view))
		# Wrong-type or missing badge lists degrade to an all-locked shelf.
		var bad_profile: Dictionary = SaveStore.blank()
		bad_profile["badges"] = 5
		var bad_view: Dictionary = progress_api.call("badge_view", bad_profile)
		var no_badges_profile: Dictionary = SaveStore.blank()
		no_badges_profile.erase("badges")
		var no_badges_view: Dictionary = progress_api.call("badge_view", no_badges_profile)
		var shelf_degrade_ok := true
		for shelf_view in [bad_view, no_badges_view]:
			if int(shelf_view.get("completed", -1)) != 0 \
					or int(shelf_view.get("total", -1)) != badge_total:
				shelf_degrade_ok = false
			for row in shelf_view.get("rows", []):
				if row.get("label") != "Locked badge" or bool(row.get("completed", true)):
					shelf_degrade_ok = false
		_check("a wrong-type or missing badge list degrades to all-locked rows",
			shelf_degrade_ok, "bad=%s none=%s" % [str(bad_view), str(no_badges_view)])
	# The pickup path has to reach disk before the run ends, or a child who
	# closes the app loses what they just found.
	var live_tmp := "user://selftest_pickup.json"
	var saved_path := Globals.profile_path
	Globals.profile = SaveStore.blank()
	Globals.profile_path = live_tmp
	var live_fresh := Globals.note_pickup(4)
	var live_back := SaveStore.load_profile(live_tmp)
	_check("a pickup reaches disk before the run ends",
		live_fresh.has("first_pickup") and live_back["journal"].has("acorn:4"),
		"fresh=%s journal=%s" % [str(live_fresh), str(live_back["journal"])])
	Globals.profile_path = saved_path
	Globals.profile = SaveStore.load_profile(saved_path)

	_check("end card names new badges and totals",
		Globals.run_summary([]).contains("THIS RUN")
		and Globals.run_summary(["first_pickup"]).contains("NEW: First acorn"),
		Globals.run_summary(["first_pickup"]))

	# --- R0-C: the park return, driven through the real GUI -----------------
	# A live park must be able to leave. The BACK TO HUB button joins Esc and
	# the Android go-back in one router-routed handler; drive it with a
	# synthetic click through the real input pipeline - a behaviour probe, not
	# a signal emit - and prove save-before-route plus the hub totals beyond.
	var back_btn: Button = game.get_node_or_null("BackToHubLayer/BackToHubButton")
	if back_btn == null:
		_check("the park carries a visible BACK TO HUB button above the touch layer",
			false, "no BackToHubButton node under the park")
	else:
		var back_layer: CanvasLayer = back_btn.get_parent() as CanvasLayer
		_check("the park carries a visible BACK TO HUB button above the touch layer",
			back_btn.text == "BACK TO HUB" and back_btn.visible
			and back_layer != null and back_layer.layer > 20,
			"text=%s visible=%s layer=%s" % [back_btn.text, str(back_btn.visible),
				str(back_layer.layer) if back_layer != null else "none"])
		# Placement: >= 48 px tall with safe edge margins, clear of every HUD
		# widget, the end card and both touch zones at 1280x720 AND 1280x854.
		var hud_ref: Node = get_tree().get_first_node_in_group("hud")
		var touch_node: Control = null
		for child in game.get_children():
			if child is CanvasLayer and (child as CanvasLayer).layer == 20:
				touch_node = (child as CanvasLayer).get_child(0) as Control
		var suite_win := get_window()
		var saved_size := suite_win.size
		var placement_ok := true
		var placement_detail := ""
		for target in [Vector2i(1280, 720), Vector2i(1280, 854)]:
			suite_win.size = target
			await get_tree().process_frame
			await get_tree().process_frame
			var suite_view := Vector2(get_viewport().get_visible_rect().size)
			var rect: Rect2 = back_btn.get_global_rect()
			var ok := rect.size.y >= 48.0
			ok = ok and rect.position.x >= 8.0 and rect.position.y >= 8.0
			ok = ok and rect.end.x <= suite_view.x - 8.0 and rect.end.y <= suite_view.y - 8.0
			if hud_ref != null:
				for widget in [hud_ref._acorn_group, hud_ref._clock_icon, hud_ref._timer,
						hud_ref._day_label, hud_ref._alert_pill, hud_ref._status,
						hud_ref._message_panel, hud_ref._hint_panel]:
					if widget is Control and _rects_overlap(rect, (widget as Control).get_global_rect()):
						ok = false
						placement_detail += "overlaps a HUD widget at %s; " % str(target)
			if touch_node != null:
				var ts: Vector2 = touch_node.size
				var joy := Rect2(Vector2(150.0, ts.y - 150.0) - Vector2(112.0, 112.0), Vector2(224.0, 224.0))
				var sneak := Rect2(Vector2(ts.x - 118.0, ts.y - 118.0) - Vector2(74.0, 74.0), Vector2(148.0, 148.0))
				if _rects_overlap(rect, joy) or _rects_overlap(rect, sneak):
					ok = false
					placement_detail += "overlaps a touch zone at %s; " % str(target)
			if not ok:
				placement_ok = false
				placement_detail += "rect=%s suite_view=%s at %s; " % [str(rect), str(suite_view), str(target)]
		suite_win.size = saved_size
		await get_tree().process_frame
		_check("BACK TO HUB stays >=48 px tall and clear of HUD, end card and touch zones at 720 and 854",
			placement_ok,
			placement_detail if placement_detail != "" else "both resolutions clear")
		# V2b #11: the bottom hint and the detection meter must stay clear of both
		# touch zones, and the hint must sit inside the safe view, at both park
		# sizes. The joystick is the filled disc at screen (150, H-150) with a 112 px
		# touch hit; the sneak button is the disc at (W-118, H-118) with a 74 px hit.
		var v2b_chrome_ok := true
		var v2b_chrome_detail := ""
		for v2b_target in [Vector2i(1280, 720), Vector2i(1280, 854)]:
			suite_win.size = v2b_target
			await get_tree().process_frame
			await get_tree().process_frame
			var v2b_view := Vector2(get_viewport().get_visible_rect().size)
			var v2b_ts: Vector2 = touch_node.size if touch_node != null else v2b_view
			var v2b_joy := Rect2(Vector2(150.0, v2b_ts.y - 150.0) - Vector2(112.0, 112.0), Vector2(224.0, 224.0))
			var v2b_sneak := Rect2(Vector2(v2b_ts.x - 118.0, v2b_ts.y - 118.0) - Vector2(74.0, 74.0), Vector2(148.0, 148.0))
			if hud_ref != null:
				for v2b_widget in [hud_ref._hint_panel, hud_ref._alert_pill, hud_ref._message_panel]:
					if v2b_widget is Control:
						var v2b_wr: Rect2 = (v2b_widget as Control).get_global_rect()
						if _rects_overlap(v2b_wr, v2b_joy):
							v2b_chrome_ok = false
							v2b_chrome_detail += "%s overlaps the joystick at %s; " % [v2b_widget.name, str(v2b_target)]
						if _rects_overlap(v2b_wr, v2b_sneak):
							v2b_chrome_ok = false
							v2b_chrome_detail += "%s overlaps the sneak zone at %s; " % [v2b_widget.name, str(v2b_target)]
				var v2b_hint_rect: Rect2 = hud_ref._hint_panel.get_global_rect()
				if v2b_hint_rect.position.x < 8.0 or v2b_hint_rect.end.x > v2b_view.x - 8.0 \
						or v2b_hint_rect.position.y < 8.0 or v2b_hint_rect.end.y > v2b_view.y - 8.0:
					v2b_chrome_ok = false
					v2b_chrome_detail += "hint outside the safe view at %s; " % str(v2b_target)
		suite_win.size = saved_size
		await get_tree().process_frame
		_check("hint, meter and message panel stay clear of the touch zones and the hint sits in the safe view at 720 and 854",
			v2b_chrome_ok,
			v2b_chrome_detail if v2b_chrome_detail != "" else "both resolutions clear")
		# Deterministic fixture: best 65 s, 12 lifetime acorns, two distinct
		# real badges; every other field keeps whatever the live run wrote.
		Globals.profile_path = "user://selftest_live_profile.json"
		var fixture: Dictionary = Globals.profile.duplicate(true)
		fixture["best_time"] = 65.0
		var f_counters: Dictionary = (fixture.get("counters") as Dictionary).duplicate(true)
		f_counters["acorns"] = 12
		fixture["counters"] = f_counters
		fixture["badges"] = ["first_pickup", "escape_artist"]
		Globals.profile = fixture
		# Drive the return from a normal live phase; the won phase would turn
		# a stray touch into a replay instead of the hub route.
		Globals.touch_interact = false
		Globals.phase = "collect"
		# Drive the visible park return with a synthetic click through the
		# real input pipeline: press + release at the button's centre, pushed
		# straight into the viewport's GUI pipeline. Headless windows boot
		# tiny; give the window the suite's reference size and let the layout
		# settle so the GUI hit-test area covers the button before the click.
		suite_win.size = Vector2i(1280, 720)
		await get_tree().process_frame
		await get_tree().process_frame
		var click_at: Vector2 = back_btn.get_global_rect().get_center()
		# Capture the routing instant synchronously. The game's pressed handler
		# (connected first, inside _add_back_button) runs request_zone, which
		# saves the profile before it defers the scene swap; this capture is
		# connected after, so by the time it runs the fixture is already on
		# disk while current_scene is still the park.
		var snap := {}
		var capture := func() -> void:
			snap["disk"] = SaveStore.load_profile(Globals.profile_path)
			snap["park"] = get_tree().current_scene == game
		back_btn.pressed.connect(capture)
		for pressed in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.position = click_at
			ev.global_position = click_at
			ev.pressed = pressed
			get_viewport().push_input(ev, true)
		# R0-E1: the click routes the swap that destroys this park. Any live
		# cue is stopped by the Sfx tree_exiting hook (and by this explicit
		# stop) before the owner is freed; the bounded settle wait before the
		# suite's final quit then gives the audio server time to reap the
		# stopped playbacks. Without that settle, exiting within a few
		# milliseconds of the destruction raced the reaping and leaked one
		# AudioStreamPlaybackWAV (with its alert.wav) at exit.
		game._sfx.stop_all()
		# Bounded wait for the click to reach the button and be routed; the
		# capture above already froze the disk contents and the scene identity
		# at the routing instant, so this loop only confirms the click landed.
		var click_frames := 0
		while click_frames < 10 and snap.is_empty():
			await get_tree().process_frame
			click_frames += 1
		var disk: Dictionary = snap.get("disk", {})
		var still_park: bool = snap.get("park", false)
		var disk_counters: Dictionary = {}
		if disk.get("counters") is Dictionary:
			disk_counters = disk.get("counters")
		var disk_badges: Array = []
		if disk.get("badges") is Array:
			disk_badges = disk.get("badges")
		var disk_ok := float(disk.get("best_time", -1.0)) == 65.0 \
			and int(disk_counters.get("acorns", -1)) == 12 \
			and disk_badges == ["first_pickup", "escape_artist"]
		_check("the park return saves before it routes: fixture on disk while still in park",
			still_park and disk_ok,
			"park=%s frames=%d best=%s acorns=%s badges=%s" % [
				str(still_park), click_frames,
				str(disk.get("best_time")), str(disk_counters.get("acorns")), str(disk_badges)])
		# Await the actual hub with a bounded frame wait - never an unbounded
		# spin - and assert the three rendered totals come from the fixture.
		var hub_frames := 0
		while hub_frames < 240 and (get_tree().current_scene == null
				or (get_tree().current_scene as Node).scene_file_path != HUB_SCENE):
			await get_tree().process_frame
			hub_frames += 1
		var hub2: Node = get_tree().current_scene
		var hub_ok := hub2 != null and hub2.scene_file_path == HUB_SCENE
		_check("the tapped park return routes to a real hub scene", hub_ok,
			"scene=%s hub_frames=%d" % [str(hub2), hub_frames])
		var hub_best_txt := ""
		var hub_total_txt := ""
		var hub_badge_txt := ""
		if hub_ok:
			hub_best_txt = hub2.get_node("%BestTime").text
			hub_total_txt = hub2.get_node("%TotalAcorns").text
			hub_badge_txt = hub2.get_node("%Badges").text
		_check("the hub renders the fixture totals 01:05 / 12 / 2",
			hub_ok and hub_best_txt == "BEST TIME: 01:05" and hub_total_txt == "TOTAL ACORNS: 12"
			and hub_badge_txt == "BADGES: 2",
			"best='%s' total='%s' badges='%s'" % [hub_best_txt, hub_total_txt, hub_badge_txt])
		# No extra title card on the way home: the return lands on a bare hub.
		_check("the park return lands on a bare hub - no title card",
			hub_ok and get_tree().get_first_node_in_group("title") == null,
			"title=%s" % str(get_tree().get_first_node_in_group("title")))
	# R0-E2: registry screen behavior probes (restores all state it touches).
	await _run_e2_probes()

	# R0-E1: let the audio server reap every playback the teardown stopped.
	# Stopping a cue only marks it; the server drops it on a later mix tick,
	# and exiting within a few milliseconds of the park's destruction used to
	# beat that reaping, leaking one AudioStreamPlaybackWAV (alert.wav) at
	# exit. A bounded wall-clock wait makes the shutdown deterministic; it
	# touches no gameplay state and asserts nothing.
	await get_tree().create_timer(0.5).timeout
	print("SELFTEST %s  (%d checks, %d failures)" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	# Release any cue still fading before the tree goes away: Godot checks the
	# resource cache after freeing the tree, and a live playback shows up as a
	# leaked AudioStreamWAV. One frame lets the mixer drop the playback.
	for sfx_node in get_tree().root.find_children("*", "Sfx", true, false):
		sfx_node.stop_all()
	# A stopped playback is only released when the audio server next mixes, and
	# headless frames are far shorter than one mix block; wait real time.
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0 if _failures == 0 else 1)


## Rect overlap helper for the placement probe: strict overlap - touching
## edges do not count.
func _rects_overlap(a: Rect2, b: Rect2) -> bool:
	return a.end.x > b.position.x and b.end.x > a.position.x \
		and a.end.y > b.position.y and b.end.y > a.position.y


func _click_hub_play(button: Button) -> void:
	var center := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.global_position = center
		event.pressed = down
		button.get_viewport().push_input(event, true)


## V1 illustrated-hub probe contract. Stable scene-node hooks the illustrated
## hub must keep, with the texture bindings asserted here. Every binding is a
## resource_path under Art.ROOT (res://assets/pilot/):
##   Backdrop     TextureRect, full-viewport key art: keyart/key_art_1920x1080.png
##   %TitleArt    TextureRect wordmark: ui/hub_wordmark.png, carrying
##                accessibility_name == "SNEAKY MAXUN" as its text equivalent
##   %ClockIcon   TextureRect stat icon: ui/icon_clock.png
##   %AcornIcon   TextureRect stat icon: ui/icon_acorn.png
##   %BadgeIcon   TextureRect stat icon: ui/icon_badge.png
##   %StatsPlate  Container enclosing the three icon+label rows
##   %PlayButton  Button (frozen R0-A hook), at least 48 px per axis, with its
##                own focus and pressed stylebox overrides distinct from normal
##   %BestTime / %TotalAcorns / %Badges  Labels (frozen R0-A hooks)
## Every decorative layer must be MOUSE_FILTER_IGNORE, so a real pointer press
## falls through the art and only %PlayButton consumes it. The probe copy's
## play_requested routing handler is already disconnected by the legacy probe,
## so these clicks never save or route; the live-hub press below is the one
## that exercises the real save-before-route contract.
func _probe_illustrated_hub(hub: Control, seeded: Dictionary) -> void:
	var bindings := {
		"Backdrop": "keyart/key_art_1920x1080.png", "%TitleArt": "ui/hub_wordmark.png",
		"%ClockIcon": "ui/icon_clock.png", "%AcornIcon": "ui/icon_acorn.png",
		"%BadgeIcon": "ui/icon_badge.png",
	}
	var bindings_ok := true
	for path: String in bindings:
		var art := hub.get_node_or_null(path) as TextureRect
		bindings_ok = art != null and art.texture != null and art.visible \
			and art.texture.resource_path == Art.ROOT + bindings[path] \
			and art.mouse_filter == Control.MOUSE_FILTER_IGNORE and bindings_ok
	_check("hub binds the five visible, input-transparent art textures", bindings_ok)
	var play := hub.get_node("%PlayButton") as Button
	var title := hub.get_node_or_null("%TitleArt") as TextureRect
	_check("illustrated title has an accessible text equivalent",
		title != null and title.accessibility_name == "SNEAKY MAXUN")
	_check("PLAY is focusable, with separate focus and pressed styles",
		play.focus_mode == Control.FOCUS_ALL and not play.disabled
		and play.has_theme_stylebox_override("focus")
		and play.has_theme_stylebox_override("pressed")
		and play.get_theme_stylebox("normal") != play.get_theme_stylebox("pressed"))
	for size in [Vector2i(1280, 720), Vector2i(1280, 854)]:
		hub.get_window().size = size
		for profile_name in ["empty", "seeded"]:
			Globals.profile = SaveStore.blank() if profile_name == "empty" else seeded
			hub.refresh_totals()
			await get_tree().process_frame
			await get_tree().process_frame
			var view := hub.get_viewport().get_visible_rect()
			var play_rect := play.get_global_rect()
			var backdrop := hub.get_node("Backdrop") as Control
			var plate := hub.get_node_or_null("%StatsPlate") as Control
			var reasons: PackedStringArray = []
			if not view.size.is_equal_approx(Vector2(size)):
				reasons.append("viewport %s is not %s" % [str(view.size), str(Vector2(size))])
			if not view.encloses(play_rect):
				reasons.append("PLAY is clipped: %s" % str(play_rect))
			if not backdrop.get_global_rect().encloses(view):
				reasons.append("backdrop does not cover the viewport")
			if play_rect.size.x < 48.0 or play_rect.size.y < 48.0:
				reasons.append("PLAY is below 48 px per axis: %s" % str(play_rect.size))
			if title == null:
				reasons.append("missing the %TitleArt hook")
			if plate == null:
				reasons.append("missing the %StatsPlate hook")
			if title != null and plate != null:
				var title_rect := title.get_global_rect()
				var plate_rect := plate.get_global_rect()
				if not view.encloses(title_rect):
					reasons.append("title is clipped: %s" % str(title_rect))
				if not view.encloses(plate_rect):
					reasons.append("stats plate is clipped: %s" % str(plate_rect))
				if title_rect.end.y > play_rect.position.y:
					reasons.append("title is not above PLAY")
				if play_rect.end.y > plate_rect.position.y:
					reasons.append("PLAY is not above the stats plate")
				for layer in [["%TitleArt", "%PlayButton"], ["%TitleArt", "%StatsPlate"],
						["%PlayButton", "%StatsPlate"]]:
					var layer_a := hub.get_node_or_null(layer[0]) as Control
					var layer_b := hub.get_node_or_null(layer[1]) as Control
					if layer_a != null and layer_b != null \
							and _rects_overlap(layer_a.get_global_rect(), layer_b.get_global_rect()):
						reasons.append("%s overlaps %s" % [layer[0], layer[1]])
				var last_bottom := plate_rect.position.y
				for pair in [["%ClockIcon", "%BestTime"], ["%AcornIcon", "%TotalAcorns"],
						["%BadgeIcon", "%Badges"]]:
					var icon := hub.get_node_or_null(pair[0]) as TextureRect
					var label := hub.get_node(pair[1]) as Label
					var label_rect := label.get_global_rect()
					var icon_rect := icon.get_global_rect() if icon != null else Rect2()
					if icon == null:
						reasons.append("missing the %s hook" % pair[0])
					elif not icon_rect.has_area():
						reasons.append("%s has no laid-out area" % pair[0])
					if not label_rect.has_area():
						reasons.append("%s has no laid-out area" % pair[1])
					if icon != null:
						if not plate_rect.encloses(icon_rect.merge(label_rect)):
							reasons.append("the %s row escapes the stats plate" % pair[0])
						if icon_rect.end.x > label_rect.position.x:
							reasons.append("%s is not left of %s" % [pair[0], pair[1]])
						if minf(icon_rect.position.y, label_rect.position.y) < last_bottom:
							reasons.append("the %s row overlaps the row above" % pair[0])
						if _rects_overlap(icon_rect, label_rect):
							reasons.append("%s overlaps its own %s label" % [pair[0], pair[1]])
						if label_rect.size.x < label.get_minimum_size().x:
							reasons.append("%s is narrower than its minimum width" % pair[1])
					last_bottom = maxf(icon_rect.end.y, label_rect.end.y)
			_check("illustrated hub fits %s at %s with a usable PLAY target" % [profile_name, size],
				reasons.is_empty(), "viewport=%s play=%s%s" % [view, play_rect,
					"" if reasons.is_empty() else "; " + "; ".join(reasons)])
		var presses := [0]
		var count_press := func() -> void: presses[0] += 1
		play.pressed.connect(count_press)
		_click_hub_play(play)
		play.pressed.disconnect(count_press)
		_check("the illustrated hub receives a PLAY click at %s" % str(size), presses[0] == 1)


## R0-E2 geometry helper: one action target must measure >=48px on both axes
## and sit fully inside the viewport rect. Uses the real GUI rect (layout),
## never custom_minimum_size, so the hit target is what the player can click.
func _e2_button_ok(btn: Node, vp_rect: Rect2) -> bool:
	if btn == null or not (btn is Control):
		return false
	var c := btn as Control
	if not c.is_visible_in_tree():
		return false
	var r := c.get_global_rect()
	return r.size.x >= 48.0 and r.size.y >= 48.0 \
		and r.position.x >= vp_rect.position.x and r.position.y >= vp_rect.position.y \
		and r.end.x <= vp_rect.end.x and r.end.y <= vp_rect.end.y


## R0-E2 geometry helper: the three hub action targets must each be valid and
## pairwise non-overlapping, so every target centre is exclusively hittable.
func _e2_targets_ok(play: Node, journal: Node, badges: Node, vp_rect: Rect2) -> bool:
	if not _e2_button_ok(play, vp_rect) or not _e2_button_ok(journal, vp_rect) \
			or not _e2_button_ok(badges, vp_rect):
		return false
	var rp := (play as Control).get_global_rect()
	var rj := (journal as Control).get_global_rect()
	var rb := (badges as Control).get_global_rect()
	return not _rects_overlap(rp, rj) and not _rects_overlap(rp, rb) \
		and not _rects_overlap(rj, rb)


## R0-E2: Journal + Badge Registry screen behavior probes. Drives the real
## %JournalButton / %BadgeRegistryButton / %RegistryBackButton through their
## normal pressed->view path and asserts rows, focus, visibility, refresh on
## reopen, and the side-effect-free contract (no scene switch, no routing, no
## profile mutation, no file writes). OS-level coordinate input is unavailable
## headless (Viewport.push_input and Input.parse_input_event do not drive GUI
## hit-testing in this engine build), so the geometry hit-test contract is
## proven with real GUI rects on the live hub instead of synthetic clicks.
## Every piece of state touched here is restored before returning.
func _run_e2_probes() -> void:
	var e2_prev_profile: Dictionary = Globals.profile
	var e2_prev_path := Globals.profile_path
	var e2_prev_size := get_window().size

	# (A) The registry is a hub-only view: the park scene graph must not declare
	#     it. Instantiate WITHOUT entering the tree (no _ready side effects) and
	#     traverse the real node graph - structural inspection, not a source grep.
	var e2_park = load(FALLBACK_SCENE).instantiate()
	var e2_park_hits: Array[String] = []
	var e2_park_stack: Array[Node] = [e2_park]
	while not e2_park_stack.is_empty():
		var pn: Node = e2_park_stack.pop_back()
		var lname := pn.name.to_lower()
		if "registry" in lname or "journal" in lname or "badge" in lname:
			e2_park_hits.append(pn.name)
		for pc in pn.get_children():
			e2_park_stack.push_back(pc)
	e2_park.free()
	_check("the park scene declares no registry screen", e2_park_hits.is_empty(),
		"hits=%s" % str(e2_park_hits))

	# Snapshot the live profile file's on-disk state before any registry cycle so
	# the no-write guarantee can be proven against bytes, mtime and sidecars.
	var e2_orig_path := e2_prev_path
	var e2_orig_exists := FileAccess.file_exists(e2_orig_path)
	var e2_orig_mtime := FileAccess.get_modified_time(e2_orig_path) if e2_orig_exists else 0
	var e2_orig_size := 0
	if e2_orig_exists:
		var e2_ofa := FileAccess.open(e2_orig_path, FileAccess.READ)
		if e2_ofa != null:
			e2_orig_size = e2_ofa.get_length()
			e2_ofa.close()
	var e2_orig_tmp := FileAccess.file_exists(e2_orig_path + ".tmp")
	var e2_orig_old := FileAccess.file_exists(e2_orig_path + ".old")
	var e2_orig_corrupt := FileAccess.file_exists(e2_orig_path + ".corrupt")

	# (B) Detached hub: drive the real buttons through the pressed signal.
	Globals.profile = SaveStore.blank()
	var e2_fixture_path := "user://e2_probe_fixture.json"
	if FileAccess.file_exists(e2_fixture_path):
		DirAccess.remove_absolute(e2_fixture_path)
	Globals.profile_path = e2_fixture_path
	var e2_hub: Control = HubScene.instantiate()
	add_child(e2_hub)
	await get_tree().process_frame
	await get_tree().process_frame
	var e2_journal_btn := e2_hub.get_node_or_null("%JournalButton")
	var e2_badges_btn := e2_hub.get_node_or_null("%BadgeRegistryButton")
	var e2_panel := e2_hub.get_node_or_null("%RegistryPanel")
	var e2_back := e2_hub.get_node_or_null("%RegistryBackButton")
	var e2_center := e2_hub.get_node_or_null("%Center")
	var e2_title := e2_hub.get_node_or_null("%RegistryTitle")
	var e2_count := e2_hub.get_node_or_null("%RegistryCount")
	var e2_rows := e2_hub.get_node_or_null("%RowList")
	var e2_nodes_ok := e2_journal_btn != null and e2_badges_btn != null \
		and e2_panel != null and e2_back != null and e2_title != null \
		and e2_count != null and e2_rows != null
	_check("the hub carries two secondary buttons and one reusable panel",
		e2_nodes_ok and (e2_journal_btn as Button).text == "JOURNAL" \
		and (e2_badges_btn as Button).text == "BADGES" \
		and (e2_back as Button).text == "BACK TO HUB",
		"journal=%s badges=%s back=%s" % [str(e2_journal_btn != null),
		str(e2_badges_btn != null), str(e2_back != null)])

	# Default state: panel closed, hub column visible.
	_check("the registry panel starts closed over a visible hub",
		e2_nodes_ok and not e2_panel.visible and e2_center.visible,
		"panel_vis=%s center_vis=%s" % [str(e2_panel != null and e2_panel.visible),
		str(e2_center != null and e2_center.visible)])

	# Fresh profile: the journal opens at 0 / 6 DISCOVERED with six generic rows.
	if e2_journal_btn != null:
		e2_journal_btn.emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame
	var e2_fresh_count := ""
	if e2_count != null:
		e2_fresh_count = e2_count.text
	var e2_fresh_rows: Array[String] = []
	if e2_rows != null:
		for rc in e2_rows.get_children():
			if rc is Label:
				e2_fresh_rows.append((rc as Label).text)
	var e2_fresh_generic := true
	for r in e2_fresh_rows:
		if r != "Undiscovered acorn":
			e2_fresh_generic = false
	_check("a fresh profile opens the journal at 0 / 6 DISCOVERED with six generic rows",
		e2_nodes_ok and e2_fresh_count == "0 / 6 DISCOVERED" \
		and e2_fresh_rows.size() == 6 and e2_fresh_generic,
		"count='%s' rows=%s" % [e2_fresh_count, str(e2_fresh_rows)])

	# Opening the journal focuses BACK and hides the hub column, so the hub is
	# taken out of focus and input rather than left interactive underneath.
	_check("opening the journal focuses BACK and hides the hub column",
		e2_nodes_ok and e2_back.has_focus() and not e2_center.visible and e2_panel.visible,
		"back_focus=%s center_vis=%s panel_vis=%s" % [str(e2_back != null and e2_back.has_focus()),
		str(e2_center != null and e2_center.visible), str(e2_panel != null and e2_panel.visible)])

	# BACK TO HUB restores the hub and refocuses the invoking button.
	if e2_back != null:
		e2_back.emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("BACK TO HUB restores the hub and refocuses the invoking button",
		e2_nodes_ok and e2_center.visible and not e2_panel.visible and e2_journal_btn.has_focus(),
		"center_vis=%s panel_vis=%s journal_focus=%s" % [str(e2_center != null and e2_center.visible),
		str(e2_panel != null and e2_panel.visible), str(e2_journal_btn != null and e2_journal_btn.has_focus())])

	# Refresh on reopen: seed the journal, reopen, and the view rebuilds from the
	# live profile (2 / 6) instead of showing the stale fresh counts.
	Globals.profile["journal"] = ["acorn:0", "acorn:3"]
	if e2_journal_btn != null:
		e2_journal_btn.emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame
	var e2_seeded_count := ""
	if e2_count != null:
		e2_seeded_count = e2_count.text
	var e2_seeded_labels: Array[String] = []
	if e2_rows != null:
		for rc2 in e2_rows.get_children():
			if rc2 is Label:
				e2_seeded_labels.append((rc2 as Label).text)
	_check("reopening the journal after a profile change rebuilds from the live profile",
		e2_nodes_ok and e2_seeded_count == "2 / 6 DISCOVERED" \
		and e2_seeded_labels.size() == 6 and e2_seeded_labels[0] == "Acorn 1" \
		and e2_seeded_labels[3] == "Acorn 4",
		"count='%s' labels=%s" % [e2_seeded_count, str(e2_seeded_labels)])
	if e2_back != null:
		e2_back.emit_signal("pressed")
	await get_tree().process_frame

	# Seeded badges: the earned name renders, locked rows render generic
	# placeholders, and the title switches to BADGE REGISTRY.
	Globals.profile["badges"] = ["first_pickup"]
	if e2_badges_btn != null:
		e2_badges_btn.emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame
	var e2_badge_count := ""
	if e2_count != null:
		e2_badge_count = e2_count.text
	var e2_title_text := ""
	if e2_title != null:
		e2_title_text = e2_title.text
	var e2_badge_labels: Array[String] = []
	if e2_rows != null:
		for rc3 in e2_rows.get_children():
			if rc3 is Label:
				e2_badge_labels.append((rc3 as Label).text)
	_check("the registry view switches to badges with earned names and locked placeholders",
		e2_nodes_ok and e2_title_text == "BADGE REGISTRY" and e2_badge_count == "1 / 6 EARNED" \
		and e2_badge_labels.size() == 6 and e2_badge_labels[0] == "First acorn" \
		and e2_badge_labels[1] == "Locked badge",
		"title='%s' count='%s' labels=%s" % [e2_title_text, e2_badge_count, str(e2_badge_labels)])

	# Leak scan: no locked badge name or id may enter any panel node or tooltip.
	var e2_panel_text := ""
	if e2_panel != null:
		var e2_text_stack: Array[Node] = [e2_panel]
		while not e2_text_stack.is_empty():
			var tn: Node = e2_text_stack.pop_back()
			if tn is Label:
				e2_panel_text += (tn as Label).text + "\n"
			elif tn is Button:
				e2_panel_text += (tn as Button).text + "\n"
			if tn is Control and not (tn as Control).tooltip_text.is_empty():
				e2_panel_text += (tn as Control).tooltip_text + "\n"
			for tc in tn.get_children():
				e2_text_stack.push_back(tc)
	var e2_earned_now: Array = Globals.profile.get("badges", [])
	var e2_leak_hits: Array[String] = []
	for bid in Progress.BADGE_NAMES:
		if not (bid in e2_earned_now):
			var bname := str(Progress.BADGE_NAMES[bid])
			if bname in e2_panel_text:
				e2_leak_hits.append("name:" + bname)
			if bid in e2_panel_text:
				e2_leak_hits.append("id:" + bid)
	_check("locked badge names and ids never enter the registry panel",
		e2_leak_hits.is_empty(), "leaks=%s" % str(e2_leak_hits))

	# BACK from the registry refocuses the BADGES button (the last invoker).
	if e2_back != null:
		e2_back.emit_signal("pressed")
	await get_tree().process_frame
	_check("BACK TO HUB from the registry refocuses the BADGES button",
		e2_nodes_ok and e2_badges_btn.has_focus() and e2_center.visible and not e2_panel.visible,
		"badges_focus=%s" % str(e2_badges_btn != null and e2_badges_btn.has_focus()))

	# No file writes: the isolated fixture stays absent and the live profile
	# file is byte/mtime/sidecar invariant across every cycle above.
	var e2_orig_mtime_after := FileAccess.get_modified_time(e2_orig_path) \
		if FileAccess.file_exists(e2_orig_path) else 0
	var e2_orig_size_after := 0
	if FileAccess.file_exists(e2_orig_path):
		var e2_ofa2 := FileAccess.open(e2_orig_path, FileAccess.READ)
		if e2_ofa2 != null:
			e2_orig_size_after = e2_ofa2.get_length()
			e2_ofa2.close()
	_check("the registry cycle writes no file and leaves the live profile untouched",
		not FileAccess.file_exists(e2_fixture_path) \
		and FileAccess.file_exists(e2_orig_path) == e2_orig_exists \
		and e2_orig_mtime_after == e2_orig_mtime and e2_orig_size_after == e2_orig_size \
		and FileAccess.file_exists(e2_orig_path + ".tmp") == e2_orig_tmp \
		and FileAccess.file_exists(e2_orig_path + ".old") == e2_orig_old \
		and FileAccess.file_exists(e2_orig_path + ".corrupt") == e2_orig_corrupt,
		"fixture=%s mtime %d->%d size %d->%d" % [str(FileAccess.file_exists(e2_fixture_path)),
		e2_orig_mtime, e2_orig_mtime_after, e2_orig_size, e2_orig_size_after])

	# Clean up the detached hub before touching the live scene.
	remove_child(e2_hub)
	e2_hub.free()

	# (C) Live hub: real current-scene identity, geometry and no routing.
	var e2_live := get_tree().current_scene
	var e2_live_journal: Node = null
	var e2_live_badges: Node = null
	var e2_live_panel: Node = null
	var e2_live_back: Node = null
	var e2_live_play: Node = null
	if e2_live != null:
		e2_live_journal = e2_live.get_node_or_null("%JournalButton")
		e2_live_badges = e2_live.get_node_or_null("%BadgeRegistryButton")
		e2_live_panel = e2_live.get_node_or_null("%RegistryPanel")
		e2_live_back = e2_live.get_node_or_null("%RegistryBackButton")
		e2_live_play = e2_live.get_node_or_null("%PlayButton")
	var e2_live_ok := e2_live_journal != null and e2_live_badges != null \
		and e2_live_panel != null and e2_live_back != null
	_check("the live hub carries the registry contract", e2_live_ok,
		"journal=%s badges=%s panel=%s back=%s" % [str(e2_live_journal != null),
		str(e2_live_badges != null), str(e2_live_panel != null), str(e2_live_back != null)])

	var e2_view := get_viewport()
	var e2_win := get_window()
	var e2_vp_rect: Rect2

	# Geometry at 1280x720 (panel closed): every hub target >=48px, in bounds,
	# pairwise non-overlapping.
	e2_win.size = Vector2i(1280, 720)
	await get_tree().process_frame
	await get_tree().process_frame
	e2_vp_rect = e2_view.get_visible_rect()
	var e2_geo_720 := _e2_targets_ok(e2_live_play, e2_live_journal, e2_live_badges, e2_vp_rect)
	_check("the hub targets hold >=48px in-bounds non-overlapping rects at 1280x720",
		e2_live_ok and e2_geo_720, "geo720=%s" % str(e2_geo_720))

	# Open the panel on the live hub and confirm the scene identity is stable.
	if e2_live_journal != null:
		e2_live_journal.emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame
	var e2_scene_after_open := get_tree().current_scene
	_check("open and back keep the current scene stable with no routing",
		e2_live_ok and e2_scene_after_open == e2_live and e2_live != null \
		and e2_live.scene_file_path == HUB_SCENE and e2_live_panel.visible,
		"same=%s path=%s panel_vis=%s" % [str(e2_scene_after_open == e2_live),
		str(e2_live.scene_file_path) if e2_live != null else "null",
		str(e2_live_panel != null and e2_live_panel.visible)])

	# BACK geometry while the panel is open, then close and re-verify identity.
	var e2_back_geo := _e2_button_ok(e2_live_back, e2_vp_rect)
	_check("the open panel keeps BACK >=48px in-bounds at 1280x720",
		e2_live_ok and e2_back_geo, "back_geo=%s" % str(e2_back_geo))
	if e2_live_back != null:
		e2_live_back.emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame

	# Geometry at 1280x854 (panel closed), then the open-panel BACK target.
	e2_win.size = Vector2i(1280, 854)
	await get_tree().process_frame
	await get_tree().process_frame
	e2_vp_rect = e2_view.get_visible_rect()
	var e2_geo_854 := _e2_targets_ok(e2_live_play, e2_live_journal, e2_live_badges, e2_vp_rect)
	_check("the hub targets hold >=48px in-bounds non-overlapping rects at 1280x854",
		e2_live_ok and e2_geo_854, "geo854=%s" % str(e2_geo_854))
	if e2_live_journal != null:
		e2_live_journal.emit_signal("pressed")
	await get_tree().process_frame
	await get_tree().process_frame
	var e2_back_geo_854 := _e2_button_ok(e2_live_back, e2_vp_rect)
	_check("the open panel keeps BACK >=48px in-bounds at 1280x854",
		e2_live_ok and e2_back_geo_854, "back_geo854=%s" % str(e2_back_geo_854))
	if e2_live_back != null:
		e2_live_back.emit_signal("pressed")
	await get_tree().process_frame

	# Restore the window size and the profile state the shutdown settle expects.
	e2_win.size = e2_prev_size
	await get_tree().process_frame
	Globals.profile = e2_prev_profile
	Globals.profile_path = e2_prev_path


## Opt-in, read-only second-launch proof (--selftest-resume): boots the real
## scene with the real XDG data home and asserts the hub renders what the
## copied fixture already holds on disk. No profile swap, no routing, no
## writes - exit nonzero on any failure.
func _run_resume() -> void:
	var frames := 0
	while frames < 240 and (get_tree().current_scene == null
			or (get_tree().current_scene as Node).scene_file_path != HUB_SCENE):
		await get_tree().process_frame
		frames += 1
	var hub: Node = get_tree().current_scene
	var failures := 0
	if hub == null or hub.scene_file_path != HUB_SCENE:
		print("SELFTEST-RESUME FAIL: no hub scene after %d frames (got %s)" % [frames, str(hub)])
		failures += 1
	else:
		var best_txt: String = hub.get_node("%BestTime").text
		var total_txt: String = hub.get_node("%TotalAcorns").text
		var badge_txt: String = hub.get_node("%Badges").text
		if best_txt != "BEST TIME: 01:05" or total_txt != "TOTAL ACORNS: 12" or badge_txt != "BADGES: 2":
			print("SELFTEST-RESUME FAIL: hub shows best='%s' total='%s' badges='%s', expected 01:05 / 12 / 2"
				% [best_txt, total_txt, badge_txt])
			failures += 1
		else:
			print("SELFTEST-RESUME PASS: hub booted from disk in %d frames: %s / %s / %s"
				% [frames, best_txt, total_txt, badge_txt])
		if get_tree().get_first_node_in_group("title") != null:
			print("SELFTEST-RESUME FAIL: a title card appeared on boot")
			failures += 1
	for sfx_node in get_tree().root.find_children("*", "Sfx", true, false):
		sfx_node.stop_all()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0 if failures == 0 else 1)