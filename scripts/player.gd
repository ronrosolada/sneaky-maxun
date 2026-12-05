extends CharacterBody2D
class_name SneakyPlayer
## Maxun: top-down movement with a hold-to-sneak stance.
## Keyboard for desktop testing, virtual joystick for Android.

const WALK_SPEED := 235.0
const SNEAK_SPEED := 110.0
const RADIUS := 16.0

var facing := Vector2.RIGHT
var sneak := false
var is_hidden := false
var invuln := 0.0
var camera: Camera2D

var _bob_time := 0.0


func _ready() -> void:
	name = "Player"
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	z_index = 6

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	add_child(camera)


func setup_camera(bounds: Rect2) -> void:
	if camera == null:
		return
	camera.limit_left = int(bounds.position.x)
	camera.limit_top = int(bounds.position.y)
	camera.limit_right = int(bounds.end.x)
	camera.limit_bottom = int(bounds.end.y)


func _physics_process(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	Globals.run_time += delta if Globals.phase in ["collect", "escape"] else 0.0

	if Globals.phase in ["won", "caught"]:
		velocity = Vector2.ZERO
		sneak = false
		queue_redraw()
		return

	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_vec.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_vec.y += 1.0

	if Globals.touch_move.length() > 0.15:
		input_vec = Globals.touch_move

	input_vec = input_vec.limit_length(1.0)
	sneak = Input.is_key_pressed(KEY_SHIFT) or Globals.touch_sneak
	Globals.sneaking = sneak

	var speed := SNEAK_SPEED if sneak else WALK_SPEED
	velocity = input_vec * speed
	move_and_slide()

	if input_vec.length() > 0.12:
		facing = input_vec.normalized()
		_bob_time += delta * (6.0 if sneak else 12.0)

	var game = get_parent()
	if game != null and game.has_method("is_in_bush"):
		var in_bush: bool = game.is_in_bush(global_position)
		is_hidden = in_bush and (sneak or velocity.length() < 20.0)
	else:
		is_hidden = false
	Globals.hidden = is_hidden

	queue_redraw()


func _draw() -> void:
	var bob := sin(_bob_time) * 1.5 if velocity.length() > 5.0 else 0.0
	var body_radius := 14.0 if sneak else 17.0
	var alpha := 0.72 if is_hidden else 1.0
	var body_color := Color(0.43, 0.29, 0.17, alpha)
	if sneak:
		body_color = body_color.darkened(0.18)

	# Drop shadow.
	draw_circle(Vector2(0, 12), 15.0, Color(0.06, 0.10, 0.06, 0.28))

	# Furry body and shoulder tufts.
	draw_circle(Vector2(0, -2 + bob), body_radius, body_color)
	for i in 7:
		var a := TAU * float(i) / 7.0
		var tuft := Vector2(cos(a), sin(a)) * (body_radius - 2.0) + Vector2(0, -2 + bob)
		draw_circle(tuft, 5.0, body_color)

	# Face patch tracks facing direction.
	var face_center := facing * 8.0 + Vector2(0, -4 + bob)
	var face_color := Color(0.72, 0.56, 0.34, alpha)
	draw_circle(face_center, 8.5, face_color)

	var perp := Vector2(-facing.y, facing.x)
	var eye_offset := face_center + facing * 2.0
	draw_circle(eye_offset + perp * 4.0, 1.8, Color(0.08, 0.08, 0.06, alpha))
	draw_circle(eye_offset - perp * 4.0, 1.8, Color(0.08, 0.08, 0.06, alpha))

	# A leaf sprig on the head: harmless Maxun flair.
	draw_line(Vector2(0, -body_radius - 2 + bob), Vector2(6, -body_radius - 12 + bob), Color(0.25, 0.55, 0.25, alpha), 2.0)
	draw_circle(Vector2(7, -body_radius - 13 + bob), 4.0, Color(0.35, 0.68, 0.32, alpha))