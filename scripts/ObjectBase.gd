class_name ObjectBase
extends RigidBody2D
## Базовый класс всех летающих объектов и осколков.
##
## Осколки — тоже ObjectBase: у них есть slice_depth, max_slice_depth,
## can_slice_again и min_area_to_slice. Это позволяет резать осколки повторно.

enum Kind {
	FRUIT,
	STONE,
	BOMB,
	ICE,
	WOOD,
	STAR,
	GLASS,
}

signal impacted(fragment: ObjectBase, other: ObjectBase, contact_point: Vector2)
signal split_requested(object: ObjectBase, count: int)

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

## Новые параметры многократного резания.
@export var can_slice_again: bool = true
@export var max_slice_depth: int = 3
@export var min_area_to_slice: float = 55.0
@export var fragment_lifetime: float = 18.0
@export var melt_after: float = -1.0
@export var sprite_name: String = ""
@export var config_type: String = ""

## Многостадийность исходного объекта.
@export var stage: int = 0
@export var max_stage: int = 1
@export var textures: Array[String] = []
@export var slice_speed_threshold: float = 0.0
@export var is_multi_stage: bool = true

var polygon: PackedVector2Array = PackedVector2Array()
var slices_taken: int = 0
var is_retiring: bool = false

var is_fragment: bool = false
var slice_depth: int = 0
var is_dust: bool = false
var stuck: bool = false

var _fill: Polygon2D
var _collision: CollisionPolygon2D
var _accent: Color = Color("ff5c8a")
var _body_color: Color = Color("ff8fae")
var _cracks: Array = []
var cut_edge: PackedVector2Array = PackedVector2Array()
var _pulse: float = 0.0
var _flash: float = 0.0
var _spawn_time: float = 0.0
var _age: float = 0.0
var _melt_started: float = -1.0
var _impact_cooldown: float = 0.0

var _default_radius: float = 0.0
var _default_mass: float = 1.0
var _default_score: int = 10
var _default_slices_required: int = 1
var _default_min_slice_speed: float = 0.0
var _default_fragment_target: int = 2
var _child_melt_time: float = -1.0
var _shape_override: String = ""
var _has_sprite: bool = false
var _stage_config: Dictionary = {}
var _stage_ready_to_split: bool = false
var _stage_changed: bool = false
var _stage_melt_timer: float = -1.0
var _stage_dissolving: bool = false
var _stage_base_radius: float = 0.0
var _stage_base_mass: float = 1.0
var _bomb_visual: Node2D

const FRUIT_SPRITES := ["apple", "watermelon", "orange", "banana", "grapes", "strawberry", "pear", "peach"]
const BOMB_VISUAL_SCRIPT := preload("res://scripts/BombVisual.gd")


func _ready() -> void:
	_default_radius = body_radius
	_default_mass = mass
	_default_score = score
	_default_slices_required = slices_required
	_default_min_slice_speed = min_slice_speed
	_default_fragment_target = target_fragments

	if is_fragment:
		collision_layer = LAYER_FRAGMENTS
		collision_mask = LAYER_WALLS | LAYER_OBJECTS | LAYER_FRAGMENTS
		gravity_scale = 1.05
		angular_damp = 0.35
		linear_damp = 0.02
		max_contacts_reported = 3
		contact_monitor = true
	else:
		collision_layer = LAYER_OBJECTS
		collision_mask = LAYER_OBJECTS | LAYER_FRAGMENTS
		gravity_scale = 0.82
		angular_damp = 0.7
		linear_damp = 0.08
		max_contacts_reported = 2
		contact_monitor = true

	var material := PhysicsMaterial.new()
	if is_fragment:
		material.bounce = 0.42
		material.friction = 0.55
	else:
		material.bounce = 0.32
		material.friction = 0.65
	physics_material_override = material

	if polygon.is_empty():
		polygon = _make_polygon(kind, body_radius)
	if not is_fragment:
		_choose_palette()
		if config_type == "":
			config_type = ObjectConfig.type_for_kind(kind)
		if sprite_name == "":
			sprite_name = _default_sprite_for_kind()
		_load_stage_config()
		if _stage_config.get("behavior", "") != "bomb":
			target_fragments = maxi(target_fragments, int(_stage_config.get("pieces", 2)))

	_build_visual_nodes()
	_build_collision()
	if not is_fragment:
		apply_sprite()
		if kind == Kind.BOMB:
			_build_bomb_visual()

	if is_fragment:
		if not body_entered.is_connected(_on_body_entered):
			body_entered.connect(_on_body_entered)
		add_to_group("fragments")
	else:
		add_to_group("objects")
	add_to_group("slice_objects")

	set_process(true)
	set_physics_process(true)


