class_name ObjectBase
extends RigidBody2D
## Базовый класс всех летающих объектов.
##
## Полигон строится процедурно при первом добавлении в дерево. Отдельные сцены
## (Fruit/Stone/Bomb/...) задают только тип, массу, очки и параметры разреза.

enum Kind {
	FRUIT,
	STONE,
	BOMB,
	ICE,
	WOOD,
	STAR,
}

const LAYER_WALLS := 1
const LAYER_OBJECTS := 2
const LAYER_FRAGMENTS := 4

@export var kind: Kind = Kind.FRUIT
@export var body_radius: float = 52.0
@export var score: int = 10
@export var slices_required: int = 1
@export var sliceable: bool = true
@export var min_slice_speed: float = 0.0
@export var target_fragments: int = 2

var polygon: PackedVector2Array = PackedVector2Array()
var slices_taken: int = 0
var is_retiring: bool = false

var _fill: Polygon2D
var _collision: CollisionPolygon2D
var _accent: Color = Color("ff5c8a")
var _body_color: Color = Color("ff8fae")
var _cracks: Array = []
var _pulse: float = 0.0
var _flash: float = 0.0
var _spawn_time: float = 0.0


func _ready() -> void:
	collision_layer = LAYER_OBJECTS
	collision_mask = LAYER_OBJECTS | LAYER_FRAGMENTS
	gravity_scale = 0.82
	angular_damp = 0.7
	linear_damp = 0.08
	max_contacts_reported = 2
	contact_monitor = true

	var material := PhysicsMaterial.new()
	material.bounce = 0.32
	material.friction = 0.65
	physics_material_override = material

	_build_visual()
	_build_collision()
	add_to_group("objects")
	add_to_group("slice_objects")


func _process(delta: float) -> void:
	_pulse += delta
	_flash = maxf(0.0, _flash - delta * 5.0)
	_spawn_time += delta
	queue_redraw()


func _physics_process(_delta: float) -> void:
	# Ограничение скорости защищает физику от «дребезга» при цепных реакциях.
	if linear_velocity.length_squared() > 950.0 * 950.0:
		linear_velocity = linear_velocity.normalized() * 950.0
	angular_velocity = clampf(angular_velocity, -7.0, 7.0)


func _build_visual() -> void:
	polygon = _make_polygon(kind, body_radius)
	_choose_palette()

	_fill = Polygon2D.new()
	_fill.name = "Polygon2D"
	_fill.polygon = polygon
	_fill.color = _body_color
	_fill.z_index = 1
	add_child(_fill)


func _build_collision() -> void:
	_collision = CollisionPolygon2D.new()
	_collision.name = "CollisionPolygon2D"
	_collision.build_mode = CollisionPolygon2D.BUILD_SOLIDS
	_collision.polygon = polygon
	add_child(_collision)


## Переиспользование из пула: сброс состояния, позиции и физики.
func activate_at(spawn_position: Vector2, spawn_velocity: Vector2, spin: float) -> void:
	is_retiring = false
	slices_taken = 0
	_cracks.clear()
	_flash = 0.0
	_spawn_time = 0.0
	position = spawn_position
	rotation = randf_range(-PI, PI)
	linear_velocity = spawn_velocity
	angular_velocity = spin
	gravity_scale = 0.82
	freeze = false
	sleeping = false
	visible = true
	collision_layer = LAYER_OBJECTS
	collision_mask = LAYER_OBJECTS | LAYER_FRAGMENTS
	set_process(true)
	set_physics_process(true)
	add_to_group("objects")
	add_to_group("slice_objects")
	_choose_palette()
	if _fill:
		_fill.color = _body_color
	queue_redraw()


## Возврат в пул. Сначала выключаем физику и убираем из игровых групп.
func deactivate() -> void:
	is_retiring = true
	remove_from_group("objects")
	remove_from_group("slice_objects")
	visible = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	set_process(false)
	set_physics_process(false)


func retire() -> void:
	if is_retiring:
		return
	ObjectPool.release(self)


func is_outside(bounds: Rect2, margin: float = 120.0) -> bool:
	return not bounds.grow(margin).has_point(global_position)


func get_accent_color() -> Color:
	return _accent


func get_body_color() -> Color:
	return _body_color


func get_global_polygon() -> PackedVector2Array:
	var result := PackedVector2Array()
	result.resize(polygon.size())
	for i in range(polygon.size()):
		result[i] = to_global(polygon[i])
	return result


## Быстрый свайп нужен камню. Бомба обрабатывается отдельно в SliceSystem.
func accepts_slice_at(speed: float) -> bool:
	if not sliceable:
		return false
	if kind == Kind.STONE and speed < min_slice_speed:
		return false
	return true


