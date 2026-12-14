class_name PuzzleSpikes
extends Area2D
## Шипы уничтожают попавший осколок. Исходные объекты они не трогают.

signal fragment_destroyed(position: Vector2)

var size_px: Vector2 = Vector2(120.0, 24.0)
var _shape: CollisionShape2D


func setup(rect_px: Rect2) -> void:
	size_px = rect_px.size
	position = rect_px.position + rect_px.size * 0.5


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4
	monitoring = true
	body_entered.connect(_on_body_entered)
	_shape = CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size_px
	_shape.shape = rectangle
	add_child(_shape)
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if body is Fragment:
		var fragment := body as Fragment
		if fragment.is_retiring:
			return
		fragment_destroyed.emit(fragment.global_position)
		fragment.retire()


func _draw() -> void:
	var half := size_px * 0.5
	draw_rect(Rect2(-half, size_px), Color(1.0, 0.17, 0.3, 0.06))
	var count := maxi(3, int(size_px.x / 22.0))
	for i in range(count):
		var x := -half.x + (float(i) + 0.5) * size_px.x / float(count)
		var points := PackedVector2Array([
			Vector2(x - 7.0, half.y),
			Vector2(x, -half.y),
			Vector2(x + 7.0, half.y),
		])
		draw_colored_polygon(points, Color(1.0, 0.26, 0.4, 0.38))
		draw_polyline(points, Color(1.0, 0.4, 0.5, 0.8), 1.5, true)