func _build_bomb_visual() -> void:
	if _bomb_visual != null:
		return
	_bomb_visual = BOMB_VISUAL_SCRIPT.new()
	_bomb_visual.name = "BombVisual"
	if _bomb_visual.has_method("setup"):
		_bomb_visual.call("setup", self)
	add_child(_bomb_visual)


func _process(delta: float) -> void:
	_pulse += delta
	_flash = maxf(0.0, _flash - delta * 5.0)
	_spawn_time += delta
	_age += delta
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)

	if is_fragment:
		if melt_after > 0.0 and _age >= melt_after and _melt_started < 0.0:
			_start_melt()
		if _age >= fragment_lifetime:
			queue_free()
			return
	else:
		# Лёд на stage 1 тает сам через 3 секунды.
		if _stage_melt_timer > 0.0 and not _stage_dissolving:
			_stage_melt_timer = maxf(0.0, _stage_melt_timer - delta)
			if _stage_melt_timer <= 0.0:
				_auto_melt_stage()

	if _melt_started >= 0.0:
		var progress := clampf((_age - _melt_started) / 0.42, 0.0, 1.0)
		modulate.a = 1.0 - progress
		if progress >= 1.0:
			if is_fragment:
				queue_free()
			else:
				retire()
			return

	queue_redraw()


func _physics_process(_delta: float) -> void:
	if stuck:
		return
	# Ограничение скорости защищает физику от «дребезга» при цепных реакциях.
	var speed_limit := 1250.0 if is_fragment else 950.0
	if linear_velocity.length_squared() > speed_limit * speed_limit:
		linear_velocity = linear_velocity.normalized() * speed_limit
	angular_velocity = clampf(angular_velocity, -12.0 if is_fragment else -7.0, 12.0 if is_fragment else 7.0)


func _build_visual_nodes() -> void:
	if _fill == null:
		_fill = Polygon2D.new()
		_fill.name = "Polygon2D"
		_fill.z_index = 1
		add_child(_fill)
	_fill.polygon = polygon
	_fill.color = _body_color
	queue_redraw()


func _build_collision() -> void:
	if _collision == null:
		_collision = CollisionPolygon2D.new()
		_collision.name = "CollisionPolygon2D"
		_collision.build_mode = CollisionPolygon2D.BUILD_SOLIDS
		add_child(_collision)
	_collision.polygon = polygon


## Переиспользование исходного объекта из пула.
func activate_at(spawn_position: Vector2, spawn_velocity: Vector2, spin: float) -> void:
	is_retiring = false
	is_dust = false
	stuck = false
	slice_depth = 0
	slices_taken = 0
	can_slice_again = true
	_cracks.clear()
	cut_edge = PackedVector2Array()
	_flash = 0.0
	_spawn_time = 0.0
	_age = 0.0
	_melt_started = -1.0
	modulate = Color.WHITE
	melt_after = -1.0
	stage = 0
	_stage_ready_to_split = false
	_stage_melt_timer = -1.0
	_stage_dissolving = false
	_stage_changed = false

	# Сбрасываем возможные настройки предыдущей головоломки.
	body_radius = _default_radius
	mass = _default_mass
	score = _default_score
	slices_required = _default_slices_required
	min_slice_speed = _default_min_slice_speed
	target_fragments = _default_fragment_target
	max_slice_depth = 3
	min_area_to_slice = 55.0
	_shape_override = ""
	_child_melt_time = -1.0
	_has_sprite = false
	sprite_name = ""
	polygon = _make_polygon(kind, body_radius)

	position = spawn_position
	rotation = randf_range(-PI, PI)
	linear_velocity = spawn_velocity
	angular_velocity = spin
	gravity_scale = 0.82
	scale = Vector2.ONE
	freeze = false
	sleeping = false
	visible = true
	collision_layer = LAYER_OBJECTS
	collision_mask = LAYER_OBJECTS | LAYER_FRAGMENTS
	set_process(true)
	set_physics_process(true)
	_register_groups()
	_choose_palette()
	sprite_name = _default_sprite_for_kind()
	_load_stage_config()
	polygon = _make_polygon(kind, body_radius)
	_build_visual_nodes()
	_build_collision()
	apply_sprite()
	if kind == Kind.BOMB:
		_build_bomb_visual()


