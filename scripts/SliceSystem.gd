class_name SliceSystem
extends Node2D
## Свайп-разрез: ввод, проверка пересечений, разбиение полигонов и осколки.

signal object_sliced(object: ObjectBase, fragment_count: int, swipe_speed: float)
signal object_partially_sliced(object: ObjectBase, point: Vector2)
signal bomb_hit(bomb: ObjectBase)
signal cut_blocked(point: Vector2)
signal impact_feedback(strength: float)

const FRAGMENT_SCENE := preload("res://scenes/Fragment.tscn")
const FRUIT_SCENE := preload("res://scenes/Objects/Fruit.tscn")
const STONE_SCENE := preload("res://scenes/Objects/Stone.tscn")
const MAX_FRAGMENTS := 80
const MAX_TRAIL_POINTS := 72
const MIN_POINT_DISTANCE := 3.5
const CHAIN_SPEED_THRESHOLD := 500.0

@export var trail_color: Color = Color("8cf7ff")
@export var min_swipe_speed_for_stone: float = 0.0

var _active: bool = true
var _drawing: bool = false
var _points: PackedVector2Array = PackedVector2Array()
var _point_times: PackedInt64Array = PackedInt64Array()
var _cut_this_stroke: Dictionary = {}
var _stroke_distance: float = 0.0
var _stroke_started_ms: int = 0
var _last_tap_ms: int = -1000
var _last_tap_position: Vector2 = Vector2.ZERO
var _touch_index: int = -1

var _trail: Line2D
var _trail_glow: Line2D
var _trail_alpha: float = 0.0
var _effects: Node2D
var _fragments_root: Node2D
var _objects_root: Node2D
var _gravity: Node
var _hitstop_active: bool = false


func _ready() -> void:
	z_index = 30
	_fragments_root = get_parent().get_node_or_null("Fragments")
	_objects_root = get_parent().get_node_or_null("Objects")
	_effects = get_parent().get_node_or_null("Effects")
	_gravity = get_parent().get_node_or_null("Gravity")
	_create_trail()
	set_process(true)


func set_active(value: bool) -> void:
	_active = value
	if not value:
		_drawing = false
		_trail_alpha = 0.0
		_update_trail_visibility()


func _create_trail() -> void:
	_trail_glow = Line2D.new()
	_trail_glow.name = "TrailGlow"
	_trail_glow.width = 23.0
	_trail_glow.default_color = Color(trail_color, 0.16)
	_trail_glow.antialiased = true
	_trail_glow.joint_mode = Line2D.LINE_JOINT_ROUND
	_trail_glow.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_glow.end_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_glow.z_index = -1
	add_child(_trail_glow)

	_trail = Line2D.new()
	_trail.name = "Trail"
	_trail.width = 4.5
	_trail.default_color = Color(trail_color.lightened(0.35), 0.95)
	_trail.antialiased = true
	_trail.joint_mode = Line2D.LINE_JOINT_ROUND
	_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_trail)
	_update_trail_visibility()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch_index == -1:
			_touch_index = touch.index
			_begin_stroke(touch.position)
		elif not touch.pressed and touch.index == _touch_index:
			_end_stroke(touch.position)
			_touch_index = -1
		return

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_append_screen_point(drag.position)
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.pressed:
			_begin_stroke(mouse_button.position)
		else:
			_end_stroke(mouse_button.position)
		return

	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _drawing and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_append_screen_point(motion.position)


func _begin_stroke(screen_position: Vector2) -> void:
	_drawing = true
	_cut_this_stroke.clear()
	_points.clear()
	_point_times.clear()
	_stroke_distance = 0.0
	_stroke_started_ms = Time.get_ticks_msec()
	_trail_alpha = 1.0
	_trail_glow.modulate.a = 1.0
	_trail.modulate.a = 1.0
	var world := _screen_to_world(screen_position)
	_points.append(world)
	_point_times.append(Time.get_ticks_usec())
	_update_trail_geometry()
	_update_trail_visibility()


