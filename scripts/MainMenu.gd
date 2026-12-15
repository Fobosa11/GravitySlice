class_name MainMenu
extends Control
## Главное меню: выбор трёх режимов, локальная статистика и переход в игру.

const GAME_SCENE := "res://scenes/Game.tscn"
const PUZZLE_SELECT_SCENE := "res://scenes/LevelSelect.tscn"
const CYAN := Color("5ef4ff")
const PINK := Color("ff4fa3")
const GOLD := Color("ffe66d")
const MUTED := Color("8f90bd")

var _transition: ColorRect
var _launching: bool = false
var _campaign_button: Button
var _endless_button: Button
var _puzzle_button: Button


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_interface()
	_build_transition()


func _build_interface() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(640.0, 0.0)
	column.add_theme_constant_override("separation", 18)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(column)

	var eyebrow := _label("GRAVITY SLICE  //  OFFLINE  //  1.2.1", 17, Color(CYAN, 0.72), HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(eyebrow)

	var title := _label("ГРАВИ-РЕЖЬ", 72, Color("f5f2ff"), HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_constant_override("outline_size", 15)
	title.add_theme_color_override("font_outline_color", Color("2b0d48"))
	title.add_theme_color_override("font_shadow_color", Color(1.0, 0.23, 0.65, 0.35))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 5)
	column.add_child(title)

	var subtitle := _label("РЕЖЬ  ·  ЛЕТИ  ·  ПЕРЕВОРАЧИВАЙ ГРАВИТАЦИЮ", 20, Color("bcc4ef"), HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(subtitle)

	column.add_child(_separator())

	var spacer_top := Control.new()
	spacer_top.custom_minimum_size.y = 8.0
	column.add_child(spacer_top)

	_campaign_button = _mode_button("", CYAN)
	column.add_child(_campaign_button)
	_campaign_button.pressed.connect(_on_campaign_pressed)
	UIStyle.apply_icon(_campaign_button, "icon_fruit", 42)

	_endless_button = _mode_button("", PINK)
	column.add_child(_endless_button)
	_endless_button.pressed.connect(_on_endless_pressed)
	UIStyle.apply_icon(_endless_button, "icon_trophy", 42)

	_puzzle_button = _mode_button("", GOLD)
	column.add_child(_puzzle_button)
	_puzzle_button.pressed.connect(_on_puzzle_pressed)
	UIStyle.apply_icon(_puzzle_button, "icon_target", 42)

	column.add_child(_separator())

	var stats := _label("", 20, Color(MUTED, 0.92), HORIZONTAL_ALIGNMENT_CENTER)
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.custom_minimum_size.y = 58.0
	stats.text = _build_stats()
	column.add_child(stats)

	var tip_panel := PanelContainer.new()
	var tip_style := StyleBoxFlat.new()
	tip_style.bg_color = Color(0.06, 0.07, 0.16, 0.7)
	tip_style.border_color = Color(0.35, 0.85, 1.0, 0.18)
	tip_style.set_border_width_all(1)
	tip_style.set_corner_radius_all(12)
	tip_style.set_content_margin_all(16)
	tip_panel.add_theme_stylebox_override("panel", tip_style)
	var tip_texture := UIStyle.panel_style("panel_small", Color(0.16, 0.16, 0.3, 0.9), 16.0)
	if tip_texture != null:
		tip_panel.add_theme_stylebox_override("panel", tip_texture)
	column.add_child(tip_panel)

	var tip := _label(
		"СВАЙП — РАЗРЕЗ   ·   ДВОЙНОЙ ТАП — ГРАВИТАЦИЯ\nПОЛНОСТЬЮ ОФЛАЙН. БЕЗ РЕКЛАМЫ. БЕЗ СЕТИ.",
		18,
		Color(MUTED, 0.9),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	tip.add_theme_constant_override("line_spacing", 6)
	tip_panel.add_child(tip)

	var footer := _label("ВЕРСИЯ 1.2.1  ·  200 ГОЛОВОЛОМОК  ·  GODOT 4.x", 18, Color(MUTED, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(footer)

	_refresh_buttons()


func _refresh_buttons() -> void:
	var level := SaveManager.get_unlocked_level()
	var stars := 0
	for i in range(1, SaveManager.LEVEL_COUNT + 1):
		stars += SaveManager.get_stars(i)
	var solved := SaveManager.get_solved_puzzles()
	_campaign_button.text = "КАМПАНИЯ   ·   УРОВЕНЬ %d / %d   ·   ★ %d" % [
		level, SaveManager.LEVEL_COUNT, stars
	]
	_endless_button.text = "БЕСКОНЕЧНОСТЬ   ·   РЕКОРД %d" % SaveManager.endless_best
	_puzzle_button.text = "ГОЛОВОЛОМКА   ·   РЕШЕНО %d / %d" % [solved, SaveManager.PUZZLE_COUNT]


func _build_stats() -> String:
	var parts: Array[String] = []
	for i in range(1, SaveManager.LEVEL_COUNT + 1):
		var best := SaveManager.get_campaign_best(i)
		if best > 0:
			parts.append("УР.%d: %d" % [i, best])
	if parts.is_empty():
		return "ПРОГРЕСС СОХРАНЯЕТСЯ ЛОКАЛЬНО"
	return "ЛУЧШИЕ РЕЗУЛЬТАТЫ   ·   " + "   ".join(parts)


func _mode_button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(640.0, 92.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 26)
	button.add_theme_color_override("font_color", color.lightened(0.25))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(color, 0.06))
	button.add_theme_stylebox_override("hover", _button_style(color, 0.18))
	button.add_theme_stylebox_override("pressed", _button_style(color, 0.32))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# Если нарезанный атлас уже импортирован — используем неоновую текстуру кнопки.
	UIStyle.apply_button_textures(button, color)
	return button


func _button_style(color: Color, fill_alpha: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color, fill_alpha)
	style.border_color = Color(color, 0.58)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	style.shadow_color = Color(color, 0.12)
	style.shadow_size = 10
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
	return label


func _separator() -> Control:
	var line := ColorRect.new()
	line.color = Color(0.4, 0.9, 1.0, 0.16)
	line.custom_minimum_size = Vector2(640.0, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _build_transition() -> void:
	_transition = ColorRect.new()
	_transition.color = Color(0.02, 0.01, 0.05, 0.0)
	_transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition.z_index = 100
	add_child(_transition)


func _on_campaign_pressed() -> void:
	Session.start_campaign(SaveManager.get_unlocked_level())
	_launch_game()


func _on_endless_pressed() -> void:
	Session.start_endless()
	_launch_game()


func _on_puzzle_pressed() -> void:
	_launch_scene(PUZZLE_SELECT_SCENE)


func _launch_game() -> void:
	_launch_scene(GAME_SCENE)


func _launch_scene(scene_path: String) -> void:
	if _launching:
		return
	_launching = true
	_transition.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(_transition, "color:a", 1.0, 0.22)
	await tween.finished
	get_tree().change_scene_to_file(scene_path)