## Дополнительная настройка исходного объекта в головоломке.
func configure_initial(config: Dictionary) -> void:
	var size_scale := clampf(float(config.get("size", 1.0)), 0.45, 3.0)
	body_radius = _default_radius * size_scale
	mass = maxf(0.05, _default_mass * size_scale * size_scale)
	_shape_override = String(config.get("shape", ""))
	max_slice_depth = clampi(int(config.get("slices", 3)), 1, 12)
	slices_required = maxi(1, int(config.get("required", _default_slices_required)))
	min_slice_speed = float(config.get("min_speed", _default_min_slice_speed))
	_child_melt_time = float(config.get("melt", -1.0))
	if _shape_override != "":
		# Для особых форм оставляем процедурный неон.
		sprite_name = ""
	elif config_type == "composite":
		sprite_name = "composite"
	elif config_type == "frozen_fruit":
		sprite_name = "apple"
	elif kind == Kind.STONE and size_scale >= 1.35:
		sprite_name = "boulder"
	elif sprite_name == "":
		sprite_name = _default_sprite_for_kind()
	_load_stage_config()
	polygon = _make_polygon(kind, body_radius)
	_build_visual_nodes()
	_build_collision()
	apply_stage_texture()


## Загрузить правила stage-системы для текущего типа и спрайта.
func _load_stage_config() -> void:
	if is_fragment:
		return
	if config_type == "":
		config_type = ObjectConfig.type_for_kind(kind)
	_stage_config = ObjectConfig.get_config(config_type, sprite_name)
	max_stage = maxi(1, int(_stage_config.get("max_stage", 1)))
	textures.clear()
	for texture_name in _stage_config.get("textures", []):
		textures.append(String(texture_name))
	slice_speed_threshold = float(_stage_config.get("slice_speed_threshold", 0.0))
	is_multi_stage = String(_stage_config.get("behavior", "split")) != "bomb"
	stage = 0
	_stage_ready_to_split = false
	_stage_changed = false
	_stage_melt_timer = -1.0
	_stage_dissolving = false
	_stage_base_radius = body_radius
	_stage_base_mass = mass
	var pieces := int(_stage_config.get("pieces", target_fragments))
	if pieces > 0:
		target_fragments = clampi(pieces, 2, 10)
	if _shape_override == "" and not textures.is_empty():
		sprite_name = textures[0]


## Переход стадии. Метод возвращает через should_split_now(), пора ли
## создавать физические осколки. Геометрию режет SliceSystem.
func on_slice(impulse: Vector2) -> void:
	if is_fragment or kind == Kind.BOMB or not is_multi_stage:
		return
	_stage_changed = false
	var behavior := String(_stage_config.get("behavior", "split"))
	if behavior == "one_shot_split":
		stage = max_stage
	else:
		stage = mini(stage + 1, max_stage)
	_stage_ready_to_split = stage >= int(_stage_config.get("split_stage", max_stage))
	_stage_changed = true

	var stage_melt := float(_stage_config.get("stage_melt", -1.0))
	if not _stage_ready_to_split and stage > 0 and stage_melt > 0.0:
		_stage_melt_timer = stage_melt
	else:
		_stage_melt_timer = -1.0

	_apply_stage_visual()
	_flash = 1.0
	apply_central_impulse(impulse)
	queue_redraw()
	if _stage_ready_to_split:
		split_into_pieces(int(_stage_config.get("pieces", 2)), null)


## Точка расширения: SliceSystem сам создаёт геометрические осколки,
## потому что только у него есть линия реза и общий лимит 80.
func split_into_pieces(count: int, _piece_scene: PackedScene) -> void:
	split_requested.emit(self, count)


func should_split_now() -> bool:
	return _stage_ready_to_split


func get_stage_behavior() -> String:
	return String(_stage_config.get("behavior", "split"))


func get_stage_piece_count() -> int:
	return int(_stage_config.get("pieces", target_fragments))


func get_stage_piece_melt() -> float:
	return float(_stage_config.get("piece_melt", -1.0))


func get_stage_particles() -> String:
	return String(_stage_config.get("particles", "juice"))


func get_stage_texture_name() -> String:
	if textures.is_empty():
		return ""
	return textures[clampi(stage, 0, textures.size() - 1)]