## Добавить трещину после первого разреза (дерево / частичный разрез).
func add_crack(global_a: Vector2, global_b: Vector2, swipe_direction: Vector2, swipe_speed: float) -> void:
	slices_taken += 1
	_flash = 1.0

	var inverse := global_transform.affine_inverse()
	var local_a := inverse * global_a
	var local_b := inverse * global_b
	var hits := Geometry2D.intersect_polyline_with_polygon(
		PackedVector2Array([local_a, local_b]), polygon
	)
	var crack := PolygonCutter.intersection_edge(hits)
	if crack.size() < 2:
		var center := PolygonCutter.centroid_of(polygon)
		var dir := (local_b - local_a).normalized()
		if dir.length_squared() < 0.001:
			dir = Vector2.RIGHT
		crack = PackedVector2Array([center - dir * body_radius, center + dir * body_radius])
	_cracks.append(crack)

	# Отдача от удара: тяжёлые объекты почти не двигаются.
	var impulse := swipe_direction.normalized() * (60.0 * clampf(swipe_speed / 1200.0, 0.25, 1.4))
	apply_central_impulse(impulse)
	apply_torque_impulse(randf_range(-1.0, 1.0) * 6.0)


func _choose_palette() -> void:
	match kind:
		Kind.FRUIT:
			var fruit_palette := [
				Color("ff476f"), Color("ff8b3d"), Color("b8ff4d"), Color("ff57d8")
			]
			_accent = fruit_palette[randi() % fruit_palette.size()]
			_body_color = _accent.lerp(Color.WHITE, 0.16)
		Kind.STONE:
			_accent = Color("7c91b8")
			_body_color = Color("34445f")
		Kind.BOMB:
			_accent = Color("ff3355")
			_body_color = Color("2a0e1b")
		Kind.ICE:
			_accent = Color("67f4ff")
			_body_color = Color("123e58").lerp(Color("67f4ff"), 0.32)
		Kind.WOOD:
			_accent = Color("ffb45b")
			_body_color = Color("4e2c1f")
		Kind.STAR:
			_accent = Color("ffe66d")
			_body_color = Color("7a5a13")
		_:
			_accent = Color.WHITE
			_body_color = Color("444466")


func _make_polygon(shape: Kind, radius: float) -> PackedVector2Array:
	match shape:
		Kind.FRUIT:
			return _bumpy_circle(radius, 16, 0.055)
		Kind.STONE:
			return _bumpy_circle(radius * 1.02, 11, 0.2)
		Kind.BOMB:
			return _bumpy_circle(radius * 0.93, 20, 0.018)
		Kind.ICE:
			return _faceted_polygon(radius, 6, 0.18)
		Kind.WOOD:
			return _chamfered_box(radius * 1.55, radius * 0.92)
		Kind.STAR:
			return _star_polygon(radius * 1.16, radius * 0.46, 5)
	return _bumpy_circle(radius, 14, 0.05)


