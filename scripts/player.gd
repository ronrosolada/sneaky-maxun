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
## Art base sits this far below the collision origin; depth sorts on the feet.
const FEET_OFFSET := 38.5
## Sprite scale: standing base, and the squashed crouch (wider, shorter) pose.
## 0.90 reads him ~6% larger against the park props without pushing the body
## past the crouch ring's inner edge (half-width ~46.6 < 48); the collider
## (RADIUS 16) and the feet pivot (38.5, a scale-invariant formula) are
## untouched, so depth sorting and collision behaviour do not move.
const SPRITE_BASE_SCALE := 0.90
const SPRITE_CROUCH_SCALE := Vector2(0.92, 0.78)

var facing := Vector2.RIGHT
var sneak := false
var is_hidden := false
var invuln := 0.0
var camera: Camera2D
var _sprite: AnimatedSprite2D
var _ring: Node2D
var _last_anim := ""
var _shake_left := 0.0
var _shake_power := 0.0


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

	# The lawn had nothing dark under him, so he floated over the grass while
	# every tree and prop was planted. Feet sit at y 38.5 in his own space.
	var feet := Vector2(0, 38.5)
	var frame_tex := _sprite.sprite_frames.get_frame_texture("idle_down", 0)
	var body := frame_tex.get_size() * SPRITE_BASE_SCALE if frame_tex != null else Vector2(64, 64)
	var foot_size: Vector2 = preload("res://scripts/contact_shadow.gd").size_for(body)
	var shadow: Node2D = preload("res://scripts/contact_shadow.gd").make(foot_size.x, foot_size.y, 0.85)
	if shadow != null:
		# Relative to Maxun (z 6), so -1 sits under his sprite and still over
		# the world layer where the props live.
		shadow.z_index = -1
		shadow.position = feet + Vector2(0, -4)
		add_child(shadow)

	# Above the scenery overlay (z 8): cover must not hide the stance cue.
	_ring = preload("res://scripts/status_ring.gd").new()
	_ring.z_index = 9
	_ring.position = Vector2(0, 30)
	_ring.radius = CROUCH_RING_RADIUS
	_ring.width = CROUCH_RING_WIDTH
	add_child(_ring)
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


## A short camera knock: being caught should be felt, not just read on a card.
func shake(power := 6.0, duration := 0.22) -> void:
	_shake_power = power
	_shake_left = duration


## The knock runs on the idle tick: _physics_process returns early while the
## player is frozen (caught/won), which is exactly when the shake fires.
func _process(delta: float) -> void:
	_apply_shake(delta)


func _apply_shake(delta: float) -> void:
	if camera == null:
		return
	if _shake_left <= 0.0:
		if camera.offset != Vector2.ZERO:
			camera.offset = Vector2.ZERO
		return
	_shake_left = maxf(0.0, _shake_left - delta)
	var falloff := _shake_left / 0.22
	camera.offset = Vector2(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0),
	) * _shake_power * maxf(0.0, falloff)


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
	if _ring:
		_ring.refresh(sneak, is_hidden)


func _draw() -> void:
	# The character itself is the Planie sprite; one shared contact shadow keeps
	# every figure in the park grounded by the same recipe.
	GroundShadow.draw_on(self, rotation)
