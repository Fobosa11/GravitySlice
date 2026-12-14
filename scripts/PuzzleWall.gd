class_name PuzzleWall
extends StaticBody2D
## Статическая стена головоломки. Слои подобраны так, чтобы её видели
## только осколки, а исходные объекты могли висеть в воздухе.

var size_px: Vector2 = Vector2(100.0, 20.0)
var accent: Color = Color("5772b8")
var _shape: CollisionShape2D


func setup(rect_px: Rect2, color: Color = Color("5772b8")) -> void:
	size_px = rect_px.size
	position = rect_px.position + rect_px.size * 0.5
	accent = color


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("puzzle_props")
	_shape = CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size_px
	_shape.shape = rectangle
	add_child(_shape)
	queue_redraw()


func _draw() -> void:
	var half := size_px * 0.5
	draw_rect(Rect2(-half, size_px), Color(0.03, 0.04, 0.11, 0.9))
	draw_rect(Rect2(-half, size_px), Color(accent, 0.85), false, 2.0)
	draw_line(Vector2(-half.x + 6.0, -half.y + 6.0), Vector2(half.x - 6.0, half.y - 6.0), Color(accent, 0.13), 1.0)
