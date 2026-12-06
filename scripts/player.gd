extends CharacterBody2D
class_name SneakyPlayer
## Maxun: top-down movement with a hold-to-sneak stance.
## Keyboard for desktop testing, virtual joystick for Android.

const WALK_SPEED := 235.0
const SNEAK_SPEED := 110.0
const RADIUS := 16.0
## Crouch ring must clear the ~88 px body footprint (half-width 44) to be seen.
const CROUCH_RING_RADIUS := 50.0
const CROUCH_RING_WIDTH := 4.0
## Sprite scale: standing base, and the squashed crouch (wider, shorter) pose.
const SPRITE_BASE_SCALE := 0.85
const SPRITE_CROUCH_SCALE := Vector2(0.92, 0.78)

var facing := Vector2.RIGHT
var sneak := false
var is_hidden := false
var invuln := 0.0
var camera: Camera2D
var _sprite: AnimatedSprite2D
var _last_anim := ""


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

	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = Art.maxun_frames()
	_sprite.centered = false
	_sprite.scale = Vector2(SPRITE_BASE_SCALE, SPRITE_BASE_SCALE)
	_sprite.position = Vector2(-80 * _sprite.scale.x, 38.5 - 160 * _sprite.scale.y)
	_sprite.z_index = 1
	add_child(_sprite)
	_play_anim("idle_down")


func setup_camera(bounds: Rect2) -> void:
	if camera == null:
		return
	camera.limit_left = int(bounds.position.x)
	camera.limit_top = int(bounds.position.y)
	camera.limit_right = int(bounds.end.x)
	camera.limit_bottom = int(bounds.end.y)


## Returns the sprite scale for the current stance: a squash while sneaking.
func crouch_squash_scale() -> Vector2:
	if sneak:
		return SPRITE_CROUCH_SCALE
	return Vector2(SPRITE_BASE_SCALE, SPRITE_BASE_SCALE)


func _physics_process(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	Globals.run_time += delta if Globals.phase in ["collect", "escape"] else 0.0

	if Globals.phase in ["won", "caught"]:
		velocity = Vector2.ZERO
		sneak = false
		is_hidden = false
		Globals.sneaking = false
		Globals.hidden = false
		_update_animation(Vector2.ZERO)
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

	var game = get_parent()
	if game != null and game.has_method("is_in_bush"):
		var in_bush: bool = game.is_in_bush(global_position)
		is_hidden = in_bush and (sneak or velocity.length() < 20.0)
	else:
		is_hidden = false
	Globals.hidden = is_hidden

	_update_animation(input_vec)
	queue_redraw()


func _play_anim(anim: String) -> void:
	if _sprite == null or anim == _last_anim:
		return
	_last_anim = anim
	_sprite.play(anim)


func _update_animation(input_vec: Vector2) -> void:
	if _sprite == null:
		return
	# Apply the current stance after input/end-state handling, anchored at the feet.
	_sprite.scale = crouch_squash_scale()
	_sprite.position = Vector2(-80 * _sprite.scale.x, 38.5 - 160 * _sprite.scale.y)
	var moving := input_vec.length() > 0.12
	var dir := Art.dir_from(facing)
	var state := "idle"
	if sneak:
		state = "sneak"
	elif moving:
		state = "walk"
	var anim := "%s_%s" % [state, dir]
	_play_anim(anim)
	if state == "sneak" and not moving:
		_sprite.pause()
		_sprite.frame = 0
	elif not _sprite.is_playing():
		_sprite.play()
	_sprite.modulate.a = 0.72 if is_hidden else 1.0


func _draw() -> void:
	# The character itself is the Planie sprite; keep a soft contact shadow.
	draw_circle(Vector2(0, 30), 30.0, Color(0.94, 0.92, 0.74, 0.12))
	draw_circle(Vector2(0, 30), 20.0, Color(0.06, 0.10, 0.06, 0.26))
	# Crouch cue: a wider, thicker ring sitting outside the body's footprint,
	# so the stance reads on the silhouette. It brightens when fully hidden.
	if sneak:
		var ring := Color(0.58, 0.92, 0.55, 0.85 if is_hidden else 0.70)
		draw_arc(Vector2(0, 30), CROUCH_RING_RADIUS, 0.0, TAU, 48, ring, CROUCH_RING_WIDTH)
	elif is_hidden:
		draw_arc(Vector2(0, 30), CROUCH_RING_RADIUS, 0.0, TAU, 48, Color(0.62, 0.95, 0.60, 0.60), CROUCH_RING_WIDTH)
