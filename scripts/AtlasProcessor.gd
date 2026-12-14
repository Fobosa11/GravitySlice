class_name AtlasProcessor
extends RefCounted
## Нарезка двух атласов 1024×1024 (8×8 по 128 px) и удаление белого фона.
##
## Важно: белый фон удаляется только по «связности» от края ячейки. Поэтому
## белые блики внутри стекла/панелей и полупрозрачные заливки сохраняются.

const CELL_SIZE := 128
const CROP := 2
const OUTPUT_SIZE := CELL_SIZE - CROP * 2
const UI_SOURCE := "res://assets/ui_sheet.png"
const OBJECTS_SOURCE := "res://assets/objects_sheet.png"
const UI_OUTPUT := "res://assets/sliced/ui"
const OBJECTS_OUTPUT := "res://assets/sliced/objects"

const UI_NAMES := [
	"btn_rounded", "btn_rounded_pressed", "btn_rounded_disabled", "btn_square",
	"btn_square_pressed", "btn_pill", "btn_back", "btn_close",
	"panel_main", "panel_small", "panel_dialog", "header_bar",
	"footer_bar", "progress_empty", "progress_cyan", "progress_pink",
	"node_empty", "node_done_cyan", "node_done_gold", "node_locked",
	"node_current", "node_boss", "path_dashed", "path_solid",
	"star_empty", "star_half", "star_full", "star_gold",
	"star_burst_ui", "badge_1", "badge_2", "badge_3",
	"icon_clock", "icon_target", "icon_gravity", "icon_slice",
	"icon_fruit", "icon_bomb", "icon_lock", "icon_settings",
	"icon_sound_on", "icon_sound_off", "icon_music_on", "icon_music_off",
	"icon_vibe_on", "icon_vibe_off", "icon_pause", "icon_play",
	"icon_restart", "icon_hint", "icon_home", "icon_arrow_left",
	"icon_arrow_right", "icon_check", "icon_cross", "icon_trophy",
	"bg_gradient", "bg_grid", "bg_stars", "bg_diagonal",
	"bg_vignette", "frame_corner", "deco_line_h", "deco_line_v",
]

# Статический буфер для BFS: PackedByteArray нельзя передавать в helper
# на каждый пиксель — это создавало бы копию всего изображения.
static var _bg_data: PackedByteArray = PackedByteArray()

const OBJECTS_NAMES := [
	"apple", "watermelon", "orange", "banana", "grapes", "strawberry", "pear", "peach",
	"apple_cut", "watermelon_cut", "orange_cut", "banana_cut", "grapes_cut",
	"strawberry_cut", "pear_cut", "peach_cut",
	"stone", "stone_cracked", "stone_shattered", "wood", "wood_cracked",
	"wood_split", "boulder", "boulder_cracked",
	"ice_cube", "ice_melting", "ice_shard", "glass_shard", "glass_cracked",
	"composite", "composite_cracked", "frozen_apple",
	"bomb", "bomb_fuse", "bomb_explode", "star", "star_burst", "gold_star",
	"bomb_red", "bomb_defused",
	"juice_pink", "juice_green", "juice_orange", "dust_white", "spark_cyan",
	"confetti_yellow", "smoke_red", "ice_particles",
	"target_empty", "target_filled", "target_pulse1", "target_pulse2",
	"target_hit", "wall_tile", "spike_tile", "floor_tile",
	"portal1", "portal2", "platform", "sticky_wall", "gravity_down",
	"gravity_up", "gravity_left", "gravity_right",
]


static func ui_names() -> Array:
	return UI_NAMES


static func objects_names() -> Array:
	return OBJECTS_NAMES


## Нарезать оба листа. Возвращает статистику для редактора и логов.
static func slice_all() -> Dictionary:
	var report := {
		"saved": 0,
		"cleared_pixels": 0,
		"skipped": [],
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(UI_OUTPUT))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OBJECTS_OUTPUT))

	_slice_sheet(UI_SOURCE, UI_OUTPUT, UI_NAMES, report)
	_slice_sheet(OBJECTS_SOURCE, OBJECTS_OUTPUT, OBJECTS_NAMES, report)
	return report


