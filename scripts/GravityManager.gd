class_name GravityManager
extends Node
## Менеджер гравитации: циклическая смена направления, двойной тап и HUD-сигналы.

signal gravity_changed(direction: Vector2)
signal gravity_will_change(seconds_left: float)

const DIRECTIONS: Array[Vector2] = [
	Vector2.DOWN,
	Vector2.LEFT,
	Vector2.UP,
	Vector2.RIGHT,
]

@export var interval: float = 5.5
@export var strength: float = 420.0
@export var auto_rotate: bool = true
@export var allow_flip: bool = true

var direction: Vector2 = Vector2.DOWN
var time_left: float = 5.5
## cycle — по кругу, random — случайно, manual — только двойной тап.
var rotation_mode: String = "cycle"
var _direction_index: int = 0
var _active: bool = true
var _space: RID


func _ready() -> void:
	# Первый кадр физического мира уже существует.
	_space = get_viewport().find_world_2d().space
	call_deferred("_apply_gravity")
	time_left = interval


func configure(
	new_interval: float,
	auto: bool,
	start_direction: Vector2 = Vector2.DOWN,
	can_flip: bool = true,
	mode: String = "cycle",
	gravity_strength: float = -1.0
) -> void:
	interval = maxf(1.0, new_interval)
	auto_rotate = auto
	allow_flip = can_flip
	rotation_mode = mode
	if gravity_strength > 0.0:
		strength = gravity_strength
	direction = start_direction.normalized()
	_direction_index = _closest_index(direction)
	time_left = interval
	_apply_gravity()
	gravity_changed.emit(direction)


func set_active(value: bool) -> void:
	_active = value


func set_paused(value: bool) -> void:
	set_process(not value)
	set_active(not value)


func _process(delta: float) -> void:
	if not _active or not auto_rotate:
		return
	time_left = maxf(0.0, time_left - delta)
	gravity_will_change.emit(time_left)
	if time_left <= 0.0:
		if rotation_mode == "random":
			random_direction()
		else:
			next_direction()


func next_direction() -> void:
	_direction_index = (_direction_index + 1) % DIRECTIONS.size()
	set_direction(DIRECTIONS[_direction_index], true)


## Случайное направление, не совпадающее с текущим.
func random_direction() -> void:
	var candidates: Array[Vector2] = []
	for candidate in DIRECTIONS:
		if candidate != direction:
			candidates.append(candidate)
	var picked: Vector2 = candidates[randi() % candidates.size()]
	_direction_index = _closest_index(picked)
	set_direction(picked, true)


## Двойной тап: перевернуть вектор на противоположный.
func flip() -> void:
	if not allow_flip:
		return
	set_direction(-direction, true)


func set_direction(new_direction: Vector2, reset_timer: bool = true) -> void:
	if new_direction.length_squared() < 0.01:
		return
	direction = new_direction.normalized()
	if reset_timer:
		time_left = interval
	_apply_gravity()
	gravity_changed.emit(direction)


func _apply_gravity() -> void:
	if not _space.is_valid():
		return
	PhysicsServer2D.area_set_param(
		_space,
		PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR,
		direction
	)
	PhysicsServer2D.area_set_param(
		_space,
		PhysicsServer2D.AREA_PARAM_GRAVITY,
		strength
	)


func _closest_index(vector: Vector2) -> int:
	var best := 0
	var best_dot := -INF
	for i in range(DIRECTIONS.size()):
		var dot := DIRECTIONS[i].dot(vector)
		if dot > best_dot:
			best_dot = dot
			best = i
	return best


func _exit_tree() -> void:
	# Возвращаем стандартную гравитацию для меню/следующей сцены.
	if not _space.is_valid():
		return
	PhysicsServer2D.area_set_param(_space, PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR, Vector2.DOWN)
	PhysicsServer2D.area_set_param(_space, PhysicsServer2D.AREA_PARAM_GRAVITY, 420.0)
