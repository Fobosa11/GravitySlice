extends Node
## Хранит выбранный режим между сменой сцен.
## Autoload: Session.

enum Mode {
	CAMPAIGN, ## Кампания из трёх коротких уровней.
	ENDLESS, ## Бесконечная процедурная аркада.
	PUZZLE, ## Головоломка: осколки должны попасть в цели.
}

const PUZZLE_COUNT := 200

var mode: Mode = Mode.CAMPAIGN
var level: int = 1
var puzzle: int = 1


func start_campaign(level_number: int = 1) -> void:
	mode = Mode.CAMPAIGN
	level = clampi(level_number, 1, 3)


func start_endless() -> void:
	mode = Mode.ENDLESS


func start_puzzle(puzzle_number: int = 1) -> void:
	mode = Mode.PUZZLE
	puzzle = clampi(puzzle_number, 1, PUZZLE_COUNT)
