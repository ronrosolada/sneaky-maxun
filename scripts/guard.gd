extends CharacterBody2D
class_name ParkGuard
## Park ranger with a patrolling route and a cone of vision.
## Feeding the shared Globals.alert meter keeps all guards in sync.

const VIEW_RANGE := 300.0
const FOV := deg_to_rad(72.0)
const PATROL_SPEED := 82.0
const CHASE_SPEED := 118.0

var waypoints: Array = []
var wp_index := 0
var wait_time := 0.0
var facing := Vector2.RIGHT
var seen := false
var _last_distance := 9999.0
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


func _physics_process(delta: float) -> void:
	if Globals.phase in ["won", "caught"]:
		seen = false
		velocity = Vector2.ZERO
		_update_sprite()
		queue_redraw()
		return

	var player = get_tree().get_first_node_in_group("player")
	seen = false
	if player != null and player.invuln <= 0.0:
		seen = _can_see(player)
		_last_distance = global_position.distance_to(player.global_position)

	if seen:
		var closeness := clampf(1.0 - _last_distance / VIEW_RANGE, 0.0, 1.0)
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
static func cone_visibility(distance: float) -> float:
	return clampf(1.6 - distance / (VIEW_RANGE * 1.7), 0.15, 1.0)


func _can_see(player) -> bool:
	var to_player: Vector2 = player.global_position - global_position
	var distance := to_player.length()
	if distance > VIEW_RANGE:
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
	return Vector2(lerpf(0.13, 0.33, urgency), lerpf(0.16, 0.42, urgency))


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
	return Vector2(0, 30).rotated(-rot)


func _draw() -> void:
	# Contact shadow first: the ranger stands on the lawn, it does not hover.
	# Same two layers and the same alphas as the player, so every figure in the
	# park is grounded by one recipe.
	var base := shadow_center(rotation)
	draw_circle(base, 30.0, Color(0.94, 0.92, 0.74, 0.12))
	draw_circle(base, 20.0, Color(0.06, 0.10, 0.06, 0.26))
	# Vision cone (local +X points along `facing` because the node is rotated).
	# Drawn as radial bands that fade outward: a flat-filled wedge read as a
	# solid yellow slab covering the park, while light should thin with range.
	var steps := 20
	var bands := 7
	# Match the real detection arc: crouching narrows it in _can_see, so the
	# drawn wedge has to narrow with it or the outer edges lie.
	var half := drawn_half_angle()
	var base_alpha := vision_opacity().x * cone_visibility(_last_distance)
	for b in range(bands):
		var near := VIEW_RANGE * float(b) / float(bands)
		var far := VIEW_RANGE * float(b + 1) / float(bands)
		var a_here := base_alpha * (1.0 - float(b) / float(bands) * 0.78)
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
			draw_line(e * VIEW_RANGE * from_t, e * VIEW_RANGE * to_t,
				Color(0.30, 0.20, 0.04, a_mid), ink.y + 2.4 * (1.0 - to_t))
		for k in segs:
			var from_t := float(k) / segs
			var to_t := float(k + 1) / segs
			draw_line(e * VIEW_RANGE * from_t, e * VIEW_RANGE * to_t,
				Color(1.0, 0.90, 0.40, cone_ray_alpha(Globals.alert, (from_t + to_t) * 0.5)), ink.y)

	if Globals.alert > 0.01:
		var arc_color := Color(1.0, 0.35, 0.20).lerp(Color(1.0, 0.85, 0.2), 1.0 - Globals.alert)
		draw_arc(Vector2.ZERO, 23.0, -PI * 0.5, -PI * 0.5 + TAU * Globals.alert, 32, arc_color, 3.0)