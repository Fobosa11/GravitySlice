class_name GameHUD
extends Control
## Игровой HUD: очки, жизни, таймер, индикатор гравитации и экран результата.
## Весь интерфейс собран кодом из встроенных элементов — без внешних ассетов.

signal retry_pressed
signal menu_pressed
signal next_pressed

const CYAN := Color("5ef4ff")
const PINK := Color("ff4fa3")
const GOLD := Color("ffe66d")
const MUTED := Color("8f90bd")
const DARK := Color("070711")

var _score_caption: Label
var _score_label: Label
var _goal_label: Label
var _mode_label: Label
var _timer_label: Label
var _lives_label: Label
var _hint_label: Label
var _toast_label: Label
var _announce_title: Label
var _announce_subtitle: Label
var _flash: ColorRect
var _overlay: ColorRect
var _result_title: Label
var _result_details: Label
var _next_button: Button
var _retry_button: Button
var _menu_button: Button
var _quick_retry_button: Button
var _back_button: Button
var _result_stars: HBoxContainer
var _star_rects: Array[TextureRect] = []

var _gravity_direction: Vector2 = Vector2.DOWN
var _gravity_progress: float = 1.0
var _show_gravity_countdown: bool = true
var _pulse: float = 0.0
var _toast_tween: Tween
var _announce_tween: Tween
var _flash_tween: Tween
var _score_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_interface()
	resized.connect(_layout)
	_layout()
	set_process(true)


func _process(delta: float) -> void:
	_pulse += delta
	queue_redraw()


