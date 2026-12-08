extends CharacterBody2D
class_name ParkGuard
## Park ranger with a patrolling route and a cone of vision.
## Feeding the shared Globals.alert meter keeps all guards in sync.

## Cone fill strength, measured against the lawn rather than guessed.
const CONE_FILL_CALM := 0.45
const CONE_FILL_ALERT := 0.58
const CONE_FILL_CALM_Y := 0.24
const CONE_FILL_ALERT_Y := 0.48
const BASE_VIEW_RANGE := 300.0
## Dusk sight multiplier. The clock must be felt, not just seen.
const DUSK_SIGHT := 1.18


## Sight for a given phase, so static helpers and tests can ask without a node.
static func sight_for(phase: String) -> float:
	return BASE_VIEW_RANGE * (DUSK_SIGHT if phase == "dusk" else 1.0)


func _range() -> float:
	return sight_for(Globals.day_phase)
const FOV := deg_to_rad(72.0)
const PATROL_SPEED := 82.0
const CHASE_SPEED := 118.0

var waypoints: Array = []
var _spawn_pos := Vector2.ZERO
var wp_index := 0
var wait_time := 0.0
var facing := Vector2.RIGHT
var seen := false
var _last_distance := 9999.0
var _trail := PackedVector2Array()
var _trail_half := 56.0
var _shadow: Node2D = null
var _sprite: AnimatedSprite2D


func _ready() -> void:
	add_to_group("guards")
	collision_layer = 4
	collision_mask = 1
	# Above the scenery overlay (8): a guard or its cone must never be hidden.
	z_index = 10

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 15.0
	shape.shape = circle
	add_child(shape)
	rotation = facing.angle()

	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = Art.ranger_frames()
	_sprite.centered = false
	_sprite.scale = Vector2(0.82, 0.82)
	_sprite.top_level = true
	_sprite.z_as_relative = false
	_sprite.z_index = 5
	add_child(_sprite)
	_sprite.global_position = global_position + Vector2(-66, -93)
	_sprite.play("walk_down")

	# Same grounding as the player: the lawn must not have a floating ranger.
	# top_level, because this node rotates to face his patrol and a child shadow
	# would orbit his feet instead of staying flat on the ground.
	var frame_tex := _sprite.sprite_frames.get_frame_texture("walk_down", 0)
	var body := frame_tex.get_size() * _sprite.scale if frame_tex != null else Vector2(64, 64)
	var foot_size: Vector2 = preload("res://scripts/contact_shadow.gd").size_for(body)
	var shadow: Node2D = preload("res://scripts/contact_shadow.gd").make(foot_size.x, foot_size.y, 0.5)
	if shadow != null:
		shadow.top_level = true
		shadow.z_as_relative = false
		shadow.z_index = 4
		add_child(shadow)
		_shadow = shadow
	_spawn_pos = global_position


func _physics_process(delta: float) -> void:
	if Globals.phase in ["won", "caught"]:
		seen = false
		velocity = Vector2.ZERO
		_update_sprite()
		queue_redraw()
		return

	if Globals.debug_freeze:
		# Reproducible captures: same spot, same facing, calm cone.
		if Globals.debug_conecheck:
			facing = Vector2.DOWN
			# The freeze returns before the movement pass rotates the node, so
			# set the rotation here or the wedge keeps pointing his patrol way.
			rotation = facing.angle()
		global_position = _spawn_pos
		# The freeze returns before the awareness pass, so _last_distance would
		# stay at its 9999 default and every frozen wedge would sit at the 15%
		# floor: the regular park captures read as an empty lawn because the
		# cone was drawn at a sixth of its true strength. Pin the fill to the
		# real player distance in BOTH freeze modes - conecheck judges the pose
		# at its 150 px reference, the regular capture at the honest distance
		# from the spawn pose. Patrol, spawn, pose and collision are untouched;
		# only the drawn fill follows the number the awareness pass would give.
		if Globals.debug_conecheck:
			_last_distance = 150.0
		else:
			var freeze_player = get_tree().get_first_node_in_group("player")
			if freeze_player != null:
				_last_distance = global_position.distance_to(
					freeze_player.global_position)
		velocity = Vector2.ZERO
		seen = false
		_update_sprite()
		queue_redraw()
		return

	var player = get_tree().get_first_node_in_group("player")
	seen = false
	if player != null and player.invuln <= 0.0:
		seen = _can_see(player)
		_last_distance = global_position.distance_to(player.global_position)

	if seen:
		var closeness := clampf(1.0 - _last_distance / _range(), 0.0, 1.0)
		Globals.alert = minf(1.0, Globals.alert + delta * (0.55 + 0.75 * closeness))
	# Decay is applied once by the game when no guard sees the player.

	# Stare down a spotted target, otherwise walk the route.
	if seen and Globals.alert > 0.3 and player != null:
		var to_player: Vector2 = player.global_position - global_position
		facing = to_player.normalized()
		# Alert starts at 0.3, so a bare multiply made a guard slower than its
		# own patrol the moment it spotted you. Floor it just above patrol pace.
		var rush := lerpf(PATROL_SPEED * 1.08, CHASE_SPEED, clampf(Globals.alert, 0.0, 1.0))
		velocity = facing * rush
	else:
		_patrol(delta)

	rotation = facing.angle()
	move_and_slide()
	_update_sprite()
	queue_redraw()


