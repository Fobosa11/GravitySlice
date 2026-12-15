class_name PuzzleData
extends RefCounted
## Данные 50 головоломок. Координаты нормализованы: 0..1 по ширине/высоте поля.
## Такой формат позволяет менять разрешение без пересчёта всех уровней.

const PUZZLE_COUNT := 200

const THEMES := [
	{"id": 1, "title": "БАЗОВОЕ РАЗДВОЕНИЕ", "range": "01–08"},
	{"id": 2, "title": "ЦЕПНЫЕ РАЗРЕЗЫ", "range": "09–16"},
	{"id": 3, "title": "ПРЕПЯТСТВИЯ", "range": "17–24"},
	{"id": 4, "title": "ГРАВИТАЦИЯ", "range": "25–32"},
	{"id": 5, "title": "СЛОЖНЫЕ ФОРМЫ", "range": "33–40"},
	{"id": 6, "title": "МАСТЕРСТВО", "range": "41–50"},
	{"id": 7, "title": "ФРУКТОВЫЙ КОНВЕЙЕР", "range": "51–65"},
	{"id": 8, "title": "КАМЕННЫЙ САД", "range": "66–80"},
	{"id": 9, "title": "ЗЕРКАЛЬНАЯ ГРАВИТАЦИЯ", "range": "81–95"},
	{"id": 10, "title": "ПОРТАЛЫ", "range": "96–110"},
	{"id": 11, "title": "ЛИПКАЯ ЗОНА", "range": "111–125"},
	{"id": 12, "title": "ЛЕДЯНАЯ ЛАБОРАТОРИЯ", "range": "126–140"},
	{"id": 13, "title": "ЗВЕЗДОПАД", "range": "141–155"},
	{"id": 14, "title": "ТОЧНЫЙ РАСЧЕТ", "range": "156–170"},
	{"id": 15, "title": "ХАОС", "range": "171–185"},
	{"id": 16, "title": "ИСПЫТАНИЕ", "range": "186–200"},
]


static func all() -> Array:
	var result: Array = []
	result.append_array(_theme_1())
	result.append_array(_theme_2())
	result.append_array(_theme_3())
	result.append_array(_theme_4())
	result.append_array(_theme_5())
	result.append_array(_theme_6())
	result.append_array(_extra_themes())
	return result


static func get_puzzle(id: int) -> Dictionary:
	for puzzle in all():
		if int(puzzle["id"]) == id:
			return puzzle
	return {}


static func theme_title(theme_id: int) -> String:
	for theme in THEMES:
		if int(theme["id"]) == theme_id:
			return String(theme["title"])
	return ""


# ─── Базовые конструкторы данных ────────────────────────────────────────────

static func _o(
	type_name: String,
	x: float,
	y: float,
	size: float = 1.0,
	slices: int = 1,
	extra: Dictionary = {}
) -> Dictionary:
	var data := {
		"type": type_name,
		"pos": Vector2(x, y),
		"size": size,
		"slices": slices,
		"frozen": true,
	}
	data.merge(extra, true)
	return data


static func _t(
	x: float,
	y: float,
	radius: float,
	need: int = 1,
	field: float = -1.0
) -> Dictionary:
	var data := {
		"pos": Vector2(x, y),
		"radius": radius,
		"need": need,
	}
	if field > 0.0:
		data["field"] = field
	return data


static func _p(
	id: int,
	theme: int,
	name: String,
	hint: String,
	objects: Array,
	targets: Array,
	gravity: String = "down",
	switch_every: float = 0.0,
	time_limit: float = 55.0,
	par: int = 2,
	extra: Dictionary = {}
) -> Dictionary:
	var data := {
		"id": id,
		"theme": theme,
		"name": name,
		"hint": hint,
		"objects": objects,
		"targets": targets,
		"gravity": gravity,
		"gravity_switch_every": switch_every,
		"gravity_mode": "cycle" if switch_every > 0.0 else "fixed",
		"allow_flip": false,
		"time_limit": time_limit,
		"par": par,
		"walls": [],
		"spikes": [],
		"sticky": [],
		"platforms": [],
		"portals": [],
		"gravity_fields": [],
	}
	data.merge(extra, true)
	return data


# ─── Тема 1. Базовое раздвоение ──────────────────────────────────────────────