func _append_screen_point(screen_position: Vector2) -> void:
	if not _drawing:
		return
	var world := _screen_to_world(screen_position)
	_append_world_point(world)


func _append_world_point(world: Vector2) -> void:
	if _points.is_empty():
		_points.append(world)
		_point_times.append(Time.get_ticks_usec())
		return

	var previous := _points[_points.size() - 1]
	var distance := previous.distance_to(world)
	if distance < MIN_POINT_DISTANCE:
		return

	var now := Time.get_ticks_usec()
	var previous_time := _point_times[_point_times.size() - 1]
	var dt := maxf(0.001, float(now - previous_time) / 1_000_000.0)
	var speed := clampf(distance / dt, 0.0, 7000.0)

	_stroke_distance += distance
	_points.append(world)
	_point_times.append(now)
	if _points.size() > MAX_TRAIL_POINTS:
		_points.remove_at(0)
		_point_times.remove_at(0)

	_update_trail_geometry()
	_update_trail_visibility()
	_process_segment(previous, world, speed)


func _end_stroke(screen_position: Vector2) -> void:
	if not _drawing:
		return
	_append_screen_point(screen_position)
	_drawing = false

	var elapsed := Time.get_ticks_msec() - _stroke_started_ms
	var was_tap := _stroke_distance < 26.0 and elapsed < 380
	_check_double_tap(screen_position, was_tap)

	_trail_alpha = 1.0


func _check_double_tap(screen_position: Vector2, was_tap: bool) -> void:
	if not was_tap:
		return
	var now := Time.get_ticks_msec()
	if now - _last_tap_ms <= 340 and screen_position.distance_to(_last_tap_position) < 70.0:
		_last_tap_ms = -1000
		if is_instance_valid(_gravity) and _gravity.has_method("flip"):
			_gravity.call("flip")
	else:
		_last_tap_ms = now
		_last_tap_position = screen_position


func _process(delta: float) -> void:
	if not _drawing and _trail_alpha > 0.0:
		_trail_alpha = maxf(0.0, _trail_alpha - delta * 6.5)
		_trail_glow.modulate.a = _trail_alpha * 0.8
		_trail.modulate.a = _trail_alpha
		if _trail_alpha <= 0.0:
			_update_trail_visibility()


func _update_trail_geometry() -> void:
	if _trail == null:
		return
	_trail.points = _points
	_trail_glow.points = _points


func _update_trail_visibility() -> void:
	var visible_now := _points.size() >= 2 and _trail_alpha > 0.0
	if _trail:
		_trail.visible = visible_now
	if _trail_glow:
		_trail_glow.visible = visible_now


