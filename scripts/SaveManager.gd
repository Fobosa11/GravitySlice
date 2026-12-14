extends Node
## Локальное сохранение прогресса через ConfigFile.
## Никаких сетевых запросов: файл лежит в user:// (папка данных игры).

const SAVE_PATH := "user://gravity_slice.cfg"
const LEVEL_COUNT := 3
const PUZZLE_COUNT := 3

var campaign_best: Dictionary = {}
var campaign_stars: Dictionary = {}
var endless_best: int = 0
var puzzle_best: Dictionary = {}


func _ready() -> void:
	_load_data()
	_ensure_defaults()


func _ensure_defaults() -> void:
	for i in range(1, LEVEL_COUNT + 1):
		if not campaign_best.has(i):
			campaign_best[i] = 0
		if not campaign_stars.has(i):
			campaign_stars[i] = 0
	for i in range(1, PUZZLE_COUNT + 1):
		if not puzzle_best.has(i):
			puzzle_best[i] = 0


func _load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		# Первый запуск: файла ещё нет, это нормально.
		return

	endless_best = int(cfg.get_value("records", "endless_best", 0))
	for i in range(1, LEVEL_COUNT + 1):
		campaign_best[i] = int(cfg.get_value("campaign", "best_%d" % i, 0))
		campaign_stars[i] = int(cfg.get_value("campaign", "stars_%d" % i, 0))
	for i in range(1, PUZZLE_COUNT + 1):
		puzzle_best[i] = int(cfg.get_value("puzzle", "best_%d" % i, 0))


func _save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 1)
	cfg.set_value("records", "endless_best", endless_best)
	for i in range(1, LEVEL_COUNT + 1):
		cfg.set_value("campaign", "best_%d" % i, int(campaign_best.get(i, 0)))
		cfg.set_value("campaign", "stars_%d" % i, int(campaign_stars.get(i, 0)))
	for i in range(1, PUZZLE_COUNT + 1):
		cfg.set_value("puzzle", "best_%d" % i, int(puzzle_best.get(i, 0)))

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


func record_puzzle(puzzle_number: int, score: int) -> void:
	puzzle_best[puzzle_number] = maxi(int(puzzle_best.get(puzzle_number, 0)), score)
	_save_data()


func get_stars(level_number: int) -> int:
	return int(campaign_stars.get(level_number, 0))


func get_campaign_best(level_number: int) -> int:
	return int(campaign_best.get(level_number, 0))


func get_unlocked_level() -> int:
	# Следующий уровень открывается после победы на предыдущем.
	for i in range(1, LEVEL_COUNT):
		if get_stars(i) <= 0:
			return i
	return LEVEL_COUNT


func get_solved_puzzles() -> int:
	var solved := 0
	for i in range(1, PUZZLE_COUNT + 1):
		if int(puzzle_best.get(i, 0)) > 0:
			solved += 1
	return solved


func get_next_puzzle() -> int:
	for i in range(1, PUZZLE_COUNT + 1):
		if int(puzzle_best.get(i, 0)) <= 0:
			return i
	return 1