static func _theme_1() -> Array:
	return [
		_p(1, 1, "РАЗДВОЕНИЕ",
			"Разрежь фрукт вертикально так, чтобы половины упали в две цели.",
			[_o("fruit", 0.50, 0.28, 1.0, 1)],
			[_t(0.27, 0.79, 0.078), _t(0.73, 0.79, 0.078)],
			"down", 0.0, 45.0, 1),
		_p(2, 1, "ТРИ ЦЕЛИ",
			"Одного разреза мало: раздели один из осколков ещё раз.",
			[_o("fruit", 0.50, 0.27, 1.0, 2)],
			[_t(0.18, 0.80, 0.064), _t(0.50, 0.87, 0.064), _t(0.82, 0.80, 0.064)],
			"down", 0.0, 50.0, 2),
		_p(3, 1, "СДВИГ",
			"Фрукт смещён вправо. Рассчитай разрез так, чтобы осколки ушли влево.",
			[_o("fruit", 0.68, 0.27, 1.05, 2)],
			[_t(0.22, 0.78, 0.068), _t(0.38, 0.87, 0.064), _t(0.66, 0.87, 0.064)],
			"down", 0.0, 50.0, 2),
		_p(4, 1, "УЗКИЙ ПРОХОД",
			"Пройди осколками через центральную щель в стене.",
			[_o("fruit", 0.50, 0.24, 1.0, 2)],
			[_t(0.38, 0.84, 0.070), _t(0.62, 0.84, 0.070)],
			"down", 0.0, 50.0, 2,
			{"walls": [Rect2(0.03, 0.55, 0.35, 0.035), Rect2(0.62, 0.55, 0.35, 0.035)]}),
		_p(5, 1, "ВЕТЕР",
			"Гравитация тянет влево. Используй это, чтобы достать левые цели.",
			[_o("fruit", 0.74, 0.36, 1.0, 2)],
			[_t(0.24, 0.79, 0.072), _t(0.43, 0.88, 0.066)],
			"left", 0.0, 55.0, 2),
		_p(6, 1, "ОБРАТНАЯ ГРАВИТАЦИЯ",
			"Гравитация направлена вверх. Цели находятся над фруктом.",
			[_o("fruit", 0.50, 0.78, 1.05, 2)],
			[_t(0.27, 0.24, 0.075), _t(0.73, 0.24, 0.075)],
			"up", 0.0, 45.0, 2),
		_p(7, 1, "ДВА ФРУКТА",
			"Разрежь оба фрукта и заполни четыре цели.",
			[_o("fruit", 0.35, 0.27, 1.0, 1), _o("fruit", 0.65, 0.27, 1.0, 1)],
			[_t(0.18, 0.80, 0.064), _t(0.39, 0.88, 0.060), _t(0.61, 0.88, 0.060), _t(0.82, 0.80, 0.064)],
			"down", 0.0, 55.0, 2),
		_p(8, 1, "ЛЁД",
			"Ледяные половины тают через 3 секунды. Успей попасть в цели.",
			[_o("ice", 0.50, 0.27, 1.12, 2, {"melt": 3.0})],
			[_t(0.25, 0.79, 0.068), _t(0.50, 0.88, 0.066), _t(0.75, 0.79, 0.068)],
			"down", 0.0, 25.0, 2),
	]


# ─── Тема 2. Цепные разрезы ──────────────────────────────────────────────────

static func _theme_2() -> Array:
	return [
		_p(9, 2, "ЦЕПОЧКА",
			"Осколки можно резать повторно. Сделай достаточно частей.",
			[_o("fruit", 0.50, 0.24, 1.1, 3)],
			[_t(0.16, 0.80, 0.062), _t(0.39, 0.86, 0.060), _t(0.61, 0.86, 0.060), _t(0.84, 0.80, 0.062)],
			"down", 0.0, 60.0, 3),
		_p(10, 2, "КАСКАД",
			"Нижний фрукт — вторая ступень. Разрежь его падающими осколками.",
			[_o("fruit", 0.50, 0.24, 1.0, 2), _o("fruit", 0.50, 0.53, 1.0, 2)],
			[_t(0.25, 0.82, 0.066), _t(0.50, 0.88, 0.060), _t(0.75, 0.82, 0.066)],
			"down", 0.0, 55.0, 3),
		_p(11, 2, "ЛЕСТНИЦА",
			"Три фрукта на разной высоте. Работай сверху вниз.",
			[_o("fruit", 0.25, 0.28, 0.9, 1), _o("fruit", 0.50, 0.40, 0.9, 1), _o("fruit", 0.75, 0.52, 0.9, 1)],
			[_t(0.20, 0.82, 0.062), _t(0.42, 0.87, 0.060), _t(0.65, 0.87, 0.060), _t(0.86, 0.80, 0.062)],
			"down", 0.0, 55.0, 3),
		_p(12, 2, "МОСТ",
			"Деревянный мост закрывает путь. Сначала разбей его.",
			[_o("fruit", 0.50, 0.22, 1.0, 2), _o("wood", 0.50, 0.49, 1.15, 2)],
			[_t(0.28, 0.83, 0.067), _t(0.72, 0.83, 0.067)],
			"down", 0.0, 55.0, 3),
		_p(13, 2, "РАЗРЕЗ В ВОЗДУХЕ",
			"Фрукт падает. Разрежь уже летящий осколок в воздухе.",
			[_o("fruit", 0.50, 0.30, 1.0, 2, {"frozen": false})],
			[_t(0.28, 0.83, 0.070), _t(0.72, 0.83, 0.070)],
			"down", 0.0, 25.0, 2),
		_p(14, 2, "ДВОЙНОЙ РАЗРЕЗ",
			"Разрежь фрукт, затем один из его осколков. Четыре цели.",
			[_o("fruit", 0.50, 0.25, 1.05, 3)],
			[_t(0.15, 0.81, 0.058), _t(0.38, 0.88, 0.056), _t(0.62, 0.88, 0.056), _t(0.85, 0.81, 0.058)],
			"down", 0.0, 55.0, 3),
		_p(15, 2, "ТРОЙНОЙ РАЗРЕЗ",
			"Шесть целей. Продолжай резать осколки, пока их не хватит.",
			[_o("fruit", 0.50, 0.24, 1.15, 3)],
			[_t(0.12, 0.78, 0.054), _t(0.28, 0.86, 0.052), _t(0.44, 0.90, 0.050),
			 _t(0.58, 0.90, 0.050), _t(0.72, 0.86, 0.052), _t(0.88, 0.78, 0.054)],
			"down", 0.0, 65.0, 5),
		_p(16, 2, "БОМБА РЯДОМ",
			"Разрезать нужно фрукт, а не две бомбы рядом с ним.",
			[_o("fruit", 0.36, 0.28, 1.0, 2), _o("bomb", 0.64, 0.30, 0.9, 1), _o("bomb", 0.62, 0.53, 0.9, 1)],
			[_t(0.25, 0.82, 0.068), _t(0.50, 0.88, 0.060)],
			"down", 0.0, 50.0, 2),
	]


