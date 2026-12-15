extends Node
## Локальный прогресс через ConfigFile.
## Основной файл: user://progress.cfg. Старый gravity_slice.cfg мигрируется.

const SAVE_PATH := "user://progress.cfg"
const LEGACY_PATH := "user://gravity_slice.cfg"
const LEVEL_COUNT := 3
const PUZZLE_COUNT := 200
const SAVE_VERSION := 3

var campaign_best: Dictionary = {}
var campaign_stars: Dictionary = {}
var endless_best: int = 0
var puzzle_best: Dictionary = {}
var puzzle_stars: Dictionary = {}
var unlocked_puzzle: int = 1
var _needs_upgrade: bool = false


func _ready() -> void:
	_load_data()
	_ensure_defaults()
	if _needs_upgrade:
		_save_data()


## Перечитать прогресс с диска (например, после смены сцены или в тестах).
func reload_from_disk() -> void:
	_load_data()
	_ensure_defaults()
	if _needs_upgrade:
		_save_data()


func _ensure_defaults() -> void:
	for i in range(1, LEVEL_COUNT + 1):
		if not campaign_best.has(i):
			campaign_best[i] = 0
		if not campaign_stars.has(i):
			campaign_stars[i] = 0
	for i in range(1, PUZZLE_COUNT + 1):
		if not puzzle_best.has(i):
			puzzle_best[i] = 0
		if not puzzle_stars.has(i):
			puzzle_stars[i] = 0
	unlocked_puzzle = clampi(unlocked_puzzle, 1, PUZZLE_COUNT)
	unlocked_puzzle = maxi(unlocked_puzzle, _derive_unlocked())


func _load_data() -> void:
	_needs_upgrade = false
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	var migrated := false
	if err != OK:
		# Миграция со старого файла, чтобы не потерять прогресс прототипа.
		err = cfg.load(LEGACY_PATH)
		migrated = err == OK
	if err != OK:
		return

	var saved_version := int(cfg.get_value("meta", "version", 1))
	_needs_upgrade = migrated or saved_version < SAVE_VERSION

	endless_best = int(cfg.get_value("records", "endless_best", 0))
	unlocked_puzzle = int(cfg.get_value("progress", "unlocked_puzzle", 1))
	for i in range(1, LEVEL_COUNT + 1):
		campaign_best[i] = int(cfg.get_value("campaign", "best_%d" % i, 0))
		campaign_stars[i] = int(cfg.get_value("campaign", "stars_%d" % i, 0))
	for i in range(1, PUZZLE_COUNT + 1):
		puzzle_best[i] = int(cfg.get_value("puzzle", "best_%d" % i, 0))
		puzzle_stars[i] = int(cfg.get_value("puzzle", "stars_%d" % i, 0))
		# В старом формате звёзд головоломок не было — даём одну за решение.
		if puzzle_stars[i] <= 0 and puzzle_best[i] > 0:
			puzzle_stars[i] = 1


func _save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SAVE_VERSION)
	cfg.set_value("records", "endless_best", endless_best)
	cfg.set_value("progress", "unlocked_puzzle", unlocked_puzzle)
	for i in range(1, LEVEL_COUNT + 1):
		cfg.set_value("campaign", "best_%d" % i, int(campaign_best.get(i, 0)))
		cfg.set_value("campaign", "stars_%d" % i, int(campaign_stars.get(i, 0)))
	for i in range(1, PUZZLE_COUNT + 1):
		cfg.set_value("puzzle", "best_%d" % i, int(puzzle_best.get(i, 0)))
		cfg.set_value("puzzle", "stars_%d" % i, int(puzzle_stars.get(i, 0)))

	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("Не удалось сохранить прогресс: %s" % error_string(err))


func record_campaign(level_number: int, score: int, stars: int) -> void:
	campaign_best[level_number] = maxi(int(campaign_best.get(level_number, 0)), score)
	campaign_stars[level_number] = maxi(int(campaign_stars.get(level_number, 0)), stars)
	_save_data()


func record_endless(score: int) -> void:
	endless_best = maxi(endless_best, score)
	_save_data()


func record_puzzle(puzzle_number: int, score: int, stars: int = 0) -> void:
	var id := clampi(puzzle_number, 1, PUZZLE_COUNT)
	puzzle_best[id] = maxi(int(puzzle_best.get(id, 0)), score)
	puzzle_stars[id] = maxi(int(puzzle_stars.get(id, 0)), stars)
	if stars > 0:
		unlocked_puzzle = maxi(unlocked_puzzle, mini(id + 1, PUZZLE_COUNT))
	_save_data()


func get_stars(level_number: int) -> int:
	return int(campaign_stars.get(level_number, 0))


func get_campaign_best(level_number: int) -> int:
	return int(campaign_best.get(level_number, 0))


func get_puzzle_stars(puzzle_number: int) -> int:
	return int(puzzle_stars.get(puzzle_number, 0))


func get_puzzle_best(puzzle_number: int) -> int:
	return int(puzzle_best.get(puzzle_number, 0))


func is_puzzle_unlocked(puzzle_number: int) -> bool:
	if puzzle_number <= 1:
		return true
	return puzzle_number <= unlocked_puzzle or get_puzzle_stars(puzzle_number) > 0


func get_unlocked_puzzle() -> int:
	return clampi(unlocked_puzzle, 1, PUZZLE_COUNT)


func _derive_unlocked() -> int:
	var highest := 1
	for i in range(1, PUZZLE_COUNT + 1):
		if get_puzzle_stars(i) > 0:
			highest = maxi(highest, mini(i + 1, PUZZLE_COUNT))
	return highest


func get_unlocked_level() -> int:
	for i in range(1, LEVEL_COUNT):
		if get_stars(i) <= 0:
			return i
	return LEVEL_COUNT


func get_solved_puzzles() -> int:
	var solved := 0
	for i in range(1, PUZZLE_COUNT + 1):
		if get_puzzle_stars(i) > 0 or int(puzzle_best.get(i, 0)) > 0:
			solved += 1
	return solved


func get_total_puzzle_stars() -> int:
	var total := 0
	for i in range(1, PUZZLE_COUNT + 1):
		total += get_puzzle_stars(i)
	return total


func get_next_puzzle() -> int:
	for i in range(1, PUZZLE_COUNT + 1):
		if is_puzzle_unlocked(i) and get_puzzle_stars(i) <= 0:
			return i
	return get_unlocked_puzzle()