func _build_interface() -> void:
	_score_caption = _new_label("ОЧКИ", 21, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_score_caption)

	_score_label = _new_label("0", 58, CYAN, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_score_label)

	_goal_label = _new_label("ЦЕЛЬ: 0", 22, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_goal_label)

	_mode_label = _new_label("КАМПАНИЯ", 21, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_mode_label)

	_timer_label = _new_label("00:00", 34, Color("e8f6ff"), HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_timer_label)

	_lives_label = _new_label("ЖИЗНИ: 3", 25, PINK, HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(_lives_label)

	_hint_label = _new_label(
		"СВАЙП — РЕЗАТЬ   ·   ДВОЙНОЙ ТАП — ГРАВИТАЦИЯ",
		20,
		Color(MUTED, 0.95),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	add_child(_hint_label)

	_toast_label = _new_label("", 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_toast_label.modulate.a = 0.0
	add_child(_toast_label)

	_announce_title = _new_label("", 52, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_announce_title.add_theme_constant_override("outline_size", 12)
	_announce_title.add_theme_color_override("font_outline_color", Color("140d2c"))
	_announce_title.modulate.a = 0.0
	add_child(_announce_title)

	_announce_subtitle = _new_label("", 22, CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_announce_subtitle.modulate.a = 0.0
	add_child(_announce_subtitle)

	# Компактная кнопка «Заново» — появляется только в головоломках.
	_quick_retry_button = _make_button("ЗАНОВО", PINK)
	_quick_retry_button.custom_minimum_size = Vector2(160.0, 54.0)
	_quick_retry_button.size = Vector2(160.0, 54.0)
	_quick_retry_button.add_theme_font_size_override("font_size", 20)
	_quick_retry_button.visible = false
	var restart_icon := AssetLibrary.get_tex("ui", "icon_restart")
	if restart_icon != null:
		_quick_retry_button.icon = restart_icon
		_quick_retry_button.expand_icon = true
		_quick_retry_button.add_theme_constant_override("icon_max_width", 22)
	_quick_retry_button.pressed.connect(func() -> void: retry_pressed.emit())
	add_child(_quick_retry_button)

	# Постоянная кнопка назад: из головоломки — к уровням, из забега — в меню.
	_back_button = _make_button("НАЗАД", CYAN)
	_back_button.custom_minimum_size = Vector2(160.0, 54.0)
	_back_button.size = Vector2(160.0, 54.0)
	_back_button.add_theme_font_size_override("font_size", 21)
	# Для постоянной кнопки назад нужен явный прямоугольник, а не тонкая
	# текстура-капсула: на светлом фоне она терялась.
	var back_normal := _button_style(CYAN, 0.20)
	back_normal.border_color = Color(CYAN, 0.95)
	back_normal.set_border_width_all(3)
	var back_hover := _button_style(CYAN, 0.32)
	back_hover.border_color = Color.WHITE
	back_hover.set_border_width_all(3)
	var back_pressed := _button_style(CYAN, 0.46)
	back_pressed.border_color = Color.WHITE
	back_pressed.set_border_width_all(3)
	_back_button.add_theme_stylebox_override("normal", back_normal)
	_back_button.add_theme_stylebox_override("hover", back_hover)
	_back_button.add_theme_stylebox_override("pressed", back_pressed)
	UIStyle.apply_icon(_back_button, "icon_arrow_left", 22)
	_back_button.pressed.connect(func() -> void: menu_pressed.emit())
	add_child(_back_button)

	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)

	_build_result_overlay()


func _build_result_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "ResultOverlay"
	_overlay.color = Color(0.025, 0.018, 0.065, 0.92)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	add_child(_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620.0, 0.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("0b0b22")
	panel_style.border_color = Color(CYAN, 0.65)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(22)
	panel_style.shadow_color = Color(CYAN, 0.16)
	panel_style.shadow_size = 24
	panel_style.set_content_margin_all(34)
	panel.add_theme_stylebox_override("panel", panel_style)
	var panel_texture := UIStyle.panel_style("panel_main", Color(0.12, 0.12, 0.24, 0.96), 34.0)
	if panel_texture != null:
		panel.add_theme_stylebox_override("panel", panel_texture)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	_result_title = _new_label("УРОВЕНЬ ПРОЙДЕН", 44, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_result_title.add_theme_constant_override("outline_size", 10)
	_result_title.add_theme_color_override("font_outline_color", Color("20113a"))
	_result_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_result_title)

	_result_stars = HBoxContainer.new()
	_result_stars.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_stars.add_theme_constant_override("separation", 10)
	_result_stars.visible = false
	for i in range(3):
		var star := TextureRect.new()
		star.custom_minimum_size = Vector2(50.0, 50.0)
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_result_stars.add_child(star)
		_star_rects.append(star)
	box.add_child(_result_stars)

	_result_details = _new_label("", 23, Color("c6c8ee"), HORIZONTAL_ALIGNMENT_CENTER)
	_result_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_details.custom_minimum_size.y = 104.0
	box.add_child(_result_details)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4.0
	box.add_child(spacer)

	_next_button = _make_button("ДАЛЬШЕ", CYAN)
	box.add_child(_next_button)
	_retry_button = _make_button("ЗАНОВО", PINK)
	box.add_child(_retry_button)
	_menu_button = _make_button("В МЕНЮ", MUTED)
	box.add_child(_menu_button)

	var next_icon := AssetLibrary.get_tex("ui", "icon_arrow_right")
	if next_icon != null:
		_next_button.icon = next_icon
		_next_button.expand_icon = true
		_next_button.add_theme_constant_override("icon_max_width", 22)
	var retry_icon := AssetLibrary.get_tex("ui", "icon_restart")
	if retry_icon != null:
		_retry_button.icon = retry_icon
		_retry_button.expand_icon = true
		_retry_button.add_theme_constant_override("icon_max_width", 22)
	var menu_icon := AssetLibrary.get_tex("ui", "icon_home")
	if menu_icon != null:
		_menu_button.icon = menu_icon
		_menu_button.expand_icon = true
		_menu_button.add_theme_constant_override("icon_max_width", 22)

	_next_button.pressed.connect(func() -> void: next_pressed.emit())
	_retry_button.pressed.connect(func() -> void: retry_pressed.emit())
	_menu_button.pressed.connect(func() -> void: menu_pressed.emit())


func _new_label(text: String, font_size: int, color: Color, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("090916"))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 68.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 26)
	button.add_theme_color_override("font_color", color.lightened(0.35))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(color, 0.08))
	button.add_theme_stylebox_override("hover", _button_style(color, 0.22))
	button.add_theme_stylebox_override("pressed", _button_style(color, 0.36))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	UIStyle.apply_button_textures(button, color)
	return button


func _button_style(color: Color, fill_alpha: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color, fill_alpha)
	style.border_color = Color(color, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 22.0
	style.content_margin_right = 22.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	return style


func _layout() -> void:
	var viewport_size := size
	_score_caption.position = Vector2(28.0, 18.0)
	_score_caption.size = Vector2(230.0, 28.0)
	_score_label.position = Vector2(26.0, 36.0)
	_score_label.size = Vector2(290.0, 72.0)
	_goal_label.position = Vector2(29.0, 108.0)
	_goal_label.size = Vector2(320.0, 32.0)

	_mode_label.position = Vector2(140.0, 20.0)
	_mode_label.size = Vector2(viewport_size.x - 280.0, 32.0)
	_timer_label.position = Vector2(0.0, 54.0)
	_timer_label.size = Vector2(viewport_size.x, 44.0)

	_lives_label.position = Vector2(viewport_size.x - 280.0, 28.0)
	_lives_label.size = Vector2(252.0, 38.0)

	_toast_label.position = Vector2(0.0, 176.0)
	_toast_label.size = Vector2(viewport_size.x, 38.0)
	_announce_title.position = Vector2(40.0, viewport_size.y * 0.33)
	_announce_title.size = Vector2(viewport_size.x - 80.0, 68.0)
	_announce_subtitle.position = Vector2(40.0, viewport_size.y * 0.33 + 72.0)
	_announce_subtitle.size = Vector2(viewport_size.x - 80.0, 38.0)

	_hint_label.position = Vector2(36.0, viewport_size.y - 112.0)
	_hint_label.size = Vector2(viewport_size.x - 72.0, 64.0)

	_quick_retry_button.position = Vector2(viewport_size.x - 176.0, viewport_size.y - 170.0)
	_quick_retry_button.size = Vector2(160.0, 54.0)
	_back_button.position = Vector2(18.0, 146.0)
	_back_button.size = Vector2(160.0, 54.0)


func set_score(value: int) -> void:
	_score_label.text = str(value)


func set_lives(value: int) -> void:
	_lives_label.visible = value >= 0
	_lives_label.text = "ЖИЗНИ: %d" % maxi(value, 0)


func set_mode_title(value: String) -> void:
	_mode_label.text = value


func set_objective(value: String) -> void:
	_goal_label.text = value


func set_timer_text(value: String) -> void:
	_timer_label.text = value


func set_gravity(direction: Vector2) -> void:
	_gravity_direction = direction.normalized()
	queue_redraw()


func set_gravity_countdown(progress: float, visible_countdown: bool = true) -> void:
	_gravity_progress = clampf(progress, 0.0, 1.0)
	_show_gravity_countdown = visible_countdown
	queue_redraw()


func set_puzzle_hint() -> void:
	set_hint("РАЗРЕЖЬ ФРУКТ ТАК, ЧТОБЫ ОСКОЛКИ УПАЛИ В ЦЕЛИ")


func set_standard_hint() -> void:
	set_hint("СВАЙП — РЕЗАТЬ   ·   ДВОЙНОЙ ТАП — ГРАВИТАЦИЯ")


func set_hint(text: String) -> void:
	# Ручной перенос максимум на две строки: Label не должен разрастаться
	# шире экрана и вылезать за правый край.
	_hint_label.text = _wrap_hint(text.to_upper(), 44, 2)


func _wrap_hint(text: String, max_chars: int, max_lines: int) -> String:
	var words := text.split(" ", false)
	var lines: Array[String] = []
	var current := ""
	var truncated := false
	for word in words:
		var next := word if current.is_empty() else current + " " + word
		if next.length() <= max_chars:
			current = next
		else:
			if not current.is_empty():
				lines.append(current)
			if lines.size() >= max_lines:
				truncated = true
				current = ""
				break
			current = word
	if not current.is_empty() and lines.size() < max_lines:
		lines.append(current)
	if truncated and not lines.is_empty():
		var last := lines[lines.size() - 1]
		if last.length() > max_chars - 3:
			last = last.substr(0, max_chars - 3)
		lines[lines.size() - 1] = last + "…"
	return "\n".join(lines)


func set_retry_visible(value: bool) -> void:
	_quick_retry_button.visible = value


func announce(title: String, subtitle: String = "") -> void:
	_announce_title.text = title
	_announce_subtitle.text = subtitle
	if _announce_tween and _announce_tween.is_valid():
		_announce_tween.kill()
	_announce_title.modulate.a = 0.0
	_announce_subtitle.modulate.a = 0.0
	_announce_tween = create_tween()
	_announce_tween.set_parallel(true)
	_announce_tween.tween_property(_announce_title, "modulate:a", 1.0, 0.18)
	_announce_tween.tween_property(_announce_subtitle, "modulate:a", 1.0, 0.18)
	_announce_tween.set_parallel(false)
	_announce_tween.tween_interval(0.9)
	_announce_tween.set_parallel(true)
	_announce_tween.tween_property(_announce_title, "modulate:a", 0.0, 0.45)
	_announce_tween.tween_property(_announce_subtitle, "modulate:a", 0.0, 0.45)


func show_toast(text: String) -> void:
	_toast_label.text = text
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(0.75)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.35)


func flash(color: Color, strength: float = 0.32) -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.color = Color(color, strength)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, 0.38)


func pulse_score() -> void:
	if _score_tween and _score_tween.is_valid():
		_score_tween.kill()
	_score_label.pivot_offset = _score_label.size * 0.5
	_score_label.scale = Vector2.ONE
	_score_tween = create_tween()
	_score_tween.tween_property(_score_label, "scale", Vector2(1.16, 1.16), 0.07)
	_score_tween.tween_property(_score_label, "scale", Vector2.ONE, 0.16)


func popup_points(screen_position: Vector2, text: String, color: Color = GOLD) -> void:
	var label := _new_label(text, 28, color, HORIZONTAL_ALIGNMENT_CENTER)
	label.size = Vector2(160.0, 42.0)
	label.position = screen_position - Vector2(80.0, 20.0)
	label.z_index = 50
	add_child(label)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position", label.position + Vector2(0.0, -62.0), 0.55)
	tween.tween_property(label, "modulate:a", 0.0, 0.55)
	tween.set_parallel(false)
	tween.tween_callback(label.queue_free)


func show_result(
	won: bool,
	title: String,
	details: String,
	show_next: bool,
	next_label: String = "ДАЛЬШЕ",
	menu_label: String = "В МЕНЮ",
	stars: int = 0
) -> void:
	_result_title.text = title
	_result_title.add_theme_color_override("font_color", Color("9dffb0") if won else Color("ff7f9e"))
	_result_details.text = details
	_next_button.visible = show_next
	_next_button.text = next_label
	_retry_button.visible = true
	_menu_button.visible = true
	_menu_button.text = menu_label
	_result_stars.visible = stars > 0
	if stars > 0:
		for i in range(3):
			var star_tex := AssetLibrary.get_tex("ui", "star_full" if i < stars else "star_empty")
			_star_rects[i].texture = star_tex
			_star_rects[i].visible = star_tex != null
		# Если нарезка ещё не выполнена, звёзды остаются в тексте.
		_result_stars.visible = _star_rects[0].texture != null
	_overlay.visible = true
	_overlay.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_overlay, "modulate:a", 1.0, 0.28)


func hide_result() -> void:
	_overlay.visible = false


func _draw() -> void:
	# Тёмная плашка под нижней подсказкой: текст читается и на светлых целях.
	draw_rect(Rect2(18.0, size.y - 122.0, size.x - 36.0, 92.0), Color(0.01, 0.01, 0.05, 0.6), true)
	var center := Vector2(size.x - 82.0, 208.0)
	var ring_color := Color(CYAN, 0.5)
	if _gravity_direction.x > 0.5:
		ring_color = Color("8dff9b")
	elif _gravity_direction.x < -0.5:
		ring_color = Color("ffb15c")
	elif _gravity_direction.y < -0.5:
		ring_color = Color(PINK)

	draw_circle(center, 40.0, Color(0.02, 0.03, 0.09, 0.55))
	draw_arc(center, 40.0, 0.0, TAU, 40, Color(ring_color, 0.28), 1.8, true)

	if _show_gravity_countdown:
		var start := -PI * 0.5
		var end := start + TAU * _gravity_progress
		draw_arc(center, 40.0, start, end, 40, Color(ring_color, 0.85), 3.5, true)
	else:
		draw_arc(center, 40.0, 0.0, TAU, 40, Color(ring_color, 0.5), 2.2, true)

	# Стрелка направления гравитации. Если есть атлас — используем готовую иконку.
	var direction := _gravity_direction
	if direction.length_squared() < 0.01:
		direction = Vector2.DOWN
	var gravity_icon := _gravity_icon(direction)
	if gravity_icon != null:
		draw_texture_rect(
			gravity_icon,
			Rect2(center - Vector2(30.0, 30.0), Vector2(60.0, 60.0)),
			false,
			Color(1.0, 1.0, 1.0, 0.9)
		)
	else:
		var tip := center + direction * 20.0
		var tail := center - direction * 9.0
		draw_line(tail, tip, ring_color, 4.0, true)
		var perpendicular := Vector2(-direction.y, direction.x)
		draw_line(tip, tip - direction * 9.0 + perpendicular * 6.5, ring_color, 3.0, true)
		draw_line(tip, tip - direction * 9.0 - perpendicular * 6.5, ring_color, 3.0, true)

	var caption_pos := Vector2(center.x - 56.0, center.y + 48.0)
	draw_string(
		ThemeDB.fallback_font,
		caption_pos,
		"ГРАВИТАЦИЯ",
		HORIZONTAL_ALIGNMENT_CENTER,
		112.0,
		17,
		Color(MUTED, 0.85)
	)


func _gravity_icon(direction: Vector2) -> Texture2D:
	var name := "gravity_down"
	if direction.y < -0.5:
		name = "gravity_up"
	elif direction.x < -0.5:
		name = "gravity_left"
	elif direction.x > 0.5:
		name = "gravity_right"
	return AssetLibrary.get_tex("objects", name)