# ─── Тема 3. Препятствия ────────────────────────────────────────────────────

static func _theme_3() -> Array:
	return [
		_p(17, 3, "СТЕНА",
			"Каменная стена на пути. Разбей её и проведи осколки дальше.",
			[_o("fruit", 0.50, 0.23, 1.0, 3), _o("stone", 0.50, 0.52, 1.4, 1, {"fragments": 4})],
			[_t(0.30, 0.84, 0.066), _t(0.70, 0.84, 0.066)],
			"down", 0.0, 65.0, 3),
		_p(18, 3, "ШИПЫ",
			"Шипы по краям уничтожают осколки. Веди их через центр.",
			[_o("fruit", 0.35, 0.26, 1.0, 2), _o("fruit", 0.65, 0.26, 1.0, 2)],
			[_t(0.38, 0.83, 0.066), _t(0.62, 0.83, 0.066)],
			"down", 0.0, 55.0, 3,
			{"spikes": [Rect2(0.02, 0.62, 0.26, 0.03), Rect2(0.72, 0.62, 0.26, 0.03)]}),
		_p(19, 3, "БОМБЫ",
			"Три бомбы перекрывают путь. Разрежь два фрукта и не зацепи бомбы.",
			[_o("fruit", 0.32, 0.25, 1.0, 2), _o("fruit", 0.68, 0.25, 1.0, 2),
			 _o("bomb", 0.20, 0.55, 0.85, 1), _o("bomb", 0.50, 0.55, 0.85, 1), _o("bomb", 0.80, 0.55, 0.85, 1)],
			[_t(0.30, 0.84, 0.066), _t(0.70, 0.84, 0.066)],
			"down", 0.0, 55.0, 3),
		_p(20, 3, "ЛИПКАЯ СТЕНА",
			"Осколок прилипает к стене. Свайпни по нему ещё раз, чтобы оторвать.",
			[_o("fruit", 0.50, 0.25, 1.1, 3)],
			[_t(0.30, 0.84, 0.068), _t(0.70, 0.84, 0.068)],
			"down", 0.0, 60.0, 3,
			{"sticky": [Rect2(0.10, 0.55, 0.80, 0.035)]}),
		_p(21, 3, "ВРАЩАЮЩАЯСЯ ПЛАТФОРМА",
			"Платформа вращается и меняет траекторию осколков.",
			[_o("fruit", 0.50, 0.25, 1.1, 3)],
			[_t(0.28, 0.84, 0.068), _t(0.72, 0.84, 0.068)],
			"down", 0.0, 60.0, 3,
			{"platforms": [{"rect": Rect2(0.30, 0.52, 0.40, 0.030), "spin": 26.0}]}),
		_p(22, 3, "ПОРТАЛЫ",
			"Осколок проходит через левый портал и появляется у правого.",
			[_o("fruit", 0.28, 0.25, 1.0, 3)],
			[_t(0.72, 0.83, 0.068), _t(0.52, 0.88, 0.060)],
			"down", 0.0, 60.0, 3,
			{"portals": [{"a": Vector2(0.28, 0.55), "b": Vector2(0.72, 0.55), "radius": 0.052}]}),
		_p(23, 3, "УЗКИЙ ТУННЕЛЬ",
			"Две плиты образуют тоннель. Не застрянь между ними.",
			[_o("fruit", 0.50, 0.24, 1.05, 3)],
			[_t(0.50, 0.87, 0.072)],
			"down", 0.0, 50.0, 3,
			{"walls": [Rect2(0.02, 0.52, 0.37, 0.040), Rect2(0.61, 0.52, 0.37, 0.040),
				Rect2(0.35, 0.42, 0.030, 0.20), Rect2(0.62, 0.42, 0.030, 0.20)]}),
		_p(24, 3, "РАЗРУШАЕМЫЙ БЛОК",
			"Лёгкий, но прочный блок. Разбей его быстрым свайпом.",
			[_o("fruit", 0.50, 0.23, 1.05, 3), _o("stone", 0.50, 0.50, 1.25, 1, {"fragments": 3, "min_speed": 0.0})],
			[_t(0.35, 0.83, 0.066), _t(0.65, 0.83, 0.066)],
			"down", 0.0, 60.0, 3),
	]


# ─── Тема 4. Гравитация ─────────────────────────────────────────────────────