func _screen_to_world(screen_position: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen_position


## Обработать один сегмент свайпа против всех живых объектов.
func _process_segment(a: Vector2, b: Vector2, speed: float) -> void:
	var objects := get_tree().get_nodes_in_group("slice_objects")
	for node in objects:
		if not _active:
			return
		if not is_instance_valid(node):
			continue
		var object := node as ObjectBase
		if object == null or object.is_queued_for_deletion() or object.is_retiring:
			continue
		if _cut_this_stroke.has(object):
			continue

		var global_polygon := object.get_global_polygon()
		var swipe_direction := (b - a).normalized()
		if swipe_direction.length_squared() < 0.01:
			swipe_direction = Vector2.RIGHT

		# Бомба «тикает» и дрожит уже при приближении свайпа.
		if object.kind == ObjectBase.Kind.BOMB:
			if _distance_to_segment(object.global_position, a, b) <= object.body_radius + 46.0:
				object.alert_near_swipe()

		if not _segment_hits_polygon(a, b, global_polygon):
			continue

		# Прилипший к липкой стене осколок не режется, а отрывается свайпом.
		if object.stuck:
			_cut_this_stroke[object] = true
			object.release_stuck(swipe_direction, speed)
			_spawn_sparks(object.global_position, Color("d7ff74"), 12)
			impact_feedback.emit(0.4)
			continue

		if object.kind == ObjectBase.Kind.BOMB:
			_cut_this_stroke[object] = true
			bomb_hit.emit(object)
			impact_feedback.emit(1.6)
			continue

		if not object.accepts_slice_at(speed):
			_cut_this_stroke[object] = true
			object.apply_central_impulse(swipe_direction * 35.0)
			_spawn_sparks(object.global_position, object.get_accent_color(), 8)
			cut_blocked.emit(object.global_position)
			continue

		_cut_this_stroke[object] = true
		_attempt_cut(object, a, b, swipe_direction, speed)


## Пересечение отрезка и полигона. Используем Geometry2D, как требует ТЗ,
## плюс отдельную проверку концов отрезка (если свайп начался внутри объекта).
func _segment_hits_polygon(a: Vector2, b: Vector2, polygon: PackedVector2Array) -> bool:
	if polygon.size() < 3:
		return false
	if Geometry2D.is_point_in_polygon(a, polygon) or Geometry2D.is_point_in_polygon(b, polygon):
		return true
	var hits := Geometry2D.intersect_polyline_with_polygon(
		PackedVector2Array([a, b]), polygon
	)
	return not hits.is_empty()


func _attempt_cut(
	object: ObjectBase,
	a: Vector2,
	b: Vector2,
	swipe_direction: Vector2,
	speed: float
) -> void:
	if not is_instance_valid(object) or object.is_retiring:
		return

	var stage_split := false
	var stage_behavior := ""

	# Исходный объект сначала проходит стадии: трещина → распад.
	if not object.is_fragment and object.is_multi_stage:
		stage_behavior = object.get_stage_behavior()
		var impulse_strength := clampf(85.0 + speed * 0.07, 95.0, 260.0)
		object.on_slice(swipe_direction * impulse_strength)
		if not object.should_split_now():
			object.add_stage_crack(a, b)
			_spawn_stage_advance_feedback(object)
			object_partially_sliced.emit(object, _cut_center(object, a, b))
			impact_feedback.emit(0.45)
			_hitstop(0.03)
			return
		if stage_behavior == "composite":
			_split_composite(object, swipe_direction, speed)
			return
		stage_split = true

	var global_polygon := object.get_global_polygon()
	var halves := PolygonCutter.split_polygon(global_polygon, a, b)
	if halves.size() < 2:
		_spawn_sparks(object.global_position, object.get_accent_color(), 5)
		return

	var child_depth := object.slice_depth + 1 if object.is_fragment else 1
	var desired_count := 2
	var melt_time := object.melt_after if object.is_fragment else object.get_children_melt_time()
	if stage_split:
		desired_count = clampi(object.get_stage_piece_count(), 2, 10)
		melt_time = object.get_stage_piece_melt()
	elif not object.is_fragment:
		desired_count = clampi(object.target_fragments, 2, 10)

	var can_again := child_depth < object.max_slice_depth and melt_time <= 0.0
	var is_dust := not can_again and melt_time <= 0.0
	var pieces := halves
	if desired_count > 2:
		pieces = _fracture_to_count(halves, desired_count, object.body_radius)

	var accent := object.get_accent_color()
	var body_color := object.get_body_color()
	var inherited_velocity := object.linear_velocity
	var inherited_spin := object.angular_velocity
	var source_mass := object.mass
	var total_area := maxf(1.0, PolygonCutter.polygon_area(global_polygon))
	var real_count := 0

	for piece in pieces:
		var area := PolygonCutter.polygon_area(piece)
		if area < PolygonCutter.MIN_AREA:
			continue
		var mass_fraction := clampf(area / total_area, 0.08, 0.92)
		_spawn_fragment(
			piece,
			a,
			b,
			swipe_direction,
			speed,
			inherited_velocity,
			inherited_spin,
			source_mass * mass_fraction,
			accent,
			body_color,
			melt_time,
			child_depth,
			object.max_slice_depth,
			can_again,
			object.min_area_to_slice,
			object.kind,
			is_dust
		)
		real_count += 1

	_spawn_split_feedback(object, a, b, stage_split)

	object_sliced.emit(object, real_count, speed)
	impact_feedback.emit(1.0)
	_hitstop(0.05)
	object.retire()


## Специальный распад композита: фруктовая и каменная сущности.
func _split_composite(object: ObjectBase, swipe_direction: Vector2, speed: float) -> void:
	var normal := Vector2(-swipe_direction.y, swipe_direction.x)
	var inherited_velocity := object.linear_velocity
	var inherited_spin := object.angular_velocity
	var configs := [
		{"scene": FRUIT_SCENE, "side": 1.0, "slices": 3},
		{"scene": STONE_SCENE, "side": -1.0, "slices": 2},
	]
	for item in configs:
		var scene: PackedScene = item["scene"]
		var node := ObjectPool.acquire(scene, scene.resource_path)
		if not node is ObjectBase:
			if node != null:
				node.queue_free()
			continue
		var part := node as ObjectBase
		_objects_root.add_child(part)
		var direction := normal * float(item["side"])
		var part_velocity := inherited_velocity + direction * clampf(90.0 + speed * 0.08, 100.0, 300.0)
		part.activate_at(object.global_position + direction * 22.0, part_velocity, inherited_spin + float(item["side"]) * 1.6)
		part.configure_initial({
			"size": 0.72,
			"slices": int(item["slices"]),
			"shape": "",
			"frozen": false,
		})
		part.freeze = false

	_sprite_burst("composite_cracked", object.global_position, object.body_radius * 2.8, 0.24)
	_spawn_juice(object.global_position, Color("ff8b3d"), 18)
	_spawn_sparks(object.global_position, Color("9bb0d0"), 12)
	object_sliced.emit(object, 2, speed)
	impact_feedback.emit(1.2)
	_hitstop(0.05)
	object.retire()


func _spawn_stage_advance_feedback(object: ObjectBase) -> void:
	var stage_texture := object.get_stage_texture_name()
	if stage_texture != "":
		_sprite_burst(stage_texture, object.global_position, object.body_radius * 2.5, 0.22)
	match object.kind:
		ObjectBase.Kind.ICE:
			_spawn_ice(object.global_position, object.get_accent_color())
		ObjectBase.Kind.STONE:
			_spawn_sparks(object.global_position, Color("9bb0d0"), 16)
		ObjectBase.Kind.WOOD:
			_spawn_sparks(object.global_position, Color("d18a4b"), 16)
		ObjectBase.Kind.GLASS:
			_spawn_sparks(object.global_position, Color("a9f7ff"), 14)
		_:
			if object.config_type == "frozen_fruit":
				_spawn_ice(object.global_position, Color("a9f7ff"))
			else:
				_spawn_juice(object.global_position, object.get_accent_color(), 12)


func _spawn_split_feedback(object: ObjectBase, a: Vector2, b: Vector2, stage_split: bool) -> void:
	var accent := object.get_accent_color()
	if stage_split:
		var stage_texture := object.get_stage_texture_name()
		if stage_texture != "":
			_sprite_burst(stage_texture, object.global_position, object.body_radius * 2.7, 0.2)
	if object.kind == ObjectBase.Kind.STAR:
		_spawn_confetti(object.global_position)
	elif object.kind == ObjectBase.Kind.ICE:
		_spawn_ice(_cut_center(object, a, b), accent)
		_sprite_burst("ice_particles", object.global_position, object.body_radius * 2.8, 0.3)
	elif object.kind == ObjectBase.Kind.STONE:
		_spawn_sparks(object.global_position, Color("b8c6dc"), 22)
	elif object.kind == ObjectBase.Kind.WOOD:
		_spawn_sparks(object.global_position, Color("d18a4b"), 18)
		_spawn_juice(object.global_position, Color("6b3a1f"), 10)
	elif object.kind == ObjectBase.Kind.GLASS:
		_spawn_sparks(object.global_position, Color("a9f7ff"), 24)
	else:
		_spawn_juice(object.global_position, accent, 18)

	if not object.is_fragment:
		var cut_sprite := object.get_cut_sprite_name()
		if cut_sprite != "" and not stage_split:
			_sprite_burst(cut_sprite, object.global_position, object.body_radius * 2.6, 0.16)


func _sprite_burst(sprite_name: String, world_position: Vector2, target_size: float, duration: float) -> void:
	if _effects and _effects.has_method("sprite_burst"):
		_effects.call("sprite_burst", "objects", sprite_name, world_position, target_size, duration)


func _distance_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var length_squared := ab.length_squared()
	if length_squared < 0.0001:
		return point.distance_to(a)
	var t := clampf((point - a).dot(ab) / length_squared, 0.0, 1.0)
	return point.distance_to(a + ab * t)


## Разбить половины на нужное количество кусков (стекло, камень и т.п.).
## Каждый дополнительный разрез увеличивает количество ровно на один.
func _fracture_to_count(halves: Array, desired: int, radius: float) -> Array:
	var result: Array = halves.duplicate()
	var safety := 0
	while result.size() < desired and safety < desired * 3:
		safety += 1
		var largest_index := 0
		var largest_area := -1.0
		for i in range(result.size()):
			var piece_area := PolygonCutter.polygon_area(result[i])
			if piece_area > largest_area:
				largest_area = piece_area
				largest_index = i

		if largest_area < PolygonCutter.MIN_AREA * 2.0:
			break

		var piece: PackedVector2Array = result[largest_index]
		var center := PolygonCutter.centroid_of(piece)
		var angle := randf_range(0.0, PI)
		var direction := Vector2.from_angle(angle) * maxf(radius * 0.9, 20.0)
		var subs := PolygonCutter.split_polygon(piece, center - direction, center + direction)
		if subs.size() >= 2:
			result.remove_at(largest_index)
			result.append(subs[0])
			result.append(subs[1])
		else:
			break
	return result


func _spawn_fragment(
	piece_global: PackedVector2Array,
	cut_a: Vector2,
	cut_b: Vector2,
	swipe_direction: Vector2,
	speed: float,
	inherited_velocity: Vector2,
	inherited_spin: float,
	mass_value: float,
	accent: Color,
	body_color: Color,
	melt_time: float,
	depth: int,
	depth_limit: int,
	can_again: bool,
	min_area: float,
	source_kind: ObjectBase.Kind,
	is_dust: bool
) -> void:
	var centroid := PolygonCutter.centroid_of(piece_global)
	var local_polygon := PackedVector2Array()
	local_polygon.resize(piece_global.size())
	for i in range(piece_global.size()):
		local_polygon[i] = piece_global[i] - centroid

	var cut_edge := _clip_edge(piece_global, cut_a, cut_b)
	var edge_local := PackedVector2Array()
	if cut_edge.size() >= 2:
		edge_local.append(cut_edge[0] - centroid)
		edge_local.append(cut_edge[1] - centroid)

	var fragment := FRAGMENT_SCENE.instantiate() as Fragment
	fragment.setup_fragment(
		local_polygon,
		body_color.darkened(0.22),
		accent,
		edge_local,
		depth,
		depth_limit,
		can_again,
		min_area,
		melt_time,
		maxf(0.12, mass_value),
		source_kind,
		is_dust
	)
	_fragments_root.add_child(fragment)
	fragment.position = centroid
	fragment.rotation = 0.0

	# Направление отталкивания — по нормали к разрезу. Импульс / масса
	# автоматически даёт тяжёлым каменным осколкам меньшую скорость.
	var normal := Vector2(-swipe_direction.y, swipe_direction.x)
	var side := signf((centroid - cut_a).dot(normal))
	var impulse_strength := clampf(88.0 + speed * 0.085, 95.0, 310.0)
	var impulse := swipe_direction * impulse_strength * 0.55
	impulse += normal * side * impulse_strength
	fragment.linear_velocity = inherited_velocity + impulse / fragment.mass
	fragment.angular_velocity = inherited_spin + side * (2.1 / sqrt(fragment.mass)) + randf_range(-2.0, 2.0)
	fragment.impacted.connect(_on_fragment_impacted)
	# Новый осколок нельзя разрезать тем же непрерывным свайпом.
	_cut_this_stroke[fragment] = true
	_enforce_fragment_limit()


func _enforce_fragment_limit() -> void:
	var fragments := get_tree().get_nodes_in_group("fragments")
	var excess := fragments.size() - MAX_FRAGMENTS
	if excess <= 0:
		return
	for i in range(excess):
		var old := fragments[i]
		if is_instance_valid(old):
			old.remove_from_group("fragments")
			old.remove_from_group("slice_objects")
			old.queue_free()


func _clip_edge(piece_global: PackedVector2Array, cut_a: Vector2, cut_b: Vector2) -> PackedVector2Array:
	var hits := Geometry2D.intersect_polyline_with_polygon(
		PackedVector2Array([cut_a, cut_b]), piece_global
	)
	return PolygonCutter.intersection_edge(hits)


func _on_fragment_impacted(fragment: ObjectBase, other: ObjectBase, contact_point: Vector2) -> void:
	if not _active or not is_instance_valid(other) or other.is_retiring:
		return
	if other.kind == ObjectBase.Kind.BOMB or other.stuck:
		return
	# Физический колбэк нельзя менять тела напрямую — откладываем на конец кадра.
	call_deferred("_perform_chain_cut", fragment, other, contact_point)


func _perform_chain_cut(fragment: ObjectBase, other: ObjectBase, contact_point: Vector2) -> void:
	if not _active or not is_instance_valid(fragment) or not is_instance_valid(other):
		return
	if other.is_retiring or other.is_queued_for_deletion():
		return
	var velocity := fragment.linear_velocity
	var speed := velocity.length()
	if speed < CHAIN_SPEED_THRESHOLD:
		return
	if not other.accepts_slice_at(speed):
		return
	var direction := velocity.normalized()
	var cut_direction := Vector2(-direction.y, direction.x)
	var a := contact_point - cut_direction * 150.0
	var b := contact_point + cut_direction * 150.0
	if not _segment_hits_polygon(a, b, other.get_global_polygon()):
		return
	_attempt_cut(other, a, b, direction, speed)
	_spawn_sparks(contact_point, other.get_accent_color(), 8)


func _cut_center(object: ObjectBase, a: Vector2, b: Vector2) -> Vector2:
	var hits := Geometry2D.intersect_polyline_with_polygon(
		PackedVector2Array([a, b]), object.get_global_polygon()
	)
	var edge := PolygonCutter.intersection_edge(hits)
	if edge.size() >= 2:
		return (edge[0] + edge[1]) * 0.5
	return object.global_position


func _hitstop(real_seconds: float) -> void:
	if _hitstop_active:
		return
	_hitstop_active = true
	Engine.time_scale = 0.12
	await get_tree().create_timer(real_seconds, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_active = false


func _spawn_juice(position: Vector2, color: Color, amount: int) -> void:
	if _effects and _effects.has_method("juice"):
		_effects.call("juice", position, color, amount)


func _spawn_sparks(position: Vector2, color: Color, amount: int) -> void:
	if _effects and _effects.has_method("sparks"):
		_effects.call("sparks", position, color, amount)


func _spawn_confetti(position: Vector2) -> void:
	if _effects and _effects.has_method("confetti"):
		_effects.call("confetti", position)


func _spawn_ice(position: Vector2, color: Color) -> void:
	if _effects and _effects.has_method("juice"):
		_effects.call("juice", position, color, 22, 330.0)
	if _effects and _effects.has_method("shockwave"):
		_effects.call("shockwave", position, color, 8.0, 95.0, 0.4)


func _exit_tree() -> void:
	if _hitstop_active:
		Engine.time_scale = 1.0