func _apply_stage_visual() -> void:
	var scales: Array = _stage_config.get("stage_scales", [1.0])
	var factor := 1.0
	if not scales.is_empty():
		factor = float(scales[clampi(stage, 0, scales.size() - 1)])
	if absf(factor - 1.0) > 0.001:
		body_radius = _stage_base_radius * factor
		mass = maxf(0.05, _stage_base_mass * factor * factor)
		polygon = _make_polygon(kind, body_radius)
		_build_visual_nodes()
		_build_collision()
	apply_stage_texture()


func apply_stage_texture() -> void:
	if is_fragment:
		return
	if _shape_override != "":
		# Процедурная форма не должна получить чужую текстуру из пула.
		_has_sprite = false
		if _fill != null:
			_fill.texture = null
			_fill.uv = PackedVector2Array()
			_fill.color = _body_color
		return
	if textures.is_empty():
		return
	sprite_name = textures[clampi(stage, 0, textures.size() - 1)]
	if _fill != null:
		apply_sprite()


## Трещина без импульса — для промежуточной стадии.
func add_stage_crack(global_a: Vector2, global_b: Vector2) -> void:
	var inverse := global_transform.affine_inverse()
	var local_a := inverse * global_a
	var local_b := inverse * global_b
	var hits := Geometry2D.intersect_polyline_with_polygon(
		PackedVector2Array([local_a, local_b]), polygon
	)
	var crack := PolygonCutter.intersection_edge(hits)
	if crack.size() < 2:
		var center := PolygonCutter.centroid_of(polygon)
		var direction := (local_b - local_a).normalized()
		if direction.length_squared() < 0.001:
			direction = Vector2.RIGHT
		crack = PackedVector2Array([center - direction * body_radius, center + direction * body_radius])
	_cracks.append(crack)
	_flash = 1.0
	queue_redraw()


func _auto_melt_stage() -> void:
	if _stage_dissolving:
		return
	_stage_dissolving = true
	stage = max_stage
	_stage_melt_timer = -1.0
	collision_layer = 0
	collision_mask = 0
	_melt_started = _age
	if _stage_config.get("particles", "") == "ice":
		var effects := get_tree().get_first_node_in_group("effects")
		if effects != null and effects.has_method("juice"):
			effects.call("juice", global_position, _accent, 18, 300.0)


func set_visual_jitter(offset: Vector2) -> void:
	if _fill != null:
		_fill.position = offset


func alert_near_swipe() -> void:
	if _bomb_visual != null and _bomb_visual.has_method("alert"):
		_bomb_visual.call("alert")


## Настройка нового осколка. Вызывается до добавления Fragment в дерево.
func setup_fragment(
	local_polygon: PackedVector2Array,
	color: Color,
	accent: Color,
	edge_local: PackedVector2Array,
	depth: int,
	depth_limit: int,
	can_again: bool,
	area_limit: float,
	melt_time: float,
	mass_value: float,
	source_kind: Kind,
	dust: bool = false
) -> void:
	is_fragment = true
	is_multi_stage = false
	stage = 0
	max_stage = 0
	textures.clear()
	slice_speed_threshold = 0.0
	_stage_ready_to_split = false
	_stage_melt_timer = -1.0
	polygon = local_polygon
	_accent = accent
	_body_color = color
	cut_edge = edge_local
	slice_depth = depth
	max_slice_depth = maxi(depth, depth_limit)
	can_slice_again = can_again
	min_area_to_slice = area_limit
	melt_after = melt_time
	mass = maxf(0.12, mass_value)
	kind = source_kind
	is_dust = dust
	score = 0
	body_radius = 10.0
	for point in polygon:
		body_radius = maxf(body_radius, point.length())


## Возврат исходного объекта в пул.
func deactivate() -> void:
	is_retiring = true
	_unregister_groups()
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
	if is_fragment:
		is_retiring = true
		remove_from_group("fragments")
		remove_from_group("slice_objects")
		queue_free()
		return
	ObjectPool.release(self)


func _register_groups() -> void:
	if not is_in_group("slice_objects"):
		add_to_group("slice_objects")
	if is_fragment:
		if not is_in_group("fragments"):
			add_to_group("fragments")
	else:
		if not is_in_group("objects"):
			add_to_group("objects")


func _unregister_groups() -> void:
	remove_from_group("objects")
	remove_from_group("fragments")
	remove_from_group("slice_objects")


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


func get_slice_area() -> float:
	return PolygonCutter.polygon_area(polygon)


