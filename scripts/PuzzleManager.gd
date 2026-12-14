class_name PuzzleManager
extends Node
## Менеджер одной головоломки: загрузка данных, цели, препятствия,
## гравитация, таймер, победа и расчёт звёзд.

signal target_progress_changed(filled: int, total: int)
signal target_hit(world_position: Vector2)
signal fragment_lost(world_position: Vector2)
signal completed(success: bool)

const TARGET_SCENE := preload("res://scenes/PuzzleTarget.tscn")
const WORLD_SIZE := Vector2(720.0, 1280.0)

var puzzle_id: int = 1
var config: Dictionary = {}
var running: bool = false
var won: bool = false
var elapsed: float = 0.0
var time_left: float = 0.0
var time_limit: float = 0.0
var slices_used: int = 0
var filled_need: int = 0
var total_need: int = 0
var fail_reason: String = ""

var _targets: Array[PuzzleTarget] = []
var _objects: Node2D
var _targets_root: Node2D
var _props_root: Node2D
var _hud: GameHUD
var _effects: GameEffects
var _gravity: GravityManager
var _game: GameManager
var _alive_timer: float = 0.0


func setup(game: GameManager, id: int) -> void:
	_game = game
	puzzle_id = clampi(id, 1, PuzzleData.PUZZLE_COUNT)
	config = PuzzleData.get_puzzle(puzzle_id)
	if config.is_empty():
		push_error("Головоломка %d не найдена" % puzzle_id)
		return

	_objects = game.get_node("Objects")
	_targets_root = game.get_node("Targets")
	_props_root = game.get_node("PuzzleProps")
	_hud = game.get_node("HUDLayer/HUD")
	_effects = game.get_node("Effects")
	_gravity = game.get_node("Gravity")

	running = true
	won = false
	fail_reason = ""
	elapsed = 0.0
	time_limit = float(config.get("time_limit", 0.0))
	time_left = time_limit
	slices_used = 0
	_clear_puzzle_nodes()

	_build_targets()
	_build_obstacles()
	_spawn_objects()
	_configure_gravity()
	_update_target_hud()

	_hud.set_mode_title("ГОЛОВОЛОМКА  %02d / %d" % [puzzle_id, PuzzleData.PUZZLE_COUNT])
	_hud.set_lives(-1)
	_hud.set_retry_visible(true)
	_hud.set_hint(String(config.get("hint", "Осколки должны попасть в цели.")))
	_hud.announce("%02d" % puzzle_id, String(config.get("name", "ГОЛОВОЛОМКА")))


func tick(delta: float) -> void:
	if not running:
		return
	elapsed += delta
	if time_limit > 0.0:
		time_left = maxf(0.0, time_left - delta)
		if time_left <= 0.0:
			fail("ВРЕМЯ ВЫШЛО")
			return

	_alive_timer -= delta
	if _alive_timer <= 0.0:
		_alive_timer = 0.35
		# Бомбы — не ресурс для целей. Если полезных объектов и осколков
		# не осталось, заполнить оставшиеся цели уже невозможно.
		if not _has_useful_objects() and get_tree().get_nodes_in_group("fragments").is_empty():
			fail("ОСКОЛКИ ПОТЕРЯНЫ")


func _has_useful_objects() -> bool:
	for node in _objects.get_children():
		if node is ObjectBase:
			var object := node as ObjectBase
			if not object.is_retiring and object.kind != ObjectBase.Kind.BOMB:
				return true
	return false


func note_slice() -> void:
	if running:
		slices_used += 1


func notify_bomb() -> void:
	if running:
		fail("БОМБА ВЗОРВАЛАСЬ")


func notify_escape(_object: ObjectBase) -> void:
	# Исходный объект улетел за пределы поля. Проверка пустого поля
	# произойдёт автоматически в tick().
	_alive_timer = 0.0


func get_time_text() -> String:
	if time_limit <= 0.0:
		return "∞"
	var total := maxi(0, int(ceil(time_left)))
	return "%02d:%02d" % [int(total / 60), total % 60]


func get_stars() -> int:
	if not won:
		return 0
	var par := maxi(1, int(config.get("par", maxi(1, total_need - config.get("objects", []).size()))))
	if slices_used <= par:
		return 3
	if slices_used <= par + 2:
		return 2
	return 1


func get_summary() -> String:
	return "ЦЕЛИ: %d / %d\nРАЗРЕЗОВ: %d  ·  3★ ДО %d" % [
		filled_need, total_need, slices_used, maxi(1, int(config.get("par", 1)))
	]


func _clear_puzzle_nodes() -> void:
	for target in _targets:
		if is_instance_valid(target):
			target.queue_free()
	_targets.clear()
	for node in _props_root.get_children():
		node.queue_free()
	filled_need = 0


