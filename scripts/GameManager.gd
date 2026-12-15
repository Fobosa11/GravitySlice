class_name GameManager
extends Node2D
## Игровой менеджер: кампания, бесконечность и головоломки.
## Логика конкретной головоломки вынесена в PuzzleManager.

const WORLD_BOUNDS := Rect2(0.0, 0.0, 720.0, 1280.0)
const MAX_ACTIVE_OBJECTS := 12
const MAIN_SCENE := "res://scenes/Main.tscn"
const PUZZLE_SELECT_SCENE := "res://scenes/LevelSelect.tscn"

var TYPE_SCENES := {
	"fruit": preload("res://scenes/Objects/Fruit.tscn"),
	"stone": preload("res://scenes/Objects/Stone.tscn"),
	"bomb": preload("res://scenes/Objects/Bomb.tscn"),
	"ice": preload("res://scenes/Objects/Ice.tscn"),
	"wood": preload("res://scenes/Objects/Wood.tscn"),
	"star": preload("res://scenes/Objects/Star.tscn"),
	"glass": preload("res://scenes/Objects/Glass.tscn"),
}

var LEVELS := [
	{
		"name": "ФРУКТОВЫЙ САД",
		"duration": 30.0,
		"target": 90,
		"lives": 3,
		"spawn_interval": 1.15,
		"gravity_interval": 7.0,
		"weights": {"fruit": 72, "stone": 0, "bomb": 10, "ice": 10, "wood": 0, "star": 8},
	},
	{
		"name": "КАМЕННЫЙ ДОЖДЬ",
		"duration": 38.0,
		"target": 200,
		"lives": 3,
		"spawn_interval": 1.0,
		"gravity_interval": 6.0,
		"weights": {"fruit": 38, "stone": 25, "bomb": 10, "ice": 15, "wood": 5, "star": 7},
	},
	{
		"name": "НЕОНОВЫЙ ШТОРМ",
		"duration": 48.0,
		"target": 320,
		"lives": 4,
		"spawn_interval": 0.9,
		"gravity_interval": 4.8,
		"weights": {"fruit": 28, "stone": 18, "bomb": 13, "ice": 22, "wood": 12, "star": 7},
	},
]

@onready var _background: GameBackground = $Background
@onready var _objects: Node2D = $Objects
@onready var _fragments: Node2D = $Fragments
@onready var _effects: GameEffects = $Effects
@onready var _gravity: GravityManager = $Gravity
@onready var _slice: SliceSystem = $SliceSystem
@onready var _camera: Camera2D = $Camera2D
@onready var _hud: GameHUD = $HUDLayer/HUD
@onready var _puzzle_manager: PuzzleManager = $PuzzleManager

var _mode: int = Session.Mode.CAMPAIGN
var _current_level: int = 1
var _puzzle_index: int = 1
var _weights: Dictionary = {}
var _score: int = 0
var _best_at_start: int = 0
var _target_score: int = 0
var _lives: int = 3
var _time_left: float = 0.0
var _elapsed: float = 0.0
var _spawn_interval: float = 1.0
var _spawn_timer: float = 0.0
var _escape_timer: float = 0.0
var _running: bool = false
var _finished: bool = false
var _new_record_shown: bool = false
var _shake: float = 0.0
var _last_timer_text: String = ""
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_create_walls()
	_connect_signals()
	_mode = Session.mode
	_hud.set_score(0)
	_hud.set_standard_hint()
	_hud.set_gravity(_gravity.direction)
	_hud.set_retry_visible(false)
	_background.set_gravity(_gravity.direction)
	_effects.gravity_vector = _gravity.direction * _gravity.strength * 0.8

	match _mode:
		Session.Mode.CAMPAIGN:
			_setup_campaign()
		Session.Mode.ENDLESS:
			_setup_endless()
		Session.Mode.PUZZLE:
			_setup_puzzle()

	_running = true
	_slice.set_active(true)
	_update_hud_timer(true)