func get_children_melt_time() -> float:
	if _child_melt_time > 0.0:
		return _child_melt_time
	if kind == Kind.ICE:
		return 2.0
	return -1.0


## Натянуть спрайт из objects_sheet на полигон исходного объекта.
func apply_sprite(override_name: String = "") -> bool:
	if is_fragment or _fill == null:
		return false
	if override_name != "":
		sprite_name = override_name
	var texture := AssetLibrary.get_tex("objects", sprite_name)
	if texture == null:
		_has_sprite = false
		_fill.texture = null
		_fill.uv = PackedVector2Array()
		_fill.color = _body_color
		return false
	_has_sprite = true
	_fill.texture = texture
	_fill.color = Color.WHITE
	_fill.uv = _build_uvs()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return true


func _build_uvs() -> PackedVector2Array:
	var uvs := PackedVector2Array()
	if polygon.is_empty():
		return uvs
	var min_point := polygon[0]
	var max_point := polygon[0]
	for point in polygon:
		min_point.x = minf(min_point.x, point.x)
		min_point.y = minf(min_point.y, point.y)
		max_point.x = maxf(max_point.x, point.x)
		max_point.y = maxf(max_point.y, point.y)
	var span := (max_point - min_point)
	if span.x <= 0.001 or span.y <= 0.001:
		return uvs
	for point in polygon:
		uvs.append(Vector2((point.x - min_point.x) / span.x, (point.y - min_point.y) / span.y))
	return uvs


func get_cut_sprite_name() -> String:
	if sprite_name == "":
		return ""
	var candidate := sprite_name + "_cut"
	if AssetLibrary.has_asset("objects", candidate):
		return candidate
	return ""


func _default_sprite_for_kind() -> String:
	match kind:
		Kind.FRUIT:
			return FRUIT_SPRITES[randi() % FRUIT_SPRITES.size()]
		Kind.STONE:
			return "stone"
		Kind.BOMB:
			return "bomb_red"
		Kind.ICE:
			return "ice_cube"
		Kind.WOOD:
			return "wood"
		Kind.STAR:
			return "star"
		Kind.GLASS:
			return "glass_shard"
	return ""


func is_melting() -> bool:
	return _melt_started >= 0.0


func set_stuck() -> void:
	if is_melting():
		return
	stuck = true
	freeze = true
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	_flash = 0.6
	queue_redraw()


func release_stuck(direction: Vector2, swipe_speed: float) -> void:
	if not stuck:
		return
	stuck = false
	freeze = false
	linear_velocity = direction.normalized() * clampf(swipe_speed * 0.55, 260.0, 760.0)
	angular_velocity += randf_range(-4.0, 4.0)
	_flash = 1.0
	queue_redraw()


## Быстрый свайп нужен камню. Осколки дополнительно проверяют глубину и площадь.
func accepts_slice_at(speed: float) -> bool:
	if not sliceable or is_melting():
		return false
	if is_fragment:
		if not can_slice_again or slice_depth >= max_slice_depth:
			return false
		if get_slice_area() < min_area_to_slice:
			return false
	if not is_fragment and slice_speed_threshold > 0.0 and speed < slice_speed_threshold:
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

	var impulse := swipe_direction.normalized() * (60.0 * clampf(swipe_speed / 1200.0, 0.25, 1.4))
	apply_central_impulse(impulse)
	apply_torque_impulse(randf_range(-1.0, 1.0) * 6.0)


func _start_melt() -> void:
	_melt_started = _age
	collision_layer = 0
	collision_mask = 0
	angular_velocity += randf_range(-2.0, 2.0)


func _on_body_entered(body: Node) -> void:
	if not is_fragment or _melt_started >= 0.0 or stuck or _impact_cooldown > 0.0:
		return
	if body is ObjectBase:
		var other := body as ObjectBase
		if other == self or other.is_retiring:
			return
		var relative_speed := (linear_velocity - other.linear_velocity).length()
		if relative_speed > 500.0:
			_impact_cooldown = 0.35
			impacted.emit(self, other, global_position)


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
		Kind.GLASS:
			_accent = Color("a9f7ff")
			_body_color = Color("2c5872").lerp(Color("a9f7ff"), 0.24)
		_:
			_accent = Color.WHITE
			_body_color = Color("444466")


