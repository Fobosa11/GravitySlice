class_name LevelCard
extends Button
## Единая карточка уровня 110×110: число, звёзды или замок, неоновая рамка.
## Использует node_empty / node_current / node_done_cyan / node_locked из ui_sheet.

const CARD_SIZE := Vector2(110.0, 110.0)
const CYAN := Color("4ff0ff")
const PINK := Color("ff4fd8")
const GOLD := Color("ffd93d")
const EMPTY_STAR := Color("4a4a6a")

var level_id: int = 1
var level_name: String = ""
var stars: int = 0
var unlocked: bool = false
var current: bool = false

var _bg: TextureRect
var _frame: Panel
var _number_label: Label
var _stars_row: HBoxContainer
var _lock_icon: TextureRect
var _frame_style: StyleBoxFlat
var _pulse_tween: Tween


func setup(id: int, display_name: String, star_count: int, is_unlocked: bool, is_current: bool) -> void:
	level_id = id
	level_name = display_name
	stars = clampi(star_count, 0, 3)
	unlocked = is_unlocked
	current = is_current
	tooltip_text = "%02d · %s" % [level_id, level_name]


func _ready() -> void:
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if unlocked else Control.CURSOR_ARROW
	disabled = not unlocked
	# Полностью прозрачный Button: визуал рисуют текстура и рамка карточки.
	var empty_style := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, empty_style)
	_build_card()
	_refresh()


func _build_card() -> void:
	_bg = TextureRect.new()
	_bg.name = "Background"
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_number_label = Label.new()
	_number_label.name = "Number"
	_number_label.text = "%02d" % level_id
	_number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_number_label.position = Vector2(0.0, 7.0)
	_number_label.size = Vector2(CARD_SIZE.x, 44.0)
	_number_label.add_theme_font_size_override("font_size", 30)
	_number_label.add_theme_color_override("font_outline_color", Color("070711"))
	_number_label.add_theme_constant_override("outline_size", 6)
	_number_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_number_label)

	_stars_row = HBoxContainer.new()
	_stars_row.name = "Stars"
	_stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_stars_row.position = Vector2(0.0, 65.0)
	_stars_row.size = Vector2(CARD_SIZE.x, 24.0)
	_stars_row.add_theme_constant_override("separation", 3)
	_stars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stars_row)

	_lock_icon = TextureRect.new()
	_lock_icon.name = "Lock"
	_lock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_lock_icon.position = Vector2(42.0, 63.0)
	_lock_icon.size = Vector2(26.0, 26.0)
	_lock_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock_icon.modulate = Color(0.62, 0.62, 0.82, 0.8)
	add_child(_lock_icon)

	# Рамка рисуется поверх фоновой текстуры и даёт единый формат всем карточкам.
	_frame = Panel.new()
	_frame.name = "Frame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame_style = StyleBoxFlat.new()
	_frame_style.bg_color = Color.TRANSPARENT
	_frame_style.set_corner_radius_all(15)
	_frame.add_theme_stylebox_override("panel", _frame_style)
	add_child(_frame)


func _refresh() -> void:
	if _bg == null:
		return
	var bg_name := "node_empty"
	if not unlocked:
		bg_name = "node_locked"
	elif stars > 0:
		bg_name = "node_done_cyan"
	elif current:
		bg_name = "node_current"
	_bg.texture = AssetLibrary.get_tex("ui", bg_name)

	if not unlocked:
		_number_label.add_theme_color_override("font_color", Color("6a6a8a"))
	else:
		_number_label.add_theme_color_override("font_color", CYAN if stars > 0 else Color("e9f9ff"))

	for child in _stars_row.get_children():
		child.queue_free()
	if not unlocked:
		_stars_row.visible = false
		_lock_icon.visible = true
		_lock_icon.texture = AssetLibrary.get_tex("ui", "icon_lock")
	else:
		_stars_row.visible = true
		_lock_icon.visible = false
		for i in range(3):
			var star := TextureRect.new()
			star.custom_minimum_size = Vector2(17.0, 17.0)
			star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var is_filled := i < stars
			star.texture = AssetLibrary.get_tex("ui", "star_full" if is_filled else "star_empty")
			star.modulate = GOLD if is_filled else EMPTY_STAR
			_stars_row.add_child(star)

	_update_frame()
	if current and unlocked:
		_start_pulse()
	elif _pulse_tween and _pulse_tween.is_valid():
		_pulse_tween.kill()
		_frame.modulate.a = 1.0


func _update_frame() -> void:
	var color := Color("4a4a6a")
	var width := 1
	var shadow := 0
	if not unlocked:
		color = Color(0.29, 0.29, 0.42, 0.55)
	elif stars > 0:
		color = CYAN
		width = 2
		shadow = 10
	elif current:
		color = CYAN
		width = 3
		shadow = 14
	else:
		color = Color(CYAN, 0.32)
		width = 1
	_frame_style.border_color = color
	_frame_style.set_border_width_all(width)
	_frame_style.shadow_color = Color(color, 0.48)
	_frame_style.shadow_size = shadow


func _start_pulse() -> void:
	if _pulse_tween and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_frame.modulate.a = 1.0
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_property(_frame, "modulate:a", 0.42, 0.55)
	_pulse_tween.tween_property(_frame, "modulate:a", 1.0, 0.55)