func _update_sprite() -> void:
	if _sprite == null:
		return
	_sprite.global_position = global_position + Vector2(-66, -93)
	_sprite.rotation = 0.0
	if _shadow != null:
		# Stays flat on the lawn while the node rotates to face his patrol.
		_shadow.global_position = global_position + Vector2(0, 38)
	var dir := Art.dir_from(facing)
	var state := "alert" if (seen or Globals.alert > 0.3) else "walk"
	var anim := "%s_%s" % [state, dir]
	if _sprite.animation != anim:
		_sprite.play(anim)
	if state == "walk" and velocity.length() < 5.0:
		_sprite.pause()
		_sprite.frame = 0
	elif not _sprite.is_playing():
		_sprite.play()


func _patrol(delta: float) -> void:
	if waypoints.is_empty():
		velocity = Vector2.ZERO
		return
	var target: Vector2 = waypoints[wp_index]
	var to_target := target - global_position
	if to_target.length() < 10.0:
		velocity = Vector2.ZERO
		wait_time += delta
		if wait_time >= 1.1:
			wait_time = 0.0
			wp_index = (wp_index + 1) % waypoints.size()
	else:
		facing = to_target.normalized()
		velocity = facing * PATROL_SPEED


## Half-angle the wedge is actually drawn at: it must match `_can_see`, which
## narrows the arc while the player crouches, or the outer edges lie.
func drawn_half_angle() -> float:
	var player = get_tree().get_first_node_in_group("player")
	return FOV * (0.75 if player != null and player.sneak else 1.0) * 0.5


## Cones are a readability aid, not scenery: they thin out when the ranger is
## far from Maxun, so the park does not sit under a flat wash of yellow.
static func cone_visibility(distance: float, sight: float = BASE_VIEW_RANGE) -> float:
	return clampf(1.6 - distance / (sight * 1.7), 0.15, 1.0)


func _can_see(player) -> bool:
	var to_player: Vector2 = player.global_position - global_position
	var distance := to_player.length()
	var sight := _range()
	if distance > sight:
		return false
	if distance < 0.001:
		return true

	# Crouching narrows the cone a little; bushes hide unless the guard is on top of you.
	var cone := FOV * (0.75 if player.sneak else 1.0)
	if absf(facing.angle_to(to_player)) > cone * 0.5:
		return false
	if player.is_hidden and distance > 65.0:
		return false

	var space := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(global_position, player.global_position, 1)
	var hit := space.intersect_ray(query)
	return hit.is_empty()


## Calm patrols stay subtle; exposure restores the stronger warning treatment.
func vision_opacity() -> Vector2:
	var urgency := clampf(Globals.alert, 0.0, 1.0)
	# The calm floor has to be visible on sunlit grass: the player must be able to
	# read where a relaxed ranger can see without the cone shouting.
	# Chosen by A/B/C, not by taste: Planie saw the same pose at 30/45/55% and
	# picked 45% as "brightest read of danger while grass blade marks and path
	# edges still show through", calling 55% a slab. Below 30% the wash measures
	# only ~3-11/255 against sunlit grass and reads as nothing at all.
	return Vector2(lerpf(CONE_FILL_CALM, CONE_FILL_ALERT, urgency), lerpf(CONE_FILL_CALM_Y, CONE_FILL_ALERT_Y, urgency))


## Radial falloff for the cone fill, sampled at each band's middle and reaching
## almost zero at _range(). A straight linear ramp left a visible seam where
## one band ended and the next began; this curve is smooth and dies out at the
## far edge, so the wedge fades into the lawn instead of stopping.
static func cone_band_falloff(band: int, bands: int) -> float:
	if bands <= 0:
		return 0.0
	var t := (float(band) + 0.5) / float(bands)
	return pow(1.0 - clampf(t, 0.0, 1.0), 1.35)


