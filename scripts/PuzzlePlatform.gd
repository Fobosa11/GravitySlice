class_name PuzzlePlatform
extends AnimatableBody2D
## Вращающаяся платформа. Осколки сталкиваются с ней и меняют траекторию.

var size_px: Vector2 = Vector2(260.0, 28.0)
var spin_speed: float = 25.0
var _shape: CollisionShape2D


func setup(rect_px: Rect2, degrees_per_second: float = 25.0) -> void:
	size_px = rect_px.size
	position = rect_px.position + rect_px.size * 0.5
	spin_speed = degrees_per_second


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = true
	add_to_group("puzzle_props")
	_shape = CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size_px
	_shape.shape = rectangle
	add_child(_shape)
	queue_redraw()


func _physics_process(delta: float) -> void:
	rotation += deg_to_rad(spin_speed) * delta


func _draw() -> void:
	var half := size_px * 0.5
	draw_rect(Rect2(-half, size_px), Color(0.05, 0.12, 0.2, 0.95))
	draw_rect(Rect2(-half, size_px), Color(0.4, 0.95, 1.0, 0.8), false, 2.0)
	draw_line(Vector2(-half.x, 0.0), Vector2(half.x, 0.0), Color(0.5, 0.9, 1.0, 0.35), 1.0)