func _build_targets() -> void:
	var targets_data: Array = config.get("targets", [])
	total_need = 0
	for i in range(targets_data.size()):
		var data: Dictionary = targets_data[i]
		var pos_norm: Vector2 = data.get("pos", Vector2.ZERO)
		var radius_norm := float(data.get("radius", 0.07))
		var need := maxi(1, int(data.get("need", 1)))
		var radius := radius_norm * WORLD_SIZE.x
		var field := float(data.get("field", -1.0))
		if field <= 0.0:
			field = radius * 3.25
		else:
			field *= WORLD_SIZE.x
		var target := TARGET_SCENE.instantiate() as PuzzleTarget
		target.setup(i + 1, _to_world(pos_norm), radius, field, need)
		_targets_root.add_child(target)
		target.target_progress.connect(_on_target_progress)
		target.target_filled.connect(_on_target_filled)
		_targets.append(target)
		total_need += need


func _build_obstacles() -> void:
	for rect_norm in config.get("walls", []):
		var wall := PuzzleWall.new()
		wall.setup(_rect_to_world(rect_norm as Rect2))
		_props_root.add_child(wall)

	for rect_norm in config.get("spikes", []):
		var spikes := PuzzleSpikes.new()
		spikes.setup(_rect_to_world(rect_norm as Rect2))
		spikes.fragment_destroyed.connect(_on_fragment_destroyed)
		_props_root.add_child(spikes)

	for rect_norm in config.get("sticky", []):
		var sticky := PuzzleSticky.new()
		sticky.setup(_rect_to_world(rect_norm as Rect2))
		_props_root.add_child(sticky)

	for platform_data in config.get("platforms", []):
		var platform := PuzzlePlatform.new()
		platform.setup(
			_rect_to_world(platform_data.get("rect", Rect2(0.3, 0.5, 0.4, 0.03)) as Rect2),
			float(platform_data.get("spin", 25.0))
		)
		_props_root.add_child(platform)

	for portal_pair in config.get("portals", []):
		var radius := float(portal_pair.get("radius", 0.05)) * WORLD_SIZE.x
		var portal_a := PuzzlePortal.new()
		var portal_b := PuzzlePortal.new()
		portal_a.setup(_to_world(portal_pair.get("a", Vector2(0.25, 0.55))), radius, Color("8c6dff"))
		portal_b.setup(_to_world(portal_pair.get("b", Vector2(0.75, 0.55))), radius, Color("59f5ff"))
		portal_a.partner = portal_b
		portal_b.partner = portal_a
		_props_root.add_child(portal_a)
		_props_root.add_child(portal_b)

	for field_data in config.get("gravity_fields", []):
		var field := PuzzleGravityField.new()
		field.setup(
			_rect_to_world(field_data.get("rect", Rect2(0.5, 0.2, 0.45, 0.6)) as Rect2),
			field_data.get("direction", Vector2.UP),
			float(field_data.get("strength", 650.0))
		)
		_props_root.add_child(field)


func _spawn_objects() -> void:
	for object_data in config.get("objects", []):
		var pos_norm: Vector2 = object_data.get("pos", Vector2(0.5, 0.3))
		_game.spawn_puzzle_object(
			String(object_data.get("type", "fruit")),
			_to_world(pos_norm),
			object_data
		)


func _configure_gravity() -> void:
	var switch_every := float(config.get("gravity_switch_every", 0.0))
	var mode := String(config.get("gravity_mode", "fixed"))
	var auto := switch_every > 0.0 and mode != "fixed" and mode != "manual"
	var allow_flip := bool(config.get("allow_flip", mode == "manual"))
	var direction := _direction_from_name(String(config.get("gravity", "down")))
	var interval := switch_every if switch_every > 0.0 else 999.0
	_gravity.configure(interval, auto, direction, allow_flip, mode)
	_gravity.set_active(auto)
	_hud.set_gravity(direction)
	_hud.set_gravity_countdown(1.0 if not auto else 1.0, auto)


func _update_target_hud() -> void:
	_hud.set_objective("ЦЕЛИ: %d / %d" % [filled_need, total_need])
	target_progress_changed.emit(filled_need, total_need)


func _on_target_progress(target: PuzzleTarget, _received: int, _required: int) -> void:
	if not running:
		return
	filled_need = 0
	for item in _targets:
		if is_instance_valid(item):
			filled_need += item.received
	target_hit.emit(target.global_position)
	_update_target_hud()


func _on_target_filled(_target: PuzzleTarget) -> void:
	if not running:
		return
	if filled_need >= total_need:
		_complete()


func _on_fragment_destroyed(world_position: Vector2) -> void:
	fragment_lost.emit(world_position)


func _complete() -> void:
	if not running:
		return
	running = false
	won = true
	completed.emit(true)


func fail(reason: String) -> void:
	if not running:
		return
	running = false
	won = false
	fail_reason = reason
	completed.emit(false)


func _direction_from_name(value: String) -> Vector2:
	match value:
		"up":
			return Vector2.UP
		"left":
			return Vector2.LEFT
		"right":
			return Vector2.RIGHT
	return Vector2.DOWN


func _to_world(normalized: Vector2) -> Vector2:
	return Vector2(normalized.x * WORLD_SIZE.x, normalized.y * WORLD_SIZE.y)


func _rect_to_world(rect: Rect2) -> Rect2:
	return Rect2(
		rect.position.x * WORLD_SIZE.x,
		rect.position.y * WORLD_SIZE.y,
		rect.size.x * WORLD_SIZE.x,
		rect.size.y * WORLD_SIZE.y
	)