static func _theme_4() -> Array:
	return [
		_p(25, 4, "ПЕРЕВОРОТ",
			"Гравитация меняется каждые 5 секунд. Планируй бросок.",
			[_o("fruit", 0.50, 0.29, 1.05, 3)],
			[_t(0.26, 0.82, 0.068), _t(0.74, 0.82, 0.068)],
			"down", 5.0, 60.0, 3),
		_p(26, 4, "ЧЕТЫРЕ СТОРОНЫ",
			"Гравитация идёт по кругу: вниз, влево, вверх, вправо.",
			[_o("fruit", 0.35, 0.30, 1.0, 3), _o("fruit", 0.65, 0.30, 1.0, 3)],
			[_t(0.20, 0.35, 0.060), _t(0.80, 0.35, 0.060), _t(0.20, 0.75, 0.060), _t(0.80, 0.75, 0.060)],
			"down", 4.0, 65.0, 4),
		_p(27, 4, "ГРАВИТАЦИОННЫЙ ЛАБИРИНТ",
			"Три смены гравитации и стены. Цели разбросаны по полю.",
			[_o("fruit", 0.50, 0.25, 1.1, 4)],
			[_t(0.20, 0.72, 0.062), _t(0.80, 0.44, 0.060), _t(0.50, 0.86, 0.062)],
			"down", 3.0, 70.0, 4,
			{"walls": [Rect2(0.08, 0.50, 0.30, 0.032), Rect2(0.62, 0.34, 0.30, 0.032),
				Rect2(0.42, 0.60, 0.28, 0.032)]}),
		_p(28, 4, "ВВЕРХ НОГАМИ",
			"Фрукт внизу, цели наверху. Гравитация тянет вверх.",
			[_o("fruit", 0.50, 0.78, 1.05, 2)],
			[_t(0.26, 0.22, 0.075), _t(0.74, 0.22, 0.075)],
			"up", 0.0, 45.0, 2),
		_p(29, 4, "БОКОВАЯ ГРАВИТАЦИЯ",
			"Цели слева, фрукт справа. Гравитация тянет влево.",
			[_o("fruit", 0.78, 0.48, 1.05, 2)],
			[_t(0.22, 0.38, 0.072), _t(0.22, 0.64, 0.072)],
			"left", 0.0, 50.0, 2),
		_p(30, 4, "ДВОЙНАЯ ГРАВИТАЦИЯ",
			"Справа локальное поле тянет вверх, слева действует обычная гравитация.",
			[_o("fruit", 0.25, 0.32, 1.0, 2), _o("fruit", 0.75, 0.32, 1.0, 2)],
			[_t(0.25, 0.82, 0.068), _t(0.75, 0.23, 0.068)],
			"down", 0.0, 60.0, 2,
			{"gravity_fields": [{"rect": Rect2(0.50, 0.16, 0.46, 0.66), "direction": Vector2.UP, "strength": 760.0}]}),
		_p(31, 4, "ТАЙМЕР",
			"Гравитация не меняется сама. Переворачивай её двойным тапом.",
			[_o("fruit", 0.36, 0.31, 1.0, 2), _o("fruit", 0.64, 0.31, 1.0, 2)],
			[_t(0.32, 0.84, 0.068), _t(0.68, 0.22, 0.068)],
			"down", 0.0, 60.0, 2,
			{"gravity_mode": "manual", "allow_flip": true}),
		_p(32, 4, "ХАОС",
			"Гравитация меняется случайно каждые 3 секунды. Приспосабливайся.",
			[_o("fruit", 0.35, 0.28, 1.0, 2), _o("fruit", 0.65, 0.28, 1.0, 2)],
			[_t(0.22, 0.76, 0.062), _t(0.78, 0.76, 0.062), _t(0.50, 0.22, 0.062)],
			"down", 3.0, 65.0, 3,
			{"gravity_mode": "random"}),
	]


# ─── Тема 5. Сложные формы ──────────────────────────────────────────────────

