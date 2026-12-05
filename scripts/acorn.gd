extends Area2D
class_name AcornPickup
## A collectible acorn with a gentle bob so it reads as pickable.

signal collected(acorn: AcornPickup)

var _t := 0.0


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	z_index = 3
	add_to_group("acorns")
	_t = randf() * TAU

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 26.0
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var bob := sin(_t * 2.2) * 2.5
	draw_circle(Vector2(0, 11), 9.0, Color(0.06, 0.10, 0.06, 0.25))

	# Nut body.
	draw_circle(Vector2(0, bob), 10.0, Color(0.78, 0.55, 0.25))
	draw_circle(Vector2(-2, 1 + bob), 7.0, Color(0.86, 0.64, 0.33))

	# Cap and stem.
	draw_rect(Rect2(-9, -8 + bob, 18, 6), Color(0.42, 0.27, 0.13))
	draw_line(Vector2(0, -8 + bob), Vector2(2, -14 + bob), Color(0.32, 0.20, 0.10), 2.0)

	# Tiny shine.
	draw_circle(Vector2(-4, 2 + bob), 2.0, Color(1.0, 0.92, 0.72, 0.8))


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		collected.emit(self)
		queue_free()