func _bumpy_circle(radius: float, count: int, irregularity: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var phase := randf_range(0.0, TAU)
	for i in range(count):
		var angle := phase + TAU * float(i) / float(count)
		var r := radius * (1.0 + randf_range(-irregularity, irregularity))
		points.append(Vector2(cos(angle), sin(angle)) * r)
	return points


func _faceted_polygon(radius: float, count: int, variation: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(count):
		var angle := -PI * 0.5 + TAU * float(i) / float(count)
		var r := radius * (1.0 if i % 2 == 0 else 1.0 - variation)
		points.append(Vector2(cos(angle), sin(angle)) * r)
	return points


func _chamfered_box(half_width: float, half_height: float) -> PackedVector2Array:
	var cut := minf(half_width, half_height) * 0.34
	var points := PackedVector2Array([
		Vector2(-half_width + cut, -half_height),
		Vector2(half_width - cut, -half_height),
		Vector2(half_width, -half_height + cut),
		Vector2(half_width, half_height - cut),
		Vector2(half_width - cut, half_height),
		Vector2(-half_width + cut, half_height),
		Vector2(-half_width, half_height - cut),
		Vector2(-half_width, -half_height + cut),
	])
	return points


func _star_polygon(outer: float, inner: float, points_count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(points_count * 2):
		var angle := -PI * 0.5 + PI * float(i) / float(points_count)
		var r := outer if i % 2 == 0 else inner
		points.append(Vector2(cos(angle), sin(angle)) * r)
	return points


func _draw() -> void:
	if polygon.size() < 3:
		return
	var glow := _accent
	glow.a = 0.16 + 0.05 * sin(_pulse * 2.6)
	_draw_closed_polyline(polygon, glow, 13.0)
	_draw_closed_polyline(polygon, Color(_accent, 0.75), 2.2)
	_draw_closed_polyline(polygon, Color("ffffff", 0.55), 1.0)

	# Лёгкий внутренний блик — «неоновый» объём.
	var highlight := PackedVector2Array()
	var stride := maxi(1, polygon.size() / 4)
	for i in range(stride):
		highlight.append(polygon[i])
	if highlight.size() >= 2:
		draw_polyline(highlight, Color(_accent.lightened(0.4), 0.5), 3.0, true)

	for crack in _cracks:
		draw_polyline(crack, Color(0.03, 0.02, 0.07, 0.95), 4.0, true)
		draw_polyline(crack, Color(_accent.lightened(0.5), 0.85), 1.2, true)

	if kind == Kind.FRUIT:
		_draw_fruit_details()
	elif kind == Kind.STONE:
		_draw_stone_details()
	elif kind == Kind.BOMB:
		_draw_bomb_details()
	elif kind == Kind.ICE:
		_draw_ice_details()
	elif kind == Kind.WOOD:
		_draw_wood_details()
	elif kind == Kind.STAR:
		_draw_star_details()

	if _flash > 0.0:
		draw_colored_polygon(polygon, Color(1.0, 0.9, 0.95, _flash * 0.35))


func _draw_fruit_details() -> void:
	var top := Vector2(0.0, -body_radius * 0.94)
	var stem_end := Vector2(body_radius * 0.12, -body_radius * 1.28)
	draw_line(top, stem_end, Color("7dffbf"), 3.0, true)
	var leaf := PackedVector2Array([
		stem_end,
		stem_end + Vector2(body_radius * 0.32, -body_radius * 0.1),
		stem_end + Vector2(body_radius * 0.05, body_radius * 0.08),
	])
	draw_colored_polygon(leaf, Color("48d98a"))


func _draw_stone_details() -> void:
	var r := body_radius
	draw_line(Vector2(-r * 0.36, -r * 0.15), Vector2(-r * 0.04, r * 0.14), Color("9bb0d0", 0.6), 2.0, true)
	draw_line(Vector2(-r * 0.04, r * 0.14), Vector2(r * 0.25, -r * 0.04), Color("9bb0d0", 0.4), 1.5, true)
	draw_circle(Vector2(r * 0.34, r * 0.28), r * 0.045, Color("c9d8ef", 0.45))


func _draw_bomb_details() -> void:
	var r := body_radius
	var fuse_start := Vector2(r * 0.45, -r * 0.72)
	var fuse_mid := Vector2(r * 0.82, -r * 1.15)
	var fuse_end := Vector2(r * 1.08, -r * 1.02)
	draw_polyline(PackedVector2Array([fuse_start, fuse_mid, fuse_end]), Color("d8a06b"), 4.0, true)
	var spark := 3.0 + 2.0 * sin(_pulse * 15.0)
	draw_circle(fuse_end, 5.0 + spark, Color(1.0, 0.55, 0.12, 0.28))
	draw_circle(fuse_end, 2.4 + spark * 0.35, Color("ffdd66"))
	# Знак «не резать».
	var warning := Color(1.0, 0.3, 0.4, 0.5 + 0.2 * sin(_pulse * 4.0))
	draw_circle(Vector2.ZERO, r * 0.55, warning, false, 2.0)
	draw_circle(Vector2.ZERO, r * 0.39, Color(1.0, 0.35, 0.45, 0.35), false, 1.0)


func _draw_ice_details() -> void:
	var r := body_radius
	var lines := [
		PackedVector2Array([Vector2(-r * 0.5, -r * 0.25), Vector2(-r * 0.05, -r * 0.75), Vector2(r * 0.2, -r * 0.3)]),
		PackedVector2Array([Vector2(-r * 0.2, r * 0.55), Vector2(r * 0.15, r * 0.05), Vector2(r * 0.45, r * 0.35)]),
	]
	for line in lines:
		draw_polyline(line, Color(0.85, 1.0, 1.0, 0.55), 2.0, true)


func _draw_wood_details() -> void:
	var r := body_radius
	for i in range(3):
		var x := -r * 0.55 + r * 0.5 * float(i)
		draw_line(Vector2(x, -r * 0.4), Vector2(x + r * 0.12, r * 0.4), Color("8b5530", 0.75), 2.0, true)
	draw_arc(Vector2(-r * 0.8, 0.0), r * 0.24, -PI * 0.5, PI * 0.5, 10, Color("d18a4b", 0.6), 2.0, true)


func _draw_star_details() -> void:
	for i in range(0, polygon.size(), 2):
		draw_line(polygon[i] * 0.22, polygon[i] * 0.8, Color(1.0, 0.95, 0.65, 0.35), 1.0, true)
	draw_circle(Vector2.ZERO, body_radius * 0.16, Color(1.0, 0.95, 0.6, 0.6))


func _draw_closed_polyline(points: PackedVector2Array, color: Color, width: float) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, color, width, true)
