class_name PuzzleTarget
extends Area2D
## Цель головоломки: неоновое кольцо, которое принимает один осколок.
## Слегка притягивает близкие осколки, чтобы прототип был играбельным.

signal target_filled(target)

@export var radius: float = 64.0
@export var field_radius: float = 190.0
@export var target_index: int = 0

var is_filled: bool = false

var _pulse: float = 0.0
var _flash: float = 0.0
var _shape: CollisionShape2D


func _ready() -> void:
	collision_layer = 8
	collision_mask = 4
	monitoring = true
	set_physics_process(true)
	set_process(true)
	body_entered.connect(_on_body_entered)
	_rebuild_shape()


func setup(index: int, world_position: Vector2, target_radius: float = 64.0, attraction_radius: float = 190.0) -> void:
	target_index = index
	position = world_position
	radius = target_radius
	field_radius = attraction_radius
	if _shape != null:
		_rebuild_shape()


func _rebuild_shape() -> void:
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.name = "CollisionShape2D"
		add_child(_shape)
	var circle := CircleShape2D.new()
	circle.radius = radius
	_shape.shape = circle
	queue_redraw()


func _process(delta: float) -> void:
	_pulse += delta
	_flash = maxf(0.0, _flash - delta * 3.0)
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if is_filled:
		return
	for body in get_overlapping_bodies():
		if body is Fragment:
			var fragment := body as Fragment
			if fragment.is_melting():
				continue
			var to_target := global_position - fragment.global_position
			var distance := to_target.length()
			if distance > 1.0 and distance < field_radius:
				var pull := clampf(1.0 - distance / field_radius, 0.0, 1.0)
				# Магнитное поле слабое у границы и сильнее в центре.
				fragment.apply_central_force(to_target.normalized() * fragment.mass * 560.0 * pull)
				fragment.sleeping = false


func _on_body_entered(body: Node) -> void:
	if is_filled or not body is Fragment:
		return
	is_filled = true
	set_deferred("monitoring", false)
	collision_layer = 0
	_flash = 1.0
	target_filled.emit(self)
	queue_redraw()


func _draw() -> void:
	var accent := Color("4df4ff") if not is_filled else Color("8dff9b")
	var pulse_radius := radius + sin(_pulse * 3.0) * 2.0

	# Внешнее поле притяжения.
	var field_color := Color(accent, 0.025)
	draw_circle(Vector2.ZERO, field_radius, field_color)
	for i in range(24):
		if i % 2 == 0:
			continue
		var a0 := TAU * float(i) / 24.0 + _pulse * 0.08
		var a1 := a0 + TAU / 48.0
		draw_arc(Vector2.ZERO, field_radius, a0, a1, 4, Color(accent, 0.22), 1.2, true)

	if is_filled:
		draw_circle(Vector2.ZERO, pulse_radius, Color(accent, 0.16))
		draw_circle(Vector2.ZERO, radius * 0.92, Color(accent, 0.08))
		draw_arc(Vector2.ZERO, pulse_radius, 0.0, TAU, 48, Color(accent, 0.85), 3.0, true)
		draw_arc(Vector2.ZERO, radius * 0.58, 0.0, TAU, 32, Color(accent, 0.55), 2.0, true)
		draw_line(Vector2(-radius * 0.22, 0.0), Vector2(-radius * 0.03, radius * 0.2), Color(accent, 0.95), 4.0, true)
		draw_line(Vector2(-radius * 0.03, radius * 0.2), Vector2(radius * 0.25, -radius * 0.22), Color(accent, 0.95), 4.0, true)
	else:
		draw_circle(Vector2.ZERO, pulse_radius, Color(accent, 0.045))
		draw_arc(Vector2.ZERO, pulse_radius, 0.0, TAU, 48, Color(accent, 0.8), 3.0, true)
		draw_arc(Vector2.ZERO, radius * 0.72, -_pulse * 0.6, TAU - _pulse * 0.6, 32, Color(accent, 0.35), 1.5, true)
		draw_circle(Vector2.ZERO, 3.0 + sin(_pulse * 4.0) * 1.0, Color(accent, 0.9))

	if _flash > 0.0:
		draw_circle(Vector2.ZERO, radius * (1.0 + (1.0 - _flash) * 0.8), Color(1.0, 1.0, 1.0, _flash * 0.22))