static func _theme_5() -> Array:
	return [
		_p(33, 5, "МНОГОУГОЛЬНИК",
			"Шестиугольный фрукт. Шесть целей по дуге.",
			[_o("fruit", 0.50, 0.27, 1.28, 3, {"shape": "hex"})],
			[_t(0.14, 0.78, 0.055), _t(0.29, 0.84, 0.052), _t(0.43, 0.88, 0.050),
			 _t(0.57, 0.88, 0.050), _t(0.71, 0.84, 0.052), _t(0.86, 0.78, 0.055)],
			"down", 0.0, 70.0, 4),
		_p(34, 5, "КОЛЬЦО",
			"Кольцо делится на четыре части. Цели внизу.",
			[_o("fruit", 0.50, 0.27, 1.40, 2, {"shape": "ring"})],
			[_t(0.23, 0.80, 0.065), _t(0.42, 0.86, 0.060), _t(0.60, 0.86, 0.060), _t(0.79, 0.80, 0.065)],
			"down", 0.0, 60.0, 3),
		_p(35, 5, "ЗВЕЗДА",
			"Звезда даёт много осколков. Пять целей.",
			[_o("star", 0.50, 0.27, 1.15, 3)],
			[_t(0.22, 0.81, 0.062), _t(0.37, 0.88, 0.060), _t(0.53, 0.84, 0.060),
			 _t(0.69, 0.88, 0.060), _t(0.83, 0.80, 0.062)],
			"down", 0.0, 65.0, 4),
		_p(36, 5, "КАМЕНЬ-ГЛЫБА",
			"Большой камень распадается на четыре части. Нужно восемь целей.",
			[_o("stone", 0.50, 0.28, 1.75, 3, {"fragments": 4})],
			[_t(0.13, 0.76, 0.052), _t(0.27, 0.84, 0.050), _t(0.41, 0.89, 0.048), _t(0.55, 0.91, 0.048),
			 _t(0.69, 0.88, 0.050), _t(0.82, 0.82, 0.052), _t(0.33, 0.74, 0.048), _t(0.67, 0.74, 0.048)],
			"down", 0.0, 75.0, 4),
		_p(37, 5, "ЛЁД-КУБ",
			"Куб тает через 2 секунды. Четыре цели нужно успеть заполнить.",
			[_o("ice", 0.50, 0.27, 1.42, 3, {"shape": "hex", "melt": 2.0})],
			[_t(0.25, 0.80, 0.062), _t(0.42, 0.87, 0.060), _t(0.60, 0.87, 0.060), _t(0.77, 0.80, 0.062)],
			"down", 0.0, 45.0, 3),
		_p(38, 5, "ДЕРЕВО-БРУС",
			"Три разреза, затем брус распадается на шесть частей.",
			[_o("wood", 0.50, 0.30, 1.48, 3, {"required": 3, "fragments": 6})],
			[_t(0.15, 0.80, 0.056), _t(0.30, 0.87, 0.052), _t(0.44, 0.90, 0.050),
			 _t(0.58, 0.90, 0.050), _t(0.72, 0.86, 0.052), _t(0.86, 0.79, 0.056)],
			"down", 0.0, 75.0, 3),
		_p(39, 5, "СТЕКЛО",
			"Хрупкое стекло разлетается на шесть осколков от одного разреза.",
			[_o("glass", 0.50, 0.27, 1.2, 1, {"fragments": 6})],
			[_t(0.14, 0.78, 0.055), _t(0.28, 0.85, 0.052), _t(0.42, 0.90, 0.050),
			 _t(0.58, 0.90, 0.050), _t(0.72, 0.85, 0.052), _t(0.86, 0.78, 0.055)],
			"down", 0.0, 55.0, 1),
		_p(40, 5, "КОМПОЗИТ",
			"Фрукт и камень вместе. Разрежь оба, чтобы заполнить шесть целей.",
			[_o("fruit", 0.35, 0.25, 1.0, 2), _o("stone", 0.65, 0.27, 1.2, 2, {"fragments": 3})],
			[_t(0.20, 0.82, 0.060), _t(0.35, 0.88, 0.056), _t(0.50, 0.90, 0.052),
			 _t(0.65, 0.87, 0.056), _t(0.80, 0.82, 0.060), _t(0.50, 0.76, 0.052)],
			"down", 0.0, 70.0, 3),
	]


# ─── Тема 6. Мастерство ─────────────────────────────────────────────────────

