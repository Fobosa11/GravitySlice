class_name PuzzlePortal
extends Area2D
## Пара порталов: осколок, попавший в один, появляется у второго.

var radius_px: float = 42.0
var accent: Color = Color("b168ff")
var partner: PuzzlePortal
var _shape: CollisionShape2D
var _cooldown: float = 0.0


func setup(world_position: Vector2, radius: float = 42.0, color: Color = Color("b168ff")) -> void:
	position = world_position
	radius_px = radius
	accent = color


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4
	monitoring = true
	body_entered.connect(_on_body_entered)
	_shape = CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius_px
	_shape.shape = circle
	add_child(_shape)
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if not body is Fragment or partner == null or _cooldown > 0.0:
		return
	var fragment := body as Fragment
	if fragment.is_melting():
		return
	var now := Time.get_ticks_msec()
	if int(fragment.get_meta("portal_lock", 0)) > now:
		return
	fragment.set_meta("portal_lock", now + 650)
	_cooldown = 0.35
	var velocity := fragment.linear_velocity
	var offset := velocity.normalized() * (partner.radius_px + 8.0) if velocity.length_squared() > 1.0 else Vector2.ZERO
	fragment.global_position = partner.global_position + offset
	fragment.linear_velocity = velocity
	partner._cooldown = 0.35


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius_px, Color(accent, 0.07))
	draw_circle(Vector2.ZERO, radius_px * 0.55, Color(accent, 0.11))
	draw_arc(Vector2.ZERO, radius_px, 0.0, TAU, 40, Color(accent, 0.9), 3.0, true)
	draw_arc(Vector2.ZERO, radius_px * 0.72, -_cooldown * 2.0, TAU - _cooldown * 2.0, 30, Color(accent, 0.5), 2.0, true)
	draw_circle(Vector2.ZERO, 4.0, Color(1.0, 0.9, 1.0, 0.8))
