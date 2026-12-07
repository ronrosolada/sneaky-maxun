extends Area2D
class_name AcornPickup
## A collectible acorn with a gentle bob so it reads as pickable.

signal collected(acorn: AcornPickup)

var _t := 0.0
var _collected := false
var _sprite: Sprite2D


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	# Above the scenery overlay (8): pickups must stay visible.
	z_index = 9
	add_to_group("acorns")
	# Phase from position, not global randf(): the global RNG is seeded per
	# launch, so every run drew a different glow and no two captures matched.
	_t = bob_phase(global_position)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 26.0
	shape.shape = circle
	add_child(shape)

	_sprite = Sprite2D.new()
	_sprite.texture = Art.tex("props/acorn.png")
	_sprite.scale = Vector2(0.58, 0.58)
	_sprite.position = Vector2(0, 14)
	_sprite.z_index = 2
	add_child(_sprite)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	if _sprite:
		_sprite.position.y = 14.0 + sin(_t * 2.2) * 1.6
	queue_redraw()


func _draw() -> void:
	# The acorn itself is the Planie sprite; keep its contact shadow and a warm
	# pickup glow. Additive art only: the 26 px pickup collision never moves, so
	# a brighter acorn cannot change what the thumb can reach. The warm rings are
	# the salience lever - stronger than the faint baseline so the pickup reads on
	# bright lawn, but still soft so it never reads as a hard outline.
	draw_circle(Vector2(0, 22), 20.0, Color(1.0, 0.93, 0.50, 0.15))  # warm wash
	draw_circle(Vector2(0, 22), 14.0, Color(1.0, 0.88, 0.35, 0.34))  # warm core
	draw_circle(Vector2(0, 26), 6.0, Color(0.06, 0.10, 0.06, 0.28))  # contact shadow


func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	# A pickup that just disappears reads as a despawn, not a reward: stop
	# listening, count it once, and let the sprite pop before the node goes.
	# The duplicate guard is set synchronously (body_entered can fire again
	# before the deferred switch lands), but the monitoring write itself must
	# be deferred: assigning it inside a physics signal is blocked by Godot
	# and logs an error.
	_collected = true
	set_deferred("monitoring", false)
	collected.emit(self)
	set_process(false)
	z_index = 10

	var tw := create_tween()
	tw.tween_property(_sprite, "scale", Vector2(1.25, 1.25), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sprite, "scale", Vector2(0.05, 0.05), 0.16).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.16)
	tw.tween_callback(queue_free)


## Deterministic bob offset for an acorn at `p`, so the same park looks the same
## in every launch, every capture and on every device.
static func bob_phase(p: Vector2) -> float:
	return fposmod(absf(p.x * 0.7 + p.y * 1.3), TAU)