func _connect_signals() -> void:
	_slice.object_sliced.connect(_on_object_sliced)
	_slice.object_partially_sliced.connect(_on_object_partially_sliced)
	_slice.bomb_hit.connect(_on_bomb_hit)
	_slice.cut_blocked.connect(_on_cut_blocked)
	_slice.impact_feedback.connect(_on_impact_feedback)
	_gravity.gravity_changed.connect(_on_gravity_changed)
	_hud.retry_pressed.connect(_on_retry_pressed)
	_hud.menu_pressed.connect(_on_menu_pressed)
	_hud.next_pressed.connect(_on_next_pressed)

	_puzzle_manager.target_progress_changed.connect(_on_puzzle_targets_changed)
	_puzzle_manager.target_hit.connect(_on_puzzle_target_hit)
	_puzzle_manager.fragment_lost.connect(_on_puzzle_fragment_lost)
	_puzzle_manager.completed.connect(_on_puzzle_completed)


func _process(delta: float) -> void:
	_update_camera_shake(delta)
	if not _running:
		return

	_elapsed += delta

	if _gravity.auto_rotate:
		var ratio := _gravity.time_left / maxf(_gravity.interval, 0.01)
		_hud.set_gravity_countdown(ratio, true)

	_escape_timer -= delta
	if _escape_timer <= 0.0:
		_escape_timer = 0.18
		_check_escapes()

	match _mode:
		Session.Mode.CAMPAIGN:
			_process_campaign(delta)
		Session.Mode.ENDLESS:
			_process_endless(delta)
		Session.Mode.PUZZLE:
			_process_puzzle(delta)


func _process_campaign(delta: float) -> void:
	_time_left = maxf(0.0, _time_left - delta)
	_update_hud_timer()
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		if _objects.get_child_count() < MAX_ACTIVE_OBJECTS:
			_spawn_random_object(_weights)
			_spawn_timer = _spawn_interval * _rng.randf_range(0.82, 1.18)
		else:
			_spawn_timer = 0.2
	if _time_left <= 0.0:
		_finish(false, "ВРЕМЯ ВЫШЛО")