static func _theme_6() -> Array:
	return [
		_p(41, 6, "ТОЧНОСТЬ",
			"Один фрукт и две небольшие цели. Разрежь его ровно пополам.",
			[_o("fruit", 0.50, 0.31, 1.0, 1)],
			[_t(0.30, 0.82, 0.055), _t(0.70, 0.82, 0.055)],
			"down", 0.0, 40.0, 1),
		_p(42, 6, "СКОРОСТЬ",
			"Пять фруктов, десять целей и всего 30 секунд.",
			[_o("fruit", 0.20, 0.26, 0.85, 1), _o("fruit", 0.40, 0.33, 0.85, 1),
			 _o("fruit", 0.60, 0.40, 0.85, 1), _o("fruit", 0.80, 0.33, 0.85, 1),
			 _o("fruit", 0.50, 0.53, 0.85, 1)],
			[_t(0.10, 0.76, 0.048), _t(0.22, 0.82, 0.046), _t(0.34, 0.88, 0.045), _t(0.46, 0.91, 0.044),
			 _t(0.58, 0.91, 0.044), _t(0.70, 0.88, 0.045), _t(0.82, 0.82, 0.046), _t(0.92, 0.76, 0.048),
			 _t(0.30, 0.72, 0.044), _t(0.70, 0.72, 0.044)],
			"down", 0.0, 30.0, 5),
		_p(43, 6, "БОМБОВЫЙ ДОЖДЬ",
			"Пять бомб и три фрукта. Шесть целей, никаких ошибок.",
			[_o("fruit", 0.25, 0.25, 0.9, 2), _o("fruit", 0.50, 0.25, 0.9, 2), _o("fruit", 0.75, 0.25, 0.9, 2),
			 _o("bomb", 0.15, 0.55, 0.8, 1), _o("bomb", 0.32, 0.65, 0.8, 1), _o("bomb", 0.50, 0.58, 0.8, 1),
			 _o("bomb", 0.68, 0.65, 0.8, 1), _o("bomb", 0.85, 0.55, 0.8, 1)],
			[_t(0.16, 0.84, 0.056), _t(0.30, 0.90, 0.052), _t(0.44, 0.88, 0.050),
			 _t(0.58, 0.88, 0.050), _t(0.72, 0.90, 0.052), _t(0.86, 0.84, 0.056)],
			"down", 0.0, 60.0, 4),
		_p(44, 6, "ЛАБИРИНТ",
			"Стены и два фрукта. Четыре цели в разных карманах.",
			[_o("fruit", 0.25, 0.24, 1.0, 2), _o("fruit", 0.75, 0.24, 1.0, 2)],
			[_t(0.18, 0.84, 0.062), _t(0.38, 0.76, 0.058), _t(0.62, 0.76, 0.058), _t(0.82, 0.84, 0.062)],
			"down", 0.0, 65.0, 3,
			{"walls": [Rect2(0.10, 0.46, 0.28, 0.030), Rect2(0.62, 0.46, 0.28, 0.030),
				Rect2(0.42, 0.60, 0.16, 0.030), Rect2(0.16, 0.70, 0.18, 0.030),
				Rect2(0.66, 0.70, 0.18, 0.030)]}),
		_p(45, 6, "ЦЕПНАЯ РЕАКЦИЯ",
			"Один фрукт, три глубоких разреза и восемь целей.",
			[_o("fruit", 0.50, 0.24, 1.2, 4)],
			[_t(0.12, 0.76, 0.050), _t(0.25, 0.84, 0.048), _t(0.38, 0.89, 0.046), _t(0.50, 0.92, 0.044),
			 _t(0.62, 0.89, 0.046), _t(0.75, 0.84, 0.048), _t(0.88, 0.76, 0.050), _t(0.50, 0.74, 0.046)],
			"down", 0.0, 75.0, 7),
		_p(46, 6, "ПАЗЛ",
			"Заполни осколками фигуру из пяти целей.",
			[_o("fruit", 0.50, 0.27, 1.05, 3)],
			[_t(0.50, 0.72, 0.060), _t(0.32, 0.81, 0.060), _t(0.68, 0.81, 0.060),
			 _t(0.40, 0.91, 0.060), _t(0.60, 0.91, 0.060)],
			"down", 0.0, 65.0, 4),
		_p(47, 6, "ОБРАТНЫЙ ОТСЧЁТ",
			"Десять целей, 60 секунд и смена гравитации каждые 5 секунд.",
			[_o("fruit", 0.25, 0.27, 0.95, 2), _o("fruit", 0.50, 0.27, 0.95, 2), _o("fruit", 0.75, 0.27, 0.95, 2)],
			[_t(0.10, 0.78, 0.046), _t(0.22, 0.84, 0.044), _t(0.34, 0.89, 0.044), _t(0.46, 0.92, 0.042),
			 _t(0.58, 0.92, 0.042), _t(0.70, 0.89, 0.044), _t(0.82, 0.84, 0.044), _t(0.90, 0.78, 0.046),
			 _t(0.34, 0.72, 0.042), _t(0.66, 0.72, 0.042)],
			"down", 5.0, 60.0, 7),
		_p(48, 6, "МИНИМУМ РАЗРЕЗОВ",
			"Два стеклянных диска, по три осколка от каждого. Ровно шесть целей.",
			[_o("glass", 0.36, 0.27, 1.0, 1, {"fragments": 3}), _o("glass", 0.64, 0.27, 1.0, 1, {"fragments": 3})],
			[_t(0.16, 0.82, 0.056), _t(0.32, 0.88, 0.052), _t(0.46, 0.82, 0.052),
			 _t(0.56, 0.90, 0.050), _t(0.72, 0.85, 0.052), _t(0.86, 0.78, 0.056)],
			"down", 0.0, 45.0, 2),
		_p(49, 6, "ФИНАЛ",
			"Три фрукта, три бомбы, шесть целей. Гравитация в хаосе.",
			[_o("fruit", 0.25, 0.25, 0.95, 2), _o("fruit", 0.50, 0.25, 0.95, 2), _o("fruit", 0.75, 0.25, 0.95, 2),
			 _o("bomb", 0.18, 0.55, 0.8, 1), _o("bomb", 0.50, 0.52, 0.8, 1), _o("bomb", 0.82, 0.55, 0.8, 1)],
			[_t(0.16, 0.83, 0.058), _t(0.33, 0.89, 0.054), _t(0.46, 0.81, 0.052),
			 _t(0.58, 0.90, 0.052), _t(0.73, 0.84, 0.054), _t(0.87, 0.77, 0.058)],
			"down", 3.0, 70.0, 4,
			{"gravity_mode": "random"}),
		_p(50, 6, "БОСС",
			"Огромный фрукт-босс. Десять целей, десять разрезов и 90 секунд.",
			[_o("fruit", 0.50, 0.27, 2.15, 10),
			 _o("bomb", 0.16, 0.48, 0.85, 1), _o("bomb", 0.84, 0.48, 0.85, 1)],
			[_t(0.12, 0.76, 0.048), _t(0.24, 0.83, 0.046), _t(0.37, 0.89, 0.044), _t(0.49, 0.92, 0.042),
			 _t(0.61, 0.92, 0.042), _t(0.73, 0.88, 0.044), _t(0.85, 0.81, 0.046), _t(0.94, 0.73, 0.048),
			 _t(0.30, 0.72, 0.042), _t(0.70, 0.72, 0.042)],
			"down", 0.0, 90.0, 9),
	]


# ─── Темы 7–16. Ещё 150 головоломок ────────────────────────────────────────
# Уровни строятся детерминированно: одинаковый id всегда даёт тот же набор
# объектов и целей. Это позволяет безопасно проверять все 200 уровней тестом
# и при этом получать разные раскладки, гравитацию и препятствия.

const EXTRA_PREFIX := {
	7: "КОНВЕЙЕР",
	8: "ГРАНИТ",
	9: "ЗЕРКАЛО",
	10: "ПОРТАЛ",
	11: "ЛИПУЧКА",
	12: "ЛЕДНИК",
	13: "ЗВЕЗДОПАД",
	14: "РАСЧЕТ",
	15: "ХАОС",
	16: "ИСПЫТАНИЕ",
}


static func _extra_themes() -> Array:
	var result: Array = []
	for theme_id in range(7, 17):
		var start_id := 51 + (theme_id - 7) * 15
		for index in range(15):
			result.append(_generated_puzzle(theme_id, start_id + index, index))
	return result


