class_name Fragment
extends RigidBody2D
## Реальная физическая половина разрезанного объекта.
## Создаётся из res://scenes/Fragment.tscn и живёт не дольше лимита пула.

signal impacted(fragment: Fragment, other: ObjectBase, contact_point: Vector2)

const LAYER_WALLS := 1
const LAYER_OBJECTS := 2
const LAYER_FRAGMENTS := 4
const MAX_LIFETIME := 14.0

var polygon: PackedVector2Array = PackedVector2Array()
var cut_edge: PackedVector2Array = PackedVector2Array()
var body_color: Color = Color("ff8fae")
var accent_color: Color = Color("ff5c8a")
var melt_after: float = -1.0

var _fill: Polygon2D
var _collision: CollisionPolygon2D
var _age: float = 0.0
var _melt_started: float = -1.0
var _impact_cooldown: float = 0.0
var _configured: bool = false


func setup(
	local_polygon: PackedVector2Array,
	color: Color,
	accent: Color,
	cut_line: PackedVector2Array,
	melt_time: float = -1.0
) -> void:
	polygon = local_polygon
	body_color = color
	accent_color = accent
	cut_edge = cut_line
	melt_after = melt_time
	_configured = true


func _ready() -> void:
	collision_layer = LAYER_FRAGMENTS
	collision_mask = LAYER_WALLS | LAYER_OBJECTS | LAYER_FRAGMENTS
	gravity_scale = 1.05
	angular_damp = 0.35
	linear_damp = 0.02
	contact_monitor = true
	max_contacts_reported = 3
	add_to_group("fragments")

	var material := PhysicsMaterial.new()
	material.bounce = 0.42
	material.friction = 0.55
	physics_material_override = material

	_fill = Polygon2D.new()
	_fill.name = "Polygon2D"
	_fill.polygon = polygon
	_fill.color = body_color
	add_child(_fill)

	_collision = CollisionPolygon2D.new()
	_collision.name = "CollisionPolygon2D"
	_collision.build_mode = CollisionPolygon2D.BUILD_SOLIDS
	_collision.polygon = polygon
	add_child(_collision)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_age += delta
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)

	if melt_after > 0.0 and _age >= melt_after and _melt_started < 0.0:
		_start_melt()

	if _melt_started >= 0.0:
		var progress := clampf((_age - _melt_started) / 0.42, 0.0, 1.0)
		modulate.a = 1.0 - progress
		if progress >= 1.0:
			queue_free()
			return

	if _age >= MAX_LIFETIME:
		queue_free()


func _physics_process(_delta: float) -> void:
	if linear_velocity.length_squared() > 1250.0 * 1250.0:
		linear_velocity = linear_velocity.normalized() * 1250.0
	angular_velocity = clampf(angular_velocity, -12.0, 12.0)


func is_melting() -> bool:
	return _melt_started >= 0.0


func _start_melt() -> void:
	_melt_started = _age
	collision_layer = 0
	collision_mask = 0
	angular_velocity += randf_range(-2.0, 2.0)


func _on_body_entered(body: Node) -> void:
	if _melt_started >= 0.0 or _impact_cooldown > 0.0:
		return
	if body is ObjectBase:
		var other := body as ObjectBase
		var other_velocity := other.linear_velocity
		var relative_speed := (linear_velocity - other_velocity).length()
		# Только действительно быстрый осколок способен разрезать другой объект.
		if relative_speed > 460.0:
			_impact_cooldown = 0.35
			impacted.emit(self, other, global_position)


func _draw() -> void:
	if polygon.size() < 3:
		return
	var glow := accent_color
	glow.a = 0.22
	var closed := polygon.duplicate()
	closed.append(polygon[0])
	draw_polyline(closed, glow, 12.0, true)
	draw_polyline(closed, Color(accent_color, 0.9), 2.0, true)

	if cut_edge.size() >= 2:
		draw_line(cut_edge[0], cut_edge[1], Color(1.0, 0.95, 0.9, 0.72), 1.8, true)
		# Небольшие сколы вдоль свежего среза.
		var dir := (cut_edge[1] - cut_edge[0])
		for i in range(3):
			var t := 0.18 + 0.28 * float(i)
			var point := cut_edge[0] + dir * t
			var inward := point.normalized() * 5.0
			draw_line(point, point + inward + dir.normalized() * 3.0, Color(0.03, 0.02, 0.06, 0.7), 1.4, true)
