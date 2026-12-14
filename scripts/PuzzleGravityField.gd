class_name PuzzleGravityField
extends Area2D
## Локальное гравитационное поле для головоломок с двумя направлениями.
## Дополнительно притягивает осколки, не отключая глобальную гравитацию.

var size_px: Vector2 = Vector2(250.0, 400.0)
var direction: Vector2 = Vector2.UP
var force_strength: float = 620.0
var accent: Color = Color("8dff9b")
var _shape: CollisionShape2D


func setup(rect_px: Rect2, field_direction: Vector2, strength: float = 620.0) -> void:
	size_px = rect_px.size
	position = rect_px.position + rect_px.size * 0.5
	direction = field_direction.normalized()
	force_strength = strength
	accent = Color("8dff9b") if direction.y < 0.0 else Color("ffb15c")


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4
	monitoring = true
	_shape = CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size_px
	_shape.shape = rectangle
	add_child(_shape)
	set_physics_process(true)
	set_process(true)


func _physics_process(_delta: float) -> void:
	for body in get_overlapping_bodies():
		if body is Fragment and not (body as Fragment).stuck:
			var fragment := body as Fragment
			fragment.apply_central_force(direction * force_strength * fragment.mass)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var half := size_px * 0.5
	draw_rect(Rect2(-half, size_px), Color(accent, 0.028))
	draw_rect(Rect2(-half, size_px), Color(accent, 0.22), false, 1.5)
	for i in range(5):
		var x := -half.x + size_px.x * (float(i) + 0.5) / 5.0
		var y0 := half.y * 0.6
		var y1 := -half.y * 0.6
		draw_line(Vector2(x, y0), Vector2(x, y1), Color(accent, 0.16), 1.2, true)
		var tip := Vector2(x, y1)
		var perp := Vector2(-direction.y, direction.x)
		draw_line(tip, tip - direction * 12.0 + perp * 6.0, Color(accent, 0.4), 2.0, true)
		draw_line(tip, tip - direction * 12.0 - perp * 6.0, Color(accent, 0.4), 2.0, true)