static func _generated_puzzle(theme_id: int, id: int, index: int) -> Dictionary:
	var prefix := String(EXTRA_PREFIX.get(theme_id, "СЕРИЯ"))
	var name := "%s %02d" % [prefix, index + 1]
	var objects: Array = []
	var targets: Array = []
	var gravity := "down"
	var switch_every := 0.0
	var time_limit := 60.0
	var par := 3
	var extra: Dictionary = {}
	var hint := ""
	var radius := 0.050 + float((index + theme_id) % 3) * 0.003

	match theme_id:
		7:
			var fruit_count := 2 + index % 3
			var target_count := 4 + index % 6
			objects = _objects_of("fruit", fruit_count, "down", 0.88, 2 + index % 2, index)
			targets = _target_grid(target_count, "down", radius, index)
			time_limit = 54.0 + float(index) * 2.0
			par = maxi(1, target_count - fruit_count)
			hint = "Разрежь %d фрукта и заполни %d целей. Осколки можно резать повторно." % [fruit_count, target_count]
		8:
			var stone_count := 1 + index % 2
			var fruit_count := 1 + index % 2
			var target_count := 4 + index % 5
			var positions := _object_positions(stone_count + fruit_count, "down", index + 2)
			for i in range(stone_count):
				var p: Vector2 = positions[i]
				objects.append(_o("stone", p.x, p.y, 1.18 + float(i % 2) * 0.08, 2, {"fragments": 4}))
			for i in range(fruit_count):
				var p: Vector2 = positions[stone_count + i]
				objects.append(_o("fruit", p.x, p.y, 0.90, 2))
			targets = _target_grid(target_count, "down", radius, index + 5)
			time_limit = 65.0 + float(index) * 2.0
			par = maxi(2, target_count - 2)
			hint = "Камень режется только быстрым свайпом. Разбей %d камня и фрукт, чтобы закрыть %d целей." % [stone_count, target_count]
		9:
			var directions := ["left", "right", "up", "down"]
			gravity = String(directions[index % 4])
			var fruit_count := 1 + index % 2
			var target_count := 2 + index % 5
			objects = _objects_of("fruit", fruit_count, gravity, 0.94, 2, index + 7)
			targets = _target_grid(target_count, gravity, radius, index + 9, 0.14, 0.86)
			time_limit = 58.0 + float(index)
			par = maxi(1, target_count - fruit_count)
			hint = "Гравитация направлена в %s. Рассчитай разрез под это направление." % _gravity_word(gravity)
		10:
			var fruit_count := 1 + index % 2
			var target_count := 2 + index % 5
			objects = _objects_of("fruit", fruit_count, "down", 0.92, 2 + index % 2, index + 11)
			targets = _target_grid(target_count, "down", radius, index + 13)
			var portal_y := 0.48 + float(index % 3) * 0.05
			extra = {
				"portals": [{
					"a": Vector2(0.28, portal_y),
					"b": Vector2(0.72, portal_y + 0.04),
					"radius": 0.055,
				}],
			}
			time_limit = 60.0 + float(index)
			par = maxi(1, target_count - fruit_count)
			hint = "Осколки проходят через пару порталов. Используй перенос, чтобы достать %d целей." % target_count
		11:
			var fruit_count := 2 + index % 2
			var target_count := 3 + index % 5
			objects = _objects_of("fruit", fruit_count, "down", 0.90, 2, index + 17)
			targets = _target_grid(target_count, "down", radius, index + 19)
			var sticky_y := 0.56 + float(index % 3) * 0.04
			extra = {
				"sticky": [
					Rect2(0.02, sticky_y, 0.17, 0.028),
					Rect2(0.81, sticky_y + 0.03, 0.17, 0.028),
				],
			}
			time_limit = 65.0 + float(index)
			par = maxi(1, target_count - fruit_count)
			hint = "По бокам липкие полосы. Веди осколки через центр и заполни %d целей." % target_count
		12:
			var ice_count := 1 + index % 2
			var fruit_count := 2
			var target_count := 3 + index % 5
			var positions := _object_positions(ice_count + fruit_count, "down", index + 23)
			for i in range(ice_count):
				var p: Vector2 = positions[i]
				objects.append(_o("ice", p.x, p.y, 1.02, 2, {"melt": 2.0}))
			for i in range(fruit_count):
				var p: Vector2 = positions[ice_count + i]
				objects.append(_o("fruit", p.x, p.y, 0.88, 2))
			targets = _target_grid(target_count, "down", radius, index + 25)
			time_limit = 55.0 + float(index)
			par = maxi(2, target_count - 2)
			hint = "Лёд тает через две секунды. Разбей его и фрукты, пока %d целей свободны." % target_count
		13:
			var star_count := 2 + index % 3
			var target_count := 3 + index % 6
			objects = _objects_of("star", star_count, "down", 0.82, 2, index + 29)
			targets = _target_grid(target_count, "down", radius, index + 31)
			time_limit = 58.0 + float(index)
			par = maxi(1, target_count - star_count)
			hint = "Звёзды дают по два осколка. Собери %d искр в цели и не спеши." % target_count
		14:
			var fruit_count := 1 + index % 2
			var target_count := 2 + index % 4
			objects = _objects_of("fruit", fruit_count, "down", 0.88, 3, index + 37)
			targets = _target_grid(target_count, "down", 0.045, index + 41, 0.27, 0.73)
			extra = {
				"walls": [
					Rect2(0.02, 0.55, 0.22, 0.028),
					Rect2(0.76, 0.55, 0.22, 0.028),
				],
			}
			time_limit = 45.0 + float(index) * 2.0
			par = maxi(1, target_count - fruit_count)
			hint = "Узкий центральный проход. Разрежь фрукт так, чтобы осколки прошли к %d целям." % target_count
		15:
			var fruit_count := 2 + index % 2
			var target_count := 4 + index % 5
			objects = _objects_of("fruit", fruit_count, "down", 0.90, 2, index + 43)
			targets = _target_grid(target_count, "down", radius, index + 47)
			var bomb_y := 0.45 + float(index % 3) * 0.04
			objects.append(_o("bomb", 0.17, bomb_y, 0.82, 1))
			if index % 2 == 1:
				objects.append(_o("bomb", 0.83, bomb_y + 0.05, 0.82, 1))
			extra = {"allow_flip": true}
			time_limit = 70.0 + float(index)
			par = maxi(1, target_count - fruit_count)
			hint = "Бомбы и %d целей. Двойной тап меняет гравитацию, но не задевай красные тела." % target_count
		16:
			var types := ["fruit", "stone", "wood", "glass", "ice"]
			var object_count := 3 + index % 2
			var positions := _object_positions(object_count, "down", index + 53)
			for i in range(object_count):
				var typ := String(types[(index + i) % types.size()])
				var p: Vector2 = positions[i]
				var object_extra: Dictionary = {}
				if typ == "stone":
					object_extra = {"fragments": 4}
				elif typ == "glass":
					object_extra = {"fragments": 6}
				elif typ == "wood":
					object_extra = {"required": 2}
				elif typ == "ice":
					object_extra = {"melt": 2.0}
				objects.append(_o(typ, p.x, p.y, 0.96 + float(i % 2) * 0.08, 3, object_extra))
			var target_count := 5 + index % 5
			targets = _target_grid(target_count, "down", radius, index + 59)
			time_limit = 80.0 + float(index) * 2.0
			par = maxi(2, target_count - 2)
			hint = "Смешанный набор материалов. Используй свойства каждого и закрой %d целей." % target_count

	return _p(id, theme_id, name, hint, objects, targets, gravity, switch_every, time_limit, par, extra)


