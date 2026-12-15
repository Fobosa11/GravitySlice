class_name LevelSelect
extends Control
## Экран всех головоломок: строгая сетка 5 × N, крупные карточки,
## звёзды из ui_sheet и читаемые заголовки тем.

const GAME_SCENE := "res://scenes/Game.tscn"
const MAIN_SCENE := "res://scenes/Main.tscn"
const CYAN := Color("4ff0ff")
const PINK := Color("ff4fd8")
const GOLD := Color("ffd93d")
const MUTED := Color("b0b0d0")
const DIM := Color("6a6a8a")

var _transition: ColorRect
var _scroll: ScrollContainer
var _launching := false
var _drag_index := -1
var _drag_start := Vector2.ZERO
var _dragging := false


func _ready() -> void:
	Engine.time_scale = 1.0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_interface()
	_build_transition()


func _build_interface() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var back := _nav_button("НАЗАД", 160.0, "icon_arrow_left")
	back.pressed.connect(_go_back)
	header.add_child(back)

	var title := _label("%d ГОЛОВОЛОМОК" % PuzzleData.PUZZLE_COUNT, 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color("20113a"))
	header.add_child(title)

	var continue_button := _nav_button("ПРОДОЛЖИТЬ", 214.0, "icon_play")
	continue_button.pressed.connect(_continue_pressed)
	header.add_child(continue_button)

	var progress := _label(
		"РЕШЕНО: %d/%d    ★ %d/%d" % [
			SaveManager.get_solved_puzzles(),
			PuzzleData.PUZZLE_COUNT,
			SaveManager.get_total_puzzle_stars(),
			PuzzleData.PUZZLE_COUNT * 3,
		],
		20,
		MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	root.add_child(progress)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 8
	root.add_child(_scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	_scroll.add_child(content)

	var all_levels := PuzzleData.all()
	var current_id := SaveManager.get_next_puzzle()
	for theme in PuzzleData.THEMES:
		_add_theme(content, int(theme["id"]), String(theme["title"]), String(theme["range"]), all_levels, current_id)

	var footer := _label(
		"★ ЗА ТОЧНОСТЬ: МЕНЬШЕ РАЗРЕЗОВ — БОЛЬШЕ ЗВЁЗД.",
		18,
		DIM,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.custom_minimum_size.y = 30.0
	root.add_child(footer)


func _add_theme(
	parent: VBoxContainer,
	theme_id: int,
	theme_title: String,
	range_text: String,
	all_levels: Array,
	current_id: int
) -> void:
	var theme_levels: Array = []
	for puzzle in all_levels:
		if int(puzzle.get("theme", 0)) == theme_id:
			theme_levels.append(puzzle)
	var theme_stars := 0
	for puzzle in theme_levels:
		theme_stars += SaveManager.get_puzzle_stars(int(puzzle["id"]))
	var max_stars := theme_levels.size() * 3

	var header_panel := PanelContainer.new()
	var header_style: StyleBox = UIStyle.panel_style("panel_small", Color(0.11, 0.11, 0.24, 0.72), 10.0)
	if header_style == null:
		var fallback := StyleBoxFlat.new()
		fallback.bg_color = Color(0.06, 0.06, 0.15, 0.75)
		fallback.border_color = Color(CYAN, 0.18)
		fallback.set_border_width_all(1)
		fallback.set_corner_radius_all(10)
		header_style = fallback
	header_panel.add_theme_stylebox_override("panel", header_style)
	parent.add_child(header_panel)

	var header_margin := MarginContainer.new()
	header_margin.add_theme_constant_override("margin_left", 14)
	header_margin.add_theme_constant_override("margin_right", 14)
	header_margin.add_theme_constant_override("margin_top", 9)
	header_margin.add_theme_constant_override("margin_bottom", 9)
	header_panel.add_child(header_margin)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	header_margin.add_child(line)

	var number := _label("%02d" % theme_id, 24, PINK, HORIZONTAL_ALIGNMENT_LEFT)
	number.custom_minimum_size.x = 50.0
	line.add_child(number)

	var name_label := _label("%s   ·   %s" % [theme_title, range_text], 24, CYAN, HORIZONTAL_ALIGNMENT_LEFT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name_label)

	var star_label := _label("★ %d/%d" % [theme_stars, max_stars], 20, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	star_label.custom_minimum_size.x = 106.0
	line.add_child(star_label)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(center)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	center.add_child(grid)

	for puzzle in theme_levels:
		var id := int(puzzle["id"])
		var stars := SaveManager.get_puzzle_stars(id)
		var unlocked := SaveManager.is_puzzle_unlocked(id)
		var card := LevelCard.new()
		card.setup(id, String(puzzle.get("name", "")), stars, unlocked, id == current_id)
		card.pressed.connect(_start_puzzle.bind(id))
		grid.add_child(card)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4.0
	parent.add_child(spacer)


func _nav_button(text: String, width: float, icon_name: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 58.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", CYAN.lightened(0.2))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_outline_color", Color("070711"))
	button.add_theme_constant_override("outline_size", 4)
	button.add_theme_stylebox_override("normal", _button_style(Color(CYAN, 0.06)))
	button.add_theme_stylebox_override("hover", _button_style(Color(CYAN, 0.18)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(CYAN, 0.3)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	UIStyle.apply_icon(button, icon_name, 22)
	return button


func _button_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Color(CYAN, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _label(text: String, font_size: int, color: Color, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("070711"))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Ручной drag-scroll: карточки — Button, поэтому на телефоне свайп по ним
## иначе не доходил до ScrollContainer.
func _input(event: InputEvent) -> void:
	if _launching or _scroll == null:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			# Не проверяем точное попадание в ScrollContainer: на Android
			# координаты касания могут быть в координатах окна, а не канвы.
			# Короткий тап по кнопке всё равно доходит до Button, а свайп — сюда.
			_drag_index = touch.index
			_drag_start = touch.position
			_dragging = false
		elif touch.index == _drag_index:
			if _dragging:
				get_viewport().set_input_as_handled()
			_drag_index = -1
			_dragging = false
	elif event is InputEventScreenDrag and _drag_index >= 0:
		var drag := event as InputEventScreenDrag
		if drag.index != _drag_index:
			return
		if not _dragging and absf(drag.position.y - _drag_start.y) > 10.0:
			_dragging = true
		if _dragging:
			_scroll.scroll_vertical -= int(round(drag.relative.y))
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_go_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _start_puzzle(id: int) -> void:
	if _launching:
		return
	Session.start_puzzle(id)
	_launch_game()


func _continue_pressed() -> void:
	_start_puzzle(SaveManager.get_next_puzzle())


func _go_back() -> void:
	if _launching:
		return
	get_tree().change_scene_to_file(MAIN_SCENE)


func _launch_game() -> void:
	if _launching:
		return
	_launching = true
	_transition.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(_transition, "color:a", 1.0, 0.22)
	await tween.finished
	get_tree().change_scene_to_file(GAME_SCENE)


func _build_transition() -> void:
	_transition = ColorRect.new()
	_transition.color = Color(0.02, 0.01, 0.05, 0.0)
	_transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition.z_index = 100
	add_child(_transition)
