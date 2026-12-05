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


func _ready() -> void:
	add_to_group("guards")
	collision_layer = 4
	collision_mask = 1
	z_index = 5

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 15.0
	shape.shape = circle
	add_child(shape)
	rotation = facing.angle()


func _physics_process(delta: float) -> void:
	if Globals.phase in ["won", "caught"]:
		seen = false
		velocity = Vector2.ZERO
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
		velocity = facing * CHASE_SPEED * clampf(Globals.alert, 0.0, 1.0)
	else:
		_patrol(delta)

	rotation = facing.angle()
	move_and_slide()
	queue_redraw()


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


func _draw() -> void:
	# Vision cone (local +X points along `facing` because the node is rotated).
	var cone_color := Color(1.0, 0.85, 0.25, 0.16 + 0.22 * Globals.alert)
	var points := PackedVector2Array([Vector2.ZERO])
	var steps := 18
	for i in range(steps + 1):
		var a := -FOV * 0.5 + FOV * float(i) / float(steps)
		points.append(Vector2(cos(a), sin(a)) * VIEW_RANGE)
	draw_colored_polygon(points, cone_color)
	# Crisp cone edges so the sight line reads on grass.
	var edge_color := Color(1.0, 0.88, 0.35, 0.35 + 0.25 * Globals.alert)
	draw_line(Vector2.ZERO, points[1], edge_color, 2.0)
	draw_line(Vector2.ZERO, points[points.size() - 1], edge_color, 2.0)

	# Body.
	draw_circle(Vector2(0, 4), 15.0, Color(0.10, 0.12, 0.10, 0.28))
	draw_circle(Vector2.ZERO, 15.0, Color(0.20, 0.34, 0.52))
	draw_circle(Vector2(6, 0), 9.0, Color(0.86, 0.72, 0.55))
	# Ranger hat.
	draw_rect(Rect2(1, -11, 14, 4), Color(0.12, 0.20, 0.30))
	draw_rect(Rect2(3, -15, 9, 5), Color(0.16, 0.26, 0.38))

	if Globals.alert > 0.01:
		var arc_color := Color(1.0, 0.35, 0.20).lerp(Color(1.0, 0.85, 0.2), 1.0 - Globals.alert)
		draw_arc(Vector2.ZERO, 23.0, -PI * 0.5, -PI * 0.5 + TAU * Globals.alert, 32, arc_color, 3.0)