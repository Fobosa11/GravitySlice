class_name BombHalo
extends Node2D
## Пульсирующий красный ореол вокруг бомбы.
## Сохраняет только визуальную заметность: без замены спрайта, фитиля и дрожания.

var bomb: Node2D
var _time: float = 0.0


func setup(owner_bomb: Node2D) -> void:
	bomb = owner_bomb
	z_index = 3


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if bomb == null or not is_instance_valid(bomb):
		return
	var radius: float = float(bomb.get("body_radius"))
	var pulse := 0.5 + 0.5 * sin(_time * TAU / 0.36)

	# Мягкое красное свечение вокруг корпуса.
	draw_circle(Vector2.ZERO, radius + 13.0, Color(1.0, 0.08, 0.1, 0.035 + pulse * 0.04))
	draw_circle(Vector2.ZERO, radius + 7.0, Color(1.0, 0.13, 0.15, 0.05 + pulse * 0.05))

	# Тонкое кольцо-индикатор читается на светлом и неоновом фоне.
	draw_arc(Vector2.ZERO, radius + 6.5, 0.0, TAU, 48, Color(1.0, 0.23, 0.23, 0.75), 2.2, true)
	draw_arc(
		Vector2.ZERO,
		radius + 10.0,
		_time * 1.2,
		_time * 1.2 + TAU * 0.68,
		40,
		Color(1.0, 0.42, 0.28, 0.3),
		1.2,
		true
	)
