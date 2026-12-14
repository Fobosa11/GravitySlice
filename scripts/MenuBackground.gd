class_name MenuBackground
extends Control
## Живой неоновый фон главного меню.

var _time: float = 0.0
var _shards: Array = []
var _stars: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(9):
		_shards.append({
			"pos": Vector2(randf_range(40.0, 680.0), randf_range(120.0, 1200.0)),
			"velocity": Vector2(randf_range(-7.0, 7.0), randf_range(-18.0, -5.0)),
			"rotation": randf_range(0.0, TAU),
			"spin": randf_range(-0.35, 0.35),
			"size": randf_range(16.0, 44.0),
			"color": [Color("5ef4ff"), Color("ff4fa3"), Color("ffe66d")][i % 3],
		})
	for i in range(54):
		_stars.append({
			"pos": Vector2(randf_range(0.0, 720.0), randf_range(0.0, 1280.0)),
			"size": randf_range(0.6, 2.0),
			"phase": randf_range(0.0, TAU),
			"speed": randf_range(0.3, 1.2),
		})
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	for shard in _shards:
		shard.pos += shard.velocity * delta
		shard.rotation += shard.spin * delta
		if shard.pos.y < -80.0:
			shard.pos = Vector2(randf_range(40.0, 680.0), 1360.0)
	queue_redraw()


func _draw() -> void:
	var viewport := size
	var top := Color("070711")
	var bottom := Color("15102d")
	for i in range(36):
		var t := float(i) / 35.0
		draw_rect(Rect2(0.0, viewport.y * t, viewport.x, viewport.y / 35.0 + 1.0), top.lerp(bottom, t))

	# Перспективные неоновые лучи.
	draw_line(Vector2(viewport.x * 0.5, -40.0), Vector2(viewport.x * 1.2, viewport.y + 100.0), Color(0.25, 0.95, 1.0, 0.055), 120.0, true)
	draw_line(Vector2(viewport.x * 0.5, -40.0), Vector2(-viewport.x * 0.2, viewport.y + 100.0), Color(1.0, 0.25, 0.62, 0.045), 100.0, true)

	for star in _stars:
		var alpha: float = 0.15 + 0.35 * (0.5 + 0.5 * sin(_time * star.speed + star.phase))
		draw_circle(star.pos, star.size, Color(0.6, 0.9, 1.0, alpha))

	for shard in _shards:
		var points := PackedVector2Array()
		var count := 3 + int(shard.size) % 3
		for i in range(count):
			var angle: float = shard.rotation + TAU * float(i) / float(count)
			var radius: float = shard.size * (0.55 + 0.45 * sin(float(i) * 2.3 + _time))
			points.append(shard.pos + Vector2(cos(angle), sin(angle)) * radius)
		draw_colored_polygon(points, Color(shard.color, 0.055))
		var closed := points.duplicate()
		closed.append(points[0])
		draw_polyline(closed, Color(shard.color, 0.24), 1.3, true)

	# Горизонтальные сканирующие линии.
	for i in range(5):
		var y := fmod(_time * (18.0 + i * 9.0) + i * 240.0, viewport.y + 200.0) - 100.0
		draw_line(Vector2(0.0, y), Vector2(viewport.x, y), Color(0.4, 0.93, 1.0, 0.035), 1.0)

	# Виньетка по краям.
	var edge := Color(0.0, 0.0, 0.0, 0.35)
	draw_rect(Rect2(0.0, 0.0, viewport.x, 90.0), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(0.0, viewport.y - 90.0, viewport.x, 90.0), Color(0, 0, 0, 0.25))
	draw_line(Vector2(20.0, 20.0), Vector2(viewport.x - 20.0, 20.0), edge, 1.0)
	draw_line(Vector2(20.0, viewport.y - 20.0), Vector2(viewport.x - 20.0, viewport.y - 20.0), edge, 1.0)
