class_name BombVisual
extends Node2D
## Заметная обводка бомбы: пульсирующее красное свечение, кольцо-индикатор,
## мерцающая искра и лёгкое дрожание при приближении свайпа.
## Никаких розовых/фиолетовых оттенков — только чёрный, красный и огонь.

var bomb: Node2D
var _time: float = 0.0
var _alert: float = 0.0


func setup(owner_bomb: Node2D) -> void:
	bomb = owner_bomb
	z_index = 3


func alert() -> void:
	_alert = 1.0


func _process(delta: float) -> void:
	_time += delta
	_alert = maxf(0.0, _alert - delta * 1.8)
	queue_redraw()
	if bomb != null and bomb.has_method("set_visual_jitter"):
		var jitter := Vector2.ZERO
		if _alert > 0.0:
			jitter = Vector2(randf_range(-1.8, 1.8), randf_range(-1.8, 1.8)) * _alert
		bomb.call("set_visual_jitter", jitter)


func _exit_tree() -> void:
	if bomb != null and is_instance_valid(bomb) and bomb.has_method("set_visual_jitter"):
		bomb.call("set_visual_jitter", Vector2.ZERO)


func _draw() -> void:
	if bomb == null or not is_instance_valid(bomb):
		return
	var radius: float = float(bomb.get("body_radius"))
	var pulse := 0.5 + 0.5 * sin(_time * TAU / 0.34)
	var alert_boost := 1.0 + _alert * 0.7

	# Широкое пульсирующее свечение.
	draw_circle(Vector2.ZERO, radius + 13.0, Color(1.0, 0.08, 0.1, (0.035 + pulse * 0.04) * alert_boost))
	draw_circle(Vector2.ZERO, radius + 7.0, Color(1.0, 0.13, 0.15, (0.05 + pulse * 0.06) * alert_boost))

	# Тонкое кольцо-индикатор поверх любого фона.
	draw_arc(Vector2.ZERO, radius + 6.5, 0.0, TAU, 48, Color(1.0, 0.23, 0.23, 0.78), 2.2, true)
	draw_arc(Vector2.ZERO, radius + 10.0, _time * 1.4, _time * 1.4 + TAU * 0.7, 40, Color(1.0, 0.45, 0.3, 0.28), 1.2, true)

	# Четыре деления, чтобы кольцо читалось даже на светлом фоне.
	for i in range(4):
		var angle := TAU * float(i) / 4.0 - _time * 0.5
		var dir := Vector2.from_angle(angle)
		draw_line(dir * (radius + 3.0), dir * (radius + 10.0), Color(1.0, 0.3, 0.3, 0.65), 2.0, true)

	# Мерцающая искра фитиля: 3 кадра.
	var spark_pos := Vector2(radius * 0.82, -radius * 1.08)
	var frame := int(_time * 18.0) % 3
	var spark_size: float = [3.0, 5.0, 4.0][frame]
	var spark_color: Color = [Color("ffe066"), Color("ffb02e"), Color("fff2a6")][frame]
	draw_circle(spark_pos, spark_size * 2.3, Color(1.0, 0.35, 0.1, 0.18))
	draw_circle(spark_pos, spark_size, spark_color)
	for i in range(5):
		var angle := TAU * float(i) / 5.0 + _time * 4.0
		var dir := Vector2.from_angle(angle)
		draw_line(spark_pos + dir * 3.0, spark_pos + dir * (7.0 + spark_size), Color(1.0, 0.55, 0.16, 0.65), 1.5, true)