static func _objects_of(
	type_name: String,
	count: int,
	gravity: String,
	base_size: float,
	slices: int,
	seed: int,
	extra: Dictionary = {}
) -> Array:
	var result: Array = []
	var positions := _object_positions(count, gravity, seed)
	for i in range(count):
		var p: Vector2 = positions[i]
		var size := base_size + float(i % 2) * 0.06
		result.append(_o(type_name, p.x, p.y, size, slices, extra.duplicate(true)))
	return result


static func _object_positions(count: int, gravity: String, seed: int) -> Array:
	var result: Array = []
	var jitter := sin(float(seed) * 0.9) * 0.006
	if gravity == "left" or gravity == "right":
		var ys := _spread_values(count, 0.23, 0.56)
		for i in range(count):
			var x := 0.74 - float(i % 2) * 0.08
			if gravity == "right":
				x = 0.26 + float(i % 2) * 0.08
			result.append(Vector2(x, ys[i] + jitter))
	else:
		var xs := _spread_values(count, 0.22, 0.78)
		var base_y := 0.24 if gravity != "up" else 0.70
		for i in range(count):
			var y := base_y + float(i % 2) * 0.07 + jitter
			result.append(Vector2(xs[i] - jitter, y))
	return result


static func _target_grid(
	count: int,
	gravity: String,
	radius: float,
	seed: int,
	x_min: float = 0.13,
	x_max: float = 0.87
) -> Array:
	var result: Array = []
	if count <= 0:
		return result
	var jitter_x := sin(float(seed) * 1.7) * 0.004
	var jitter_y := cos(float(seed) * 1.3) * 0.003
	if gravity == "left" or gravity == "right":
		var cols := 2 if count > 5 else 1
		var rows := ceili(float(count) / float(cols))
		var ys := _spread_values(rows, 0.22, 0.86)
		for i in range(count):
			var col := i % cols
			var row := i / cols
			var x := 0.11 + float(col) * 0.11
			if gravity == "right":
				x = 0.89 - float(col) * 0.11
			result.append(_t(x + jitter_x, ys[row] + jitter_y, radius))
	else:
		var rows := ceili(float(count) / 5.0)
		var base_y := 0.80
		if gravity == "up":
			base_y = 0.17
		for i in range(count):
			var row := i / 5
			var col := i % 5
			var row_count := mini(5, count - row * 5)
			var xs := _spread_values(row_count, x_min, x_max)
			result.append(_t(xs[col] + jitter_x, base_y + float(row) * 0.10 + jitter_y, radius))
	return result


static func _spread_values(count: int, start: float, finish: float) -> Array:
	var result: Array = []
	if count <= 0:
		return result
	if count == 1:
		result.append((start + finish) * 0.5)
		return result
	for i in range(count):
		result.append(start + (finish - start) * float(i) / float(count - 1))
	return result


static func _gravity_word(direction: String) -> String:
	match direction:
		"left":
			return "влево"
		"right":
			return "вправо"
		"up":
			return "вверх"
	return "вниз"