func _process_endless(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		if _objects.get_child_count() < MAX_ACTIVE_OBJECTS:
			_spawn_random_object(_endless_weights())
			_spawn_timer = maxf(0.55, 1.25 - _elapsed * 0.011) * _rng.randf_range(0.82, 1.18)
		else:
			_spawn_timer = 0.2
	_update_hud_timer()


func _process_puzzle(_delta: float) -> void:
	_puzzle_manager.tick(_delta)
	_update_hud_timer()


func _setup_campaign() -> void:
	_current_level = clampi(Session.level, 1, LEVELS.size())
	var cfg: Dictionary = LEVELS[_current_level - 1]
	_weights = cfg["weights"]
	_target_score = int(cfg["target"])
	_lives = int(cfg["lives"])
	_time_left = float(cfg["duration"])
	_spawn_interval = float(cfg["spawn_interval"])
	_spawn_timer = 0.9

	_hud.set_mode_title("КАМПАНИЯ  ·  УРОВЕНЬ %d / %d" % [_current_level, LEVELS.size()])
	_hud.set_objective("ЦЕЛЬ: %d" % _target_score)
	_hud.set_lives(_lives)
	_hud.set_score(0)
	_hud.set_standard_hint()
	_gravity.configure(float(cfg["gravity_interval"]), true, Vector2.DOWN, true)
	_gravity.set_active(true)
	_hud.announce("УРОВЕНЬ %d" % _current_level, String(cfg["name"]))


func _setup_endless() -> void:
	_lives = 3
	_time_left = 0.0
	_elapsed = 0.0
	_spawn_timer = 0.7
	_best_at_start = SaveManager.endless_best
	_hud.set_mode_title("БЕСКОНЕЧНОСТЬ")
	_hud.set_objective("РЕКОРД: %d" % _best_at_start)
	_hud.set_lives(_lives)
	_hud.set_score(0)
	_hud.set_standard_hint()
	_gravity.configure(5.0, true, Vector2.DOWN, true)
	_gravity.set_active(true)
	_hud.announce("БЕСКОНЕЧНОСТЬ", "ПРОЦЕДУРНЫЕ ВОЛНЫ · РЕКОРД %d" % _best_at_start)


func _setup_puzzle() -> void:
	_puzzle_index = clampi(Session.puzzle, 1, PuzzleData.PUZZLE_COUNT)
	_lives = -1
	_hud.set_lives(-1)
	_hud.set_score(0)
	_hud.set_retry_visible(true)
	_puzzle_manager.setup(self, _puzzle_index)
	_update_hud_timer(true)


## Создать исходный объект головоломки по описанию из PuzzleData.
func spawn_puzzle_object(type_name: String, world_position: Vector2, data: Dictionary) -> ObjectBase:
	var scene: PackedScene = TYPE_SCENES.get(type_name, TYPE_SCENES["fruit"])
	var node := ObjectPool.acquire(scene, scene.resource_path)
	if not node is ObjectBase:
		if node != null:
			node.queue_free()
		return null

	var object := node as ObjectBase
	_objects.add_child(object)
	object.activate_at(world_position, Vector2.ZERO, 0.0)
	object.configure_initial(data)
	object.rotation = deg_to_rad(float(data.get("angle", 0.0)))
	var velocity: Vector2 = data.get("velocity", Vector2.ZERO)
	if velocity is Vector2:
		object.linear_velocity = velocity
	object.freeze = bool(data.get("frozen", true))
	object.sleeping = false
	return object


func _create_walls() -> void:
	var wall_root := get_node_or_null("Walls")
	if wall_root == null:
		return
	var specs := [
		{"position": Vector2(-12.0, 640.0), "size": Vector2(24.0, 1280.0)},
		{"position": Vector2(732.0, 640.0), "size": Vector2(24.0, 1280.0)},
		{"position": Vector2(360.0, -12.0), "size": Vector2(720.0, 24.0)},
		{"position": Vector2(360.0, 1292.0), "size": Vector2(720.0, 24.0)},
	]
	for spec in specs:
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = spec["position"]
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = spec["size"]
		shape.shape = rect
		body.add_child(shape)
		wall_root.add_child(body)


func _spawn_random_object(weights: Dictionary) -> ObjectBase:
	if _objects.get_child_count() >= MAX_ACTIVE_OBJECTS:
		return null
	return _spawn_object(_pick_weighted_type(weights))


func _spawn_object(type_name: String, position_override = null, velocity_override = null) -> ObjectBase:
	var scene: PackedScene = TYPE_SCENES.get(type_name, TYPE_SCENES["fruit"])
	var node := ObjectPool.acquire(scene, scene.resource_path)
	if not node is ObjectBase:
		if node != null:
			node.queue_free()
		return null

	var object := node as ObjectBase
	_objects.add_child(object)
	var spawn_position: Vector2
	if position_override is Vector2:
		spawn_position = position_override
	else:
		spawn_position = _pick_spawn_position()
	var velocity: Vector2
	if velocity_override is Vector2:
		velocity = velocity_override
	else:
		velocity = Vector2(_rng.randf_range(-38.0, 38.0), _rng.randf_range(42.0, 92.0))
	object.activate_at(spawn_position, velocity, _rng.randf_range(-1.6, 1.6))
	return object


func _pick_spawn_position() -> Vector2:
	var best := Vector2(360.0, 220.0)
	for attempt in range(6):
		best = Vector2(_rng.randf_range(92.0, 628.0), _rng.randf_range(135.0, 340.0))
		var clear := true
		for node in _objects.get_children():
			if node is ObjectBase and (node as ObjectBase).global_position.distance_to(best) < 105.0:
				clear = false
				break
		if clear:
			break
	return best


func _pick_weighted_type(weights: Dictionary) -> String:
	var total := 0.0
	for key in weights.keys():
		total += maxf(0.0, float(weights[key]))
	if total <= 0.0:
		return "fruit"
	var roll := _rng.randf_range(0.0, total)
	for key in weights.keys():
		roll -= maxf(0.0, float(weights[key]))
		if roll <= 0.0:
			return String(key)
	return "fruit"


func _endless_weights() -> Dictionary:
	var t := _elapsed
	return {
		"fruit": maxi(30, 54 - int(t / 5.0)),
		"stone": 10 + mini(14, int(t / 12.0)),
		"ice": 10 + mini(12, int(t / 15.0)),
		"wood": mini(16, int(t / 10.0)),
		"star": 6,
		"bomb": mini(15, 6 + int(t / 15.0)),
	}


func _check_escapes() -> void:
	if _finished:
		return
	for node in get_tree().get_nodes_in_group("objects"):
		if _finished:
			break
		var object := node as ObjectBase
		if object == null or object.is_retiring or object.is_queued_for_deletion():
			continue
		if object.is_outside(WORLD_BOUNDS, 190.0):
			_handle_escape(object)


func _handle_escape(object: ObjectBase) -> void:
	if not is_instance_valid(object) or object.is_retiring:
		return
	if _mode == Session.Mode.PUZZLE:
		object.retire()
		_puzzle_manager.notify_escape(object)
		return
	if object.kind == ObjectBase.Kind.BOMB:
		object.retire()
		return

	_lives -= 1
	_hud.set_lives(_lives)
	_hud.flash(Color("ff4fa3"), 0.2)
	_hud.show_toast("ПРОПУЩЕНО  ·  ЖИЗНИ: %d" % maxi(_lives, 0))
	_apply_shake(8.0)
	object.retire()
	if _lives <= 0:
		_finish(false, "ЖИЗНИ ЗАКОНЧИЛИСЬ")


func _on_object_sliced(object: ObjectBase, fragment_count: int, _swipe_speed: float) -> void:
	if _finished or not is_instance_valid(object):
		return
	if _mode == Session.Mode.PUZZLE:
		_puzzle_manager.note_slice()

	if object.is_fragment:
		# Осколки не дают очков, но их разрез важен для головоломок.
		_hud.show_toast("ОСКОЛОК РАЗДЕЛЁН")
		return

	_score += object.score
	_hud.set_score(_score)
	_hud.pulse_score()

	var screen_position := get_viewport().get_canvas_transform() * object.global_position
	_hud.popup_points(screen_position, "+%d" % object.score, object.get_accent_color())
	if object.kind == ObjectBase.Kind.STAR:
		_hud.flash(Color("ffe66d"), 0.16)
		_hud.show_toast("ЗВЕЗДА  +%d" % object.score)
	elif object.kind == ObjectBase.Kind.ICE:
		_hud.show_toast("ЛЬДИНКА РАСТАЕТ")
	elif fragment_count >= 4:
		_hud.show_toast("ОБЪЕКТ РАСКОЛОТ")

	if _mode == Session.Mode.ENDLESS and not _new_record_shown and _score > _best_at_start:
		_new_record_shown = true
		_hud.set_objective("НОВЫЙ РЕКОРД!")
		_hud.flash(Color("5ef4ff"), 0.14)

	if _mode == Session.Mode.CAMPAIGN and _score >= _target_score:
		_finish(true, "ЦЕЛЬ ДОСТИГНУТА")


func _on_object_partially_sliced(_object: ObjectBase, _point: Vector2) -> void:
	if not _finished:
		_hud.show_toast("НУЖЕН ЕЩЁ ОДИН РАЗРЕЗ")
		_apply_shake(3.0)


func _on_cut_blocked(point: Vector2) -> void:
	_hud.show_toast("СЛИШКОМ МАЛЕНЬКИЙ ОСКОЛОК ИЛИ СЛАБЫЙ СВАЙП")
	_effects.sparks(point, Color("9bb0d0"), 10)
	_apply_shake(2.0)


func _on_bomb_hit(bomb: ObjectBase) -> void:
	if _finished or not is_instance_valid(bomb):
		return
	var bomb_position := bomb.global_position
	_effects.sprite_burst("objects", "bomb_explode", bomb_position, 220.0, 0.38)
	_effects.explosion(bomb_position)
	_hud.flash(Color("ff3355"), 0.7)
	_apply_explosion_impulse(bomb_position)
	bomb.retire()
	_apply_shake(28.0)
	if _mode == Session.Mode.PUZZLE:
		_puzzle_manager.notify_bomb()
	else:
		_finish(false, "БОМБА ВЗОРВАЛАСЬ")


func _apply_explosion_impulse(origin: Vector2) -> void:
	for node in get_tree().get_nodes_in_group("objects"):
		var object := node as ObjectBase
		if object == null or not is_instance_valid(object) or object.is_retiring:
			continue
		var delta := object.global_position - origin
		var distance := maxf(32.0, delta.length())
		object.apply_central_impulse(delta.normalized() * (4200.0 / distance) * object.mass)

	for node in get_tree().get_nodes_in_group("fragments"):
		if node is Fragment and is_instance_valid(node):
			var fragment := node as Fragment
			var delta := fragment.global_position - origin
			var distance := maxf(32.0, delta.length())
			fragment.apply_central_impulse(delta.normalized() * (3600.0 / distance) * fragment.mass)


func _on_puzzle_targets_changed(filled: int, total: int) -> void:
	if _mode != Session.Mode.PUZZLE:
		return
	_hud.set_objective("ЦЕЛИ: %d / %d" % [filled, total])
	_hud.pulse_score()


func _on_puzzle_target_hit(world_position: Vector2) -> void:
	_effects.shockwave(world_position, Color("4df4ff"), 20.0, 190.0, 0.6)
	_effects.confetti(world_position, 16)
	_hud.flash(Color("4df4ff"), 0.14)
	_apply_shake(4.0)


func _on_puzzle_fragment_lost(world_position: Vector2) -> void:
	_effects.sparks(world_position, Color("ff4a6a"), 12)
	_apply_shake(2.0)


func _on_puzzle_completed(success: bool) -> void:
	if _finished:
		return
	if success:
		_finish(true, "ВСЕ ЦЕЛИ ПОРАЖЕНЫ")
	else:
		var reason := _puzzle_manager.fail_reason
		_finish(false, reason if reason != "" else "ГОЛОВОЛОМКА ПРОВАЛЕНА")


func _on_gravity_changed(direction: Vector2) -> void:
	_hud.set_gravity(direction)
	_background.set_gravity(direction)
	_effects.gravity_vector = direction * 420.0 * 0.8
	_hud.set_gravity_countdown(1.0, _gravity.auto_rotate)
	if _running and not _finished:
		_hud.show_toast("ГРАВИТАЦИЯ: " + _gravity_name(direction))


func _on_impact_feedback(strength: float) -> void:
	_apply_shake(3.5 + strength * 4.0)
	if strength >= 0.9:
		_hud.flash(Color("8cf7ff"), 0.06)


func _gravity_name(direction: Vector2) -> String:
	if direction.y > 0.5:
		return "ВНИЗ"
	if direction.y < -0.5:
		return "ВВЕРХ"
	if direction.x > 0.5:
		return "ВПРАВО"
	return "ВЛЕВО"


func _update_hud_timer(force: bool = false) -> void:
	var text := ""
	if _mode == Session.Mode.ENDLESS:
		text = _format_time(_elapsed)
	elif _mode == Session.Mode.PUZZLE:
		text = _puzzle_manager.get_time_text()
	else:
		text = _format_time(_time_left)
	if force or text != _last_timer_text:
		_last_timer_text = text
		_hud.set_timer_text(text)


func _format_time(seconds: float) -> String:
	var total := maxi(0, int(ceil(seconds)))
	return "%02d:%02d" % [int(total / 60), total % 60]


func _apply_shake(amount: float) -> void:
	_shake = clampf(maxf(_shake, amount), 0.0, 30.0)


func _update_camera_shake(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 44.0)
	if _shake > 0.25:
		_camera.offset = Vector2(
			_rng.randf_range(-1.0, 1.0),
			_rng.randf_range(-1.0, 1.0)
		) * _shake
	else:
		_camera.offset = Vector2.ZERO


func _stars_for_result() -> int:
	var stars := 1
	if _lives >= 2:
		stars += 1
	if _lives >= 3:
		stars += 1
	return clampi(stars, 1, 3)


func _finish(won: bool, reason: String) -> void:
	if _finished:
		return
	_finished = true
	_running = false
	_slice.set_active(false)
	_gravity.set_active(false)
	_hud.set_retry_visible(false)
	Engine.time_scale = 1.0
	_hud.set_gravity_countdown(1.0, false)

	var title := "ИГРА ОКОНЧЕНА"
	var details := reason
	var show_next := false
	var next_label := "ДАЛЬШЕ"
	var menu_label := "В МЕНЮ"
	var result_stars := 0

	match _mode:
		Session.Mode.CAMPAIGN:
			var stars := _stars_for_result() if won else 0
			result_stars = stars
			SaveManager.record_campaign(_current_level, _score, stars)
			if won:
				title = "УРОВЕНЬ %d ПРОЙДЕН" % _current_level
				details = "СЧЁТ: %d   ·   ЦЕЛЬ: %d\nЗВЁЗДЫ: %d / 3\n%s" % [
					_score, _target_score, stars, reason
				]
				show_next = _current_level < LEVELS.size()
				next_label = "УРОВЕНЬ %d" % (_current_level + 1)
			else:
				title = "УРОВЕНЬ ПРОВАЛЕН"
				details = "СЧЁТ: %d   ·   ЦЕЛЬ: %d\n%s" % [_score, _target_score, reason]

		Session.Mode.ENDLESS:
			SaveManager.record_endless(_score)
			title = "ЗАБЕГ ОКОНЧЕН"
			details = "СЧЁТ: %d\nРЕКОРД: %d\n%s" % [_score, SaveManager.endless_best, reason]

		Session.Mode.PUZZLE:
			var stars := _puzzle_manager.get_stars() if won else 0
			result_stars = stars
			if won:
				SaveManager.record_puzzle(_puzzle_index, _score, stars)
				title = "ГОЛОВОЛОМКА РЕШЕНА"
				details = "%s\nСЧЁТ: %d\nЗВЁЗДЫ: %d / 3" % [
					_puzzle_manager.get_summary(), _score, stars
				]
				show_next = _puzzle_index < PuzzleData.PUZZLE_COUNT
				next_label = "ГОЛОВОЛОМКА %d" % (_puzzle_index + 1)
			else:
				title = "ГОЛОВОЛОМКА ПРОВАЛЕНА"
				details = "ЦЕЛИ: %d / %d\n%s" % [
					_puzzle_manager.filled_need, _puzzle_manager.total_need, reason
				]
			menu_label = "К УРОВНЯМ"

	_hud.show_result(won, title, details, show_next, next_label, menu_label, result_stars)


func _on_retry_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func _on_next_pressed() -> void:
	Engine.time_scale = 1.0
	match _mode:
		Session.Mode.CAMPAIGN:
			Session.start_campaign(mini(_current_level + 1, LEVELS.size()))
		Session.Mode.PUZZLE:
			Session.start_puzzle(mini(_puzzle_index + 1, PuzzleData.PUZZLE_COUNT))
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	Engine.time_scale = 1.0
	var target_scene := MAIN_SCENE
	if _mode == Session.Mode.PUZZLE:
		target_scene = PUZZLE_SELECT_SCENE
	get_tree().change_scene_to_file(target_scene)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_menu_pressed()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_menu_pressed()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
