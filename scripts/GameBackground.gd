class_name GameBackground
extends Node2D
## Неоновый фон игрового поля: градиент, сетка, пыль и рамка.
## Пыль дрейфует в сторону текущей гравитации — дополнительная подсказка игроку.

const FIELD_SIZE := Vector2(720.0, 1280.0)

var _time: float = 0.0
var _gravity: Vector2 = Vector2.DOWN
var _dust: Array = []


func _ready() -> void:
	z_index = -20
	for i in range(42):
		_dust.append({
			"pos": Vector2(randf_range(20.0, 700.0), randf_range(30.0, 1250.0)),
			"speed": randf_range(5.0, 18.0),
			"size": randf_range(0.8, 2.3),
			"alpha": randf_range(0.15, 0.55),
		})
	set_process(true)


func set_gravity(direction: Vector2) -> void:
	_gravity = direction.normalized()


func _process(delta: float) -> void:
	_time += delta
	for mote in _dust:
		mote.pos += _gravity * mote.speed * delta + Vector2(5.0, 0.0) * delta
		if mote.pos.x < 0.0:
			mote.pos.x += FIELD_SIZE.x
		elif mote.pos.x > FIELD_SIZE.x:
			mote.pos.x -= FIELD_SIZE.x
		if mote.pos.y < 0.0:
			mote.pos.y += FIELD_SIZE.y
		elif mote.pos.y > FIELD_SIZE.y:
			mote.pos.y -= FIELD_SIZE.y
	queue_redraw()


func _draw() -> void:
	var tint := Color("13213d")
	if _gravity.x > 0.5:
		tint = Color("102b2b")
	elif _gravity.x < -0.5:
		tint = Color("2b1b17")
	elif _gravity.y < -0.5:
		tint = Color("2a1230")

	var top := Color("080817")
	var bottom := Color("0d0c24").lerp(tint, 0.35)
	var strips := 32
	for i in range(strips):
		var t := float(i) / float(strips - 1)
		var color := top.lerp(bottom, t)
		draw_rect(Rect2(0.0, FIELD_SIZE.y * t, FIELD_SIZE.x, FIELD_SIZE.y / strips + 1.0), color)

	# Медленная сетка.
	var grid := Color(0.25, 0.86, 1.0, 0.045)
	var spacing := 72.0
	for x in range(0, 9):
		draw_line(Vector2(x * spacing, 0.0), Vector2(x * spacing, FIELD_SIZE.y), grid, 1.0)
	for y in range(0, 19):
		draw_line(Vector2(0.0, y * spacing), Vector2(FIELD_SIZE.x, y * spacing), grid, 1.0)

	# Диагональные неоновые лучи.
	var beam_alpha := 0.023
	for i in range(4):
		var offset := fmod(_time * (7.0 + i * 2.0) + i * 260.0, 1500.0) - 250.0
		draw_line(
			Vector2(offset - 160.0, FIELD_SIZE.y),
			Vector2(offset + 520.0, 0.0),
			Color(1.0, 0.3, 0.7, beam_alpha + 0.012 * i),
			52.0,
			true
		)

	for mote in _dust:
		draw_circle(mote.pos, mote.size, Color(0.55, 0.95, 1.0, mote.alpha))

	# Стены физического поля (совпадают с коллизиями).
	var border_color := Color(0.25, 0.95, 1.0, 0.22)
	draw_rect(Rect2(10.0, 10.0, FIELD_SIZE.x - 20.0, FIELD_SIZE.y - 20.0), border_color, false, 2.0)
	draw_rect(Rect2(4.0, 4.0, FIELD_SIZE.x - 8.0, FIELD_SIZE.y - 8.0), Color(0.3, 0.9, 1.0, 0.06), false, 8.0)

	# Центральное неоновое пятно.
	var center := FIELD_SIZE * 0.5 + Vector2(0.0, 110.0)
	for ring in range(3):
		var radius := 170.0 + ring * 90.0 + sin(_time * 0.5 + ring) * 8.0
		draw_arc(center, radius, 0.0, TAU, 64, Color(0.2, 0.85, 1.0, 0.028), 2.0, true)