## Alpha and width of the cone's edge ray. A flat single line disappeared on
## bright grass; contrast has to grow with the threat the player is under.
func cone_edge_ink(urgency: float) -> Vector2:
	var t := clampf((clampf(urgency, 0.0, 1.0) - 0.25) / 0.75, 0.0, 1.0)
	return Vector2(lerpf(0.12, 0.72, t), lerpf(1.5, 3.2, t))


## Alpha of the dark undersweep at a point `along` the ray (0 at the ranger, 1 at
## the tip). Zero while calm, and tapering to nothing so the line never reads as a
## hard edge running the full length of the cone.
## Alpha of the bright sight ray at a point `along` the ray. It thins with range
## so a calm patrol's edge fades into the light instead of drawing a ruler line
## right across the lawn, but it never reaches zero: the cone has to stay legible.
func cone_ray_alpha(urgency: float, along: float) -> float:
	var ink := cone_edge_ink(urgency)
	return ink.x * (1.0 - 0.62 * clampf(along, 0.0, 1.0))


func cone_under_alpha(urgency: float, along: float) -> float:
	var ink := cone_edge_ink(urgency)
	var under := clampf((ink.y - 1.5) / 1.7, 0.0, 1.0)
	return ink.x * 0.55 * under * clampf(1.0 - along, 0.0, 1.0)


## Where the ranger's contact shadow sits, in this node's local space. The node is
## rotated to face along its cone, so the offset has to be un-rotated or the
## shadow swings around the feet as the ranger turns.
func shadow_center(rot: float) -> Vector2:
	return GroundShadow.centre(rot)


func _draw() -> void:
	# Contact shadow first: the ranger stands on the lawn, it does not hover.
	# Same two layers and the same alphas as the player, so every figure in the
	# park is grounded by one recipe.
	GroundShadow.draw_on(self, rotation)
	# Vision cone (local +X points along `facing` because the node is rotated).
	# Drawn as radial bands that fade outward: a flat-filled wedge read as a
	# solid yellow slab covering the park, while light should thin with range.
	var steps := 20
	var bands := 10
	# Match the real detection arc: crouching narrows it in _can_see, so the
	# drawn wedge has to narrow with it or the outer edges lie.
	var half := drawn_half_angle()
	var base_alpha := vision_opacity().x * cone_visibility(_last_distance)
	for b in range(bands):
		var near := _range() * float(b) / float(bands)
		var far := _range() * float(b + 1) / float(bands)
		var a_here := base_alpha * cone_band_falloff(b, bands)
		var poly := PackedVector2Array([
			Vector2(cos(-half), sin(-half)) * near,
			Vector2(cos(half), sin(half)) * near,
			Vector2(cos(half), sin(half)) * far,
			Vector2(cos(-half), sin(-half)) * far,
		])
		draw_colored_polygon(poly, Color(1.0, 0.84, 0.26, a_here))
		# Edge rays so the sight line still reads on busy grass. One pale line
	# vanishes against sunlit lawn, so exposure also buys width plus a dark
	# undersweep: calm patrols stay quiet, a hunting ranger draws a hard edge.
	var ink := cone_edge_ink(Globals.alert)
	for sign in [-1.0, 1.0]:
		var e := Vector2(cos(half * sign), sin(half * sign))
		# The dark undersweep is support for the warning, not a second ray: it
		# eases in from nothing and tapers out along the ray, so it stays near
		# the ranger instead of outrunning the fill all the way to the tip.
		var segs := 5
		for k in segs:
			var from_t := float(k) / segs
			var to_t := float(k + 1) / segs
			var a_mid := cone_under_alpha(Globals.alert, (from_t + to_t) * 0.5)
			if a_mid <= 0.001:
				continue
			draw_line(e * _range() * from_t, e * _range() * to_t,
				Color(0.30, 0.20, 0.04, a_mid), ink.y + 2.4 * (1.0 - to_t))
		for k in segs:
			var from_t := float(k) / segs
			var to_t := float(k + 1) / segs
			draw_line(e * _range() * from_t, e * _range() * to_t,
				Color(1.0, 0.90, 0.40, cone_ray_alpha(Globals.alert, (from_t + to_t) * 0.5)), ink.y)

	# Planie: the cone's outline disappeared where it crossed the tan trail - the
	# one place the fill has almost no contrast. Outline ONLY the stretch that
	# lies over the trail; outlining grass would double every edge and turn a
	# soft sightline into a cartoon wedge.
	if _trail_ref().size() > 0:
		_draw_trail_edge(half)

	if Globals.alert > 0.01:
		var arc_color := Color(1.0, 0.35, 0.20).lerp(Color(1.0, 0.85, 0.2), 1.0 - Globals.alert)
		draw_arc(Vector2.ZERO, 23.0, -PI * 0.5, -PI * 0.5 + TAU * Globals.alert, 32, arc_color, 3.0)