func _make_polygon(shape: Kind, radius: float) -> PackedVector2Array:
	if _shape_override != "":
		match _shape_override:
			"hex":
				return _faceted_polygon(radius, 6, 0.02)
			"octagon":
				return _faceted_polygon(radius, 8, 0.03)
			"square":
				return _chamfered_box(radius * 0.9, radius * 0.9)
			"star":
				return _star_polygon(radius * 1.12, radius * 0.46, 5)
			"ring":
				return _ring_outline(radius, 22, 1.0, 0.72)
			"glass":
				return _bumpy_circle(radius, 9, 0.16)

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
		Kind.GLASS:
			return _bumpy_circle(radius, 9, 0.16)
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


func _ring_outline(radius: float, count: int, outer: float, inner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(count):
		var angle := -PI * 0.5 + TAU * float(i) / float(count)
		var r := radius * (outer if i % 2 == 0 else inner)
		points.append(Vector2(cos(angle), sin(angle)) * r)
	return points


func _chamfered_box(half_width: float, half_height: float) -> PackedVector2Array:
	var cut := minf(half_width, half_height) * 0.34
	return PackedVector2Array([
		Vector2(-half_width + cut, -half_height),
		Vector2(half_width - cut, -half_height),
		Vector2(half_width, -half_height + cut),
		Vector2(half_width, half_height - cut),
		Vector2(half_width - cut, half_height),
		Vector2(-half_width + cut, half_height),
		Vector2(-half_width, half_height - cut),
		Vector2(-half_width, -half_height + cut),
	])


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

	if is_fragment:
		_draw_fragment()
		return

	var glow := _accent
	glow.a = 0.16 + 0.05 * sin(_pulse * 2.6)
	_draw_closed_polyline(polygon, glow, 13.0)
	_draw_closed_polyline(polygon, Color(_accent, 0.75), 2.2)
	_draw_closed_polyline(polygon, Color("ffffff", 0.55), 1.0)

	var highlight := PackedVector2Array()
	var stride := maxi(1, polygon.size() / 4)
	for i in range(stride):
		highlight.append(polygon[i])
	if highlight.size() >= 2:
		draw_polyline(highlight, Color(_accent.lightened(0.4), 0.5), 3.0, true)

	for crack in _cracks:
		draw_polyline(crack, Color(0.03, 0.02, 0.07, 0.95), 4.0, true)
		draw_polyline(crack, Color(_accent.lightened(0.5), 0.85), 1.2, true)

	if _has_sprite:
		if _flash > 0.0:
			draw_colored_polygon(polygon, Color(1.0, 0.9, 0.95, _flash * 0.35))
		return

	if _shape_override == "ring":
		draw_circle(Vector2.ZERO, body_radius * 0.48, Color("080817"))
		draw_arc(Vector2.ZERO, body_radius * 0.48, 0.0, TAU, 40, Color(_accent, 0.55), 2.0, true)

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
	elif kind == Kind.GLASS:
		_draw_glass_details()

	if _flash > 0.0:
		draw_colored_polygon(polygon, Color(1.0, 0.9, 0.95, _flash * 0.35))


func _draw_fragment() -> void:
	var glow := _accent
	glow.a = 0.2
	var closed := polygon.duplicate()
	closed.append(polygon[0])
	draw_polyline(closed, glow, 10.0, true)
	draw_polyline(closed, Color(_accent, 0.9), 2.0, true)

	if cut_edge.size() >= 2:
		draw_line(cut_edge[0], cut_edge[1], Color(1.0, 0.95, 0.9, 0.72), 1.8, true)
		var dir := cut_edge[1] - cut_edge[0]
		for i in range(3):
			var t := 0.18 + 0.28 * float(i)
			var point := cut_edge[0] + dir * t
			var inward := point.normalized() * 5.0
			draw_line(point, point + inward + dir.normalized() * 3.0, Color(0.03, 0.02, 0.06, 0.7), 1.4, true)

	if stuck:
		for i in range(3):
			var angle := _pulse * 0.8 + TAU * float(i) / 3.0
			var start := Vector2.from_angle(angle) * body_radius * 0.4
			draw_line(start, start * 1.35, Color("d7ff74", 0.75), 2.0, true)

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


func _draw_glass_details() -> void:
	var r := body_radius
	for i in range(3):
		var angle := -0.8 + float(i) * 0.8
		var a := Vector2.from_angle(angle) * r * 0.15
		var b := Vector2.from_angle(angle + 0.4) * r * 0.85
		draw_line(a, b, Color(0.9, 0.98, 1.0, 0.35), 1.5, true)


func _draw_closed_polyline(points: PackedVector2Array, color: Color, width: float) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, color, width, true)