static func _slice_sheet(source_path: String, output_dir: String, names: Array, report: Dictionary) -> void:
	var source := Image.load_from_file(ProjectSettings.globalize_path(source_path))
	if source == null:
		report["skipped"].append(source_path)
		return
	source.convert(Image.FORMAT_RGBA8)

	for row in range(8):
		for col in range(8):
			var index := row * 8 + col
			if index >= names.size():
				continue
			var rect := Rect2i(
				col * CELL_SIZE + CROP,
				row * CELL_SIZE + CROP,
				OUTPUT_SIZE,
				OUTPUT_SIZE
			)
			var cell := source.get_region(rect)
			cell.convert(Image.FORMAT_RGBA8)
			report["cleared_pixels"] += _remove_connected_white(cell)
			var filename := String(names[index]) + ".png"
			var absolute := ProjectSettings.globalize_path(output_dir.path_join(filename))
			var error := cell.save_png(absolute)
			if error == OK:
				report["saved"] += 1
			else:
				report["skipped"].append(filename + ": " + error_string(error))


## Удаляем белый фон, связанный с границами ячейки. Внутренние белые блики
## и полупрозрачные элементы остаются нетронутыми.
static func _remove_connected_white(image: Image) -> int:
	var width := image.get_width()
	var height := image.get_height()
	var data := image.get_data() # RGBA8: 4 байта на пиксель.
	_bg_data = data
	var background := PackedByteArray()
	background.resize(width * height)
	background.fill(0)
	var stack := PackedInt32Array()

	# Затравка от всех границ ячейки.
	for x in range(width):
		var top_index := x
		var bottom_index := (height - 1) * width + x
		if background[top_index] == 0 and _is_background_at(top_index * 4):
			background[top_index] = 1
			stack.append(top_index)
		if background[bottom_index] == 0 and _is_background_at(bottom_index * 4):
			background[bottom_index] = 1
			stack.append(bottom_index)
	for y in range(height):
		var left_index := y * width
		var right_index := y * width + width - 1
		if background[left_index] == 0 and _is_background_at(left_index * 4):
			background[left_index] = 1
			stack.append(left_index)
		if background[right_index] == 0 and _is_background_at(right_index * 4):
			background[right_index] = 1
			stack.append(right_index)

	var head := 0
	while head < stack.size():
		var index := stack[head]
		head += 1
		var x := index % width
		var y := index / width
		if x > 0:
			var left := index - 1
			if background[left] == 0 and _is_background_at(left * 4):
				background[left] = 1
				stack.append(left)
		if x < width - 1:
			var right := index + 1
			if background[right] == 0 and _is_background_at(right * 4):
				background[right] = 1
				stack.append(right)
		if y > 0:
			var up := index - width
			if background[up] == 0 and _is_background_at(up * 4):
				background[up] = 1
				stack.append(up)
		if y < height - 1:
			var down := index + width
			if background[down] == 0 and _is_background_at(down * 4):
				background[down] = 1
				stack.append(down)

	var cleared := 0
	for y in range(height):
		for x in range(width):
			var pixel_index := y * width + x
			if background[pixel_index] == 0:
				continue
			var offset := pixel_index * 4
			var r := data[offset]
			var g := data[offset + 1]
			var b := data[offset + 2]
			var old_alpha := data[offset + 3]
			if old_alpha == 0:
				continue
			var new_alpha := old_alpha
			if r > 234 and g > 234 and b > 234:
				new_alpha = 0
			else:
				var brightness := maxi(r, maxi(g, b)) / 255.0
				var whiteness := mini(r, mini(g, b)) / 255.0
				if brightness > 0.85 and whiteness > 0.76:
					var soft := clampf((1.0 - brightness) * 3.0, 0.0, 1.0)
					new_alpha = int(float(old_alpha) * soft)
			if new_alpha < old_alpha:
				cleared += 1
				data[offset + 3] = new_alpha

	# Остатки линий сетки: после обрезки 2 px чистим ещё 3 px внешней рамки.
	# Объекты и UI-элементы не касаются края ячейки, поэтому это безопасно.
	var edge := 3
	for y in range(height):
		for x in range(width):
			if x >= edge and x < width - edge and y >= edge and y < height - edge:
				continue
			var offset := (y * width + x) * 4
			if data[offset + 3] > 0:
				cleared += 1
				data[offset + 3] = 0

	image.set_data(width, height, false, Image.FORMAT_RGBA8, data)
	_bg_data = PackedByteArray()
	return cleared


## Проверка «белый/светло-серый фон» по байтам RGBA.
static func _is_background_at(offset: int) -> bool:
	if _bg_data[offset + 3] == 0:
		return false
	var brightness := maxi(_bg_data[offset], maxi(_bg_data[offset + 1], _bg_data[offset + 2]))
	var whiteness := mini(_bg_data[offset], mini(_bg_data[offset + 1], _bg_data[offset + 2]))
	return brightness > 209 and whiteness > 153