## Faint dark outline on the cone boundary where - and only where - it crosses
## the trail, tapered so it fades in and out instead of ending in a stub.
## The trail is static, so smooth it once on first use. Doing this in _ready
## measurably delayed the first gameplay frame, so it is paid here instead.
func _trail_ref() -> PackedVector2Array:
	if _trail.is_empty():
		var world := get_parent()
		if world != null and world.has_method("path_geometry"):
			_trail = world.path_geometry()
			_trail_half = world.path_corridor_half()
	return _trail


func _draw_trail_edge(half: float) -> void:
	var ink := Color(0.30, 0.20, 0.04)
	# Planie: the outline's ends were hard stubs, because each segment was
	# all-or-nothing and the alpha only varied ACROSS the trail. Sampling the
	# boundary every few pixels lets the ends fade out along their length too.
	for sgn in [-1.0, 1.0]:
		var e := Vector2(cos(half * sgn), sin(half * sgn))
		var n := maxi(2, int(ceil(_range() / EDGE_STEP)))
		var prev := Vector2.ZERO
		for i in n + 1:
			var here := e * _range() * (float(i) / float(n))
			if i > 0:
				_draw_trail_seg(prev, here, ink)
			prev = here
	var m := maxi(2, int(ceil(2.0 * half * _range() / EDGE_STEP)))
	for i in m:
		var a0 := -half + 2.0 * half * float(i) / float(m)
		var a1 := -half + 2.0 * half * float(i + 1) / float(m)
		_draw_trail_seg(Vector2(cos(a0), sin(a0)) * _range(),
			Vector2(cos(a1), sin(a1)) * _range(), ink)


## The ranger's own feet stand on the trail, so the outline would otherwise
## sprout from his boots. Nothing is drawn inside this radius.
const EDGE_CLEAR := 44.0
## How far inside the trail edge the outline fades. Ten pixels was invisible -
## the fade spanned three samples, so the line still looked cut off.
const TRAIL_FEATHER := 22.0
## Boundary sampling step in pixels. Coarser than this and the outline's ends
## step abruptly instead of feathering along the trail edge.
const EDGE_STEP := 4.0


static func near_body(a: Vector2, b: Vector2) -> bool:
	return minf(a.length(), b.length()) < EDGE_CLEAR


func _draw_trail_seg(a: Vector2, b: Vector2, ink: Color) -> void:
	if near_body(a, b):
		return
	var mid := (to_global(a) + to_global(b)) * 0.5
	var a_here := trail_edge_alpha(mid)
	if a_here <= 0.001:
		return
	draw_line(a, b, Color(ink.r, ink.g, ink.b, a_here), 2.5)


## Trail points that can matter to this ranger: any cone point sits within
## _range() of him, so the nearest trail point to it is within
## _range() + corridor of him too. Points outside that are provably beyond the
## corridor, so skipping them cannot change an answer.
var _edge_lo := 0
var _edge_hi := -1
var _edge_at := Vector2(INF, INF)

func _refresh_edge_window() -> void:
	var trail := _trail_ref()
	if trail.is_empty():
		_edge_lo = 0
		_edge_hi = -1
		return
	if _edge_hi >= _edge_lo and _edge_at.distance_squared_to(global_position) < 64.0:
		return
	# 16px of slack covers the 8px of movement allowed before a refresh.
	var reach := _range() + _trail_half + EDGE_STEP + 16.0
	var reach2 := reach * reach
	var lo := -1
	var hi := -1
	for i in trail.size():
		if global_position.distance_squared_to(trail[i]) <= reach2:
			if lo < 0:
				lo = i
			hi = i
	_edge_lo = 0 if lo < 0 else lo
	_edge_hi = -1 if lo < 0 else hi
	_edge_at = global_position


## How strongly the cone boundary may be outlined at a world position: zero on
## grass, strongest over the middle of the trail, faded across the verge.
func trail_edge_alpha(world_p: Vector2) -> float:
	const PEAK := 0.24
	var trail := _trail_ref()
	if trail.is_empty():
		return 0.0
	_refresh_edge_window()
	if _edge_hi < _edge_lo:
		return 0.0
	var d := Geom.dist_to_polyline_range(trail, world_p, _edge_lo, _edge_hi)
	if d >= _trail_half:
		return 0.0
	var inner := _trail_half - TRAIL_FEATHER
	if d <= inner:
		return PEAK
	# maxf, not just the early return above: the ramp itself must never emit a
	# negative alpha if the feather is ever widened past the corridor.
	return maxf(0.0, PEAK * (1.0 - (d - inner) / TRAIL_FEATHER))
