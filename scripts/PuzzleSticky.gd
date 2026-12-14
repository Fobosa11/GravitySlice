class_name PuzzleSticky
extends StaticBody2D
## Липкая стена: осколок примерзает к ней. Повторный свайп по осколку
## (обрабатывается в SliceSystem) отрывает его.

var size_px: Vector2 = Vector2(200.0, 18.0)
var _shape: CollisionShape2D
var _area: Area2D


func setup(rect_px: Rect2) -> void:
	size_px = rect_px.size
	position = rect_px.position + rect_px.size * 0.5


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("puzzle_props")
	_shape = CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size_px
	_shape.shape = rectangle
	add_child(_shape)

	_area = Area2D.new()
	_area.collision_layer = 0
	_area.collision_mask = 4
	_area.monitoring = true
	var area_shape := CollisionShape2D.new()
	var area_rect := RectangleShape2D.new()
	area_rect.size = size_px + Vector2(18.0, 24.0)
	area_shape.shape = area_rect
	_area.add_child(area_shape)
	_area.body_entered.connect(_on_body_entered)
	add_child(_area)
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if body is Fragment:
		var fragment := body as Fragment
		if not fragment.is_melting():
			fragment.set_stuck()


func _draw() -> void:
	var half := size_px * 0.5
	draw_rect(Rect2(-half, size_px), Color(0.25, 0.45, 0.08, 0.22))
	draw_rect(Rect2(-half, size_px), Color(0.72, 1.0, 0.3, 0.62), false, 2.0)
	for x in range(-int(half.x), int(half.x), 28):
		var wave := sin(float(x) * 0.13 + 4.2) * 4.0
		draw_circle(Vector2(float(x), wave), 3.0, Color(0.8, 1.0, 0.35, 0.42))
