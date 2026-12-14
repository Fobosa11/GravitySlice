class_name PuzzleSelect
extends Control
## Экран выбора 50 головоломок: шесть тем, сетка 5×N и локальные звёзды.

const GAME_SCENE := "res://scenes/Game.tscn"
const MAIN_SCENE := "res://scenes/Main.tscn"
const CYAN := Color("5ef4ff")
const PINK := Color("ff4fa3")
const GOLD := Color("ffe66d")
const MUTED := Color("8f90bd")
const DANGER := Color("ff5b7a")

var _transition: ColorRect
var _launching: bool = false


func _ready() -> void:
	Engine.time_scale = 1.0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_interface()
	_build_transition()


func _build_interface() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var back := _button("← НАЗАД", MUTED, 84.0, 52.0)
	back.custom_minimum_size = Vector2(120.0, 52.0)
	back.add_theme_font_size_override("font_size", 16)
	back.pressed.connect(_go_back)
	UIStyle.apply_icon(back, "icon_arrow_left", 18)
	header.add_child(back)

	var title := _label("50 ГОЛОВОЛОМОК", 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color("23103c"))
	header.add_child(title)

	var continue_button := _button("ПРОДОЛЖИТЬ", CYAN, 150.0, 52.0)
	continue_button.add_theme_font_size_override("font_size", 16)
	continue_button.pressed.connect(_continue_pressed)
	UIStyle.apply_icon(continue_button, "icon_play", 18)
	header.add_child(continue_button)

	var progress := _label(
		"РЕШЕНО: %d / %d      ★ %d / %d" % [
			SaveManager.get_solved_puzzles(),
			PuzzleData.PUZZLE_COUNT,
			SaveManager.get_total_puzzle_stars(),
			PuzzleData.PUZZLE_COUNT * 3,
		],
		16,
		Color(MUTED, 0.95),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	root.add_child(progress)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)

	var all_levels := PuzzleData.all()
	for theme in PuzzleData.THEMES:
		_add_theme_section(content, int(theme["id"]), String(theme["title"]), String(theme["range"]), all_levels)

	var footer := _label(
		"ЗВЁЗДЫ ДАЮТСЯ ЗА ТОЧНОСТЬ: ЧЕМ МЕНЬШЕ РАЗРЕЗОВ, ТЕМ ВЫШЕ РЕЗУЛЬТАТ",
		13,
		Color(MUTED, 0.7),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	root.add_child(footer)


func _add_theme_section(parent: VBoxContainer, theme_id: int, title: String, range_text: String, all_levels: Array) -> void:
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	var number := _label("%02d" % theme_id, 18, PINK, HORIZONTAL_ALIGNMENT_LEFT)
	number.custom_minimum_size = Vector2(42.0, 26.0)
	heading.add_child(number)
	var name_label := _label("%s   ·   %s" % [title, range_text], 16, Color(CYAN, 0.9), HORIZONTAL_ALIGNMENT_LEFT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(name_label)
	var theme_stars := 0
	for i in range(1, PuzzleData.PUZZLE_COUNT + 1):
		var puzzle := PuzzleData.get_puzzle(i)
		if int(puzzle.get("theme", 0)) == theme_id:
			theme_stars += SaveManager.get_puzzle_stars(i)
	var stars_label := _label("★ %d" % theme_stars, 15, Color(GOLD, 0.8), HORIZONTAL_ALIGNMENT_RIGHT)
	stars_label.custom_minimum_size = Vector2(70.0, 26.0)
	heading.add_child(stars_label)
	var right_pad := Control.new()
	right_pad.custom_minimum_size.x = 16.0
	heading.add_child(right_pad)
	parent.add_child(heading)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(grid)

	for puzzle in all_levels:
		if int(puzzle.get("theme", 0)) != theme_id:
			continue
		var id := int(puzzle["id"])
		var unlocked := SaveManager.is_puzzle_unlocked(id)
		var stars := SaveManager.get_puzzle_stars(id)
		var button := Button.new()
		button.custom_minimum_size = Vector2(0.0, 80.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_font_size_override("font_size", 17)
		button.add_theme_color_override("font_outline_color", Color("090916"))
		button.add_theme_constant_override("outline_size", 4)
		if unlocked:
			button.text = "%02d\n%s" % [id, _stars_text(stars)]
			button.add_theme_color_override("font_color", CYAN if stars == 0 else GOLD)
			button.add_theme_stylebox_override("normal", _style(Color(CYAN, 0.06), Color(CYAN, 0.42)))
			button.add_theme_stylebox_override("hover", _style(Color(CYAN, 0.18), Color(CYAN, 0.8)))
			button.add_theme_stylebox_override("pressed", _style(Color(CYAN, 0.28), CYAN))
			UIStyle.apply_button_textures(button, CYAN)
			button.pressed.connect(func() -> void: _start_puzzle(id))
		else:
			button.text = "%02d\n· · ·" % id
			button.disabled = true
			button.add_theme_color_override("font_color", Color(MUTED, 0.4))
			button.add_theme_stylebox_override("normal", _style(Color(0.08, 0.08, 0.15, 0.8), Color(MUTED, 0.15)))
			button.add_theme_stylebox_override("disabled", _style(Color(0.08, 0.08, 0.15, 0.8), Color(MUTED, 0.15)))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		grid.add_child(button)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 8.0
	parent.add_child(spacer)


func _stars_text(stars: int) -> String:
	var result := ""
	for i in range(3):
		result += "★" if i < stars else "☆"
	return result


func _start_puzzle(id: int) -> void:
	if _launching:
		return
	Session.start_puzzle(id)
	_launch_game()


func _continue_pressed() -> void:
	Session.start_puzzle(SaveManager.get_next_puzzle())
	_launch_game()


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


func _button(text: String, color: Color, min_width: float, min_height: float) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(min_width, min_height)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", color.lightened(0.25))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _style(Color(color, 0.06), Color(color, 0.5)))
	button.add_theme_stylebox_override("hover", _style(Color(color, 0.18), Color(color, 0.8)))
	button.add_theme_stylebox_override("pressed", _style(Color(color, 0.3), color))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(8)
	return style


func _label(text: String, font_size: int, color: Color, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("080812"))
	label.add_theme_constant_override("outline_size", 4)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
