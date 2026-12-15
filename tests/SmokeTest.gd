extends Node
## Комплексный headless-тест расширенного прототипа.
## Запуск: godot --headless --path . res://tests/SmokeTest.tscn

var failures := 0
var _save_path := "user://progress.cfg"
var _save_backup: PackedByteArray = PackedByteArray()
var _had_save := false


func _ready() -> void:
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if ok:
		print("  OK  ", text)
	else:
		failures += 1
		push_error("FAIL " + text)


func _wait_real(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _backup_save() -> void:
	_had_save = FileAccess.file_exists(_save_path)
	if _had_save:
		_save_backup = FileAccess.get_file_as_bytes(_save_path)


func _restore_save() -> void:
	var absolute := ProjectSettings.globalize_path(_save_path)
	if _had_save:
		var file := FileAccess.open(_save_path, FileAccess.WRITE)
		if file != null:
			file.store_buffer(_save_backup)
			file.close()
	elif FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(absolute)


func _run() -> void:
	_backup_save()
	print("=== GEOMETRY ===")
	var square := PackedVector2Array([
		Vector2(-50.0, -50.0), Vector2(50.0, -50.0),
		Vector2(50.0, 50.0), Vector2(-50.0, 50.0),
	])
	var halves := PolygonCutter.split_polygon(square, Vector2(0.0, -80.0), Vector2(0.0, 80.0))
	_check(halves.size() == 2, "квадрат делится на две половины")
	if halves.size() == 2:
		_check(absf(PolygonCutter.polygon_area(halves[0]) - 5000.0) < 2.0, "площадь половины")
		_check(PolygonCutter.centroid_of(halves[0]).x < 0.0, "центр масс половины")

	print("=== ASSETS ===")
	_check(AssetLibrary.get_tex("objects", "apple") != null, "objects_sheet нарезан и импортирован")
	_check(AssetLibrary.get_tex("ui", "btn_rounded") != null, "ui_sheet нарезан и импортирован")
	_check(AssetLibrary.get_tex("objects", "target_empty") != null, "есть текстура цели")

	print("=== CAMPAIGN + MULTI-SLICE ===")
	Session.start_campaign(1)
	var game := preload("res://scenes/Game.tscn").instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	await get_tree().process_frame
	game.set("_running", false)
	game.set("_target_score", 99999)
	var slice: SliceSystem = game.get_node("SliceSystem")
	var hud: GameHUD = game.get_node("HUDLayer/HUD")
	var gravity: GravityManager = game.get_node("Gravity")
	_check(hud != null and slice != null, "игровые системы созданы")
	_check(hud.get("_back_button") != null and hud.get("_back_button").visible,
		"в игре есть кнопка назад")

	var fruit: ObjectBase = game.call("_spawn_object", "fruit", Vector2(360.0, 640.0), Vector2.ZERO)
	await get_tree().process_frame
	fruit.rotation = 0.0
	fruit.freeze = true
	var score_before: int = game.get("_score")
	var screen_center: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.pressed = true
	press.position = screen_center + Vector2(0.0, -140.0)
	slice.call("_unhandled_input", press)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = screen_center + Vector2(0.0, 140.0)
	slice.call("_unhandled_input", drag)
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = screen_center + Vector2(0.0, 140.0)
	slice.call("_unhandled_input", release)
	await get_tree().process_frame
	await get_tree().process_frame
	var fragments := get_tree().get_nodes_in_group("fragments")
	_check(fragments.size() >= 2, "свайп создаёт осколки")
	_check(game.get("_score") > score_before, "очки начислены")
	_check(fruit.is_retiring, "исходный объект убран")
	var first_fragment := _find_fragment(fragments, 1)
	_check(first_fragment != null, "осколок имеет slice_depth = 1")
	if first_fragment != null:
		_check(first_fragment.can_slice_again, "первый осколок можно резать снова")
		_check(first_fragment.accepts_slice_at(1000.0), "осколок проходит проверку площади и глубины")
		var before_count := fragments.size()
		slice.call("_attempt_cut", first_fragment,
			first_fragment.global_position + Vector2(-80.0, -20.0),
			first_fragment.global_position + Vector2(80.0, 20.0),
			Vector2(0.9, 0.2), 1200.0)
		await get_tree().process_frame
		await get_tree().process_frame
		var after_cut := get_tree().get_nodes_in_group("fragments")
		_check(after_cut.size() > before_count, "осколок режется повторно")
		var second := _find_fragment(after_cut, 2)
		_check(second != null, "появился slice_depth = 2")
		if second != null:
			slice.call("_attempt_cut", second,
				second.global_position + Vector2(-60.0, 0.0),
				second.global_position + Vector2(60.0, 0.0),
				Vector2.RIGHT, 1000.0)
			await get_tree().process_frame
			await get_tree().process_frame
			var third := _find_fragment(get_tree().get_nodes_in_group("fragments"), 3)
			_check(third != null, "появился slice_depth = 3")
			if third != null:
				_check(third.can_slice_again, "крупный осколок можно резать после depth = 3")
				var natural_min := third.min_area_to_slice
				third.min_area_to_slice = third.get_slice_area() * 1.2
				_check(not third.accepts_slice_at(2000.0), "маленькая площадь блокирует резку")
				third.min_area_to_slice = third.get_slice_area() * 0.8
				_check(third.accepts_slice_at(2000.0), "крупная площадь разрешает резку")
				third.min_area_to_slice = natural_min
				var before_fourth := get_tree().get_nodes_in_group("fragments").size()
				slice.call("_attempt_cut", third,
					third.global_position + Vector2(-45.0, -12.0),
					third.global_position + Vector2(45.0, 12.0),
					Vector2(0.95, 0.3), 1200.0)
				await get_tree().process_frame
				await get_tree().process_frame
				_check(get_tree().get_nodes_in_group("fragments").size() > before_fourth,
					"крупный кусок режется глубже старого лимита")
				_check(_find_fragment(get_tree().get_nodes_in_group("fragments"), 4) != null,
					"появился slice_depth = 4")

	print("=== OTHER OBJECT TYPES ===")
	var stone_score: int = game.get("_score")
	var stone: ObjectBase = game.call("_spawn_object", "stone", Vector2(180.0, 400.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(80.0, 400.0), Vector2(280.0, 400.0), 300.0)
	_check(not stone.is_retiring, "медленный свайп не режет камень")
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(80.0, 400.0), Vector2(280.0, 400.0), 2200.0)
	await get_tree().process_frame
	_check(game.get("_score") > stone_score, "быстрый свайп режет камень")

	var wood: ObjectBase = game.call("_spawn_object", "wood", Vector2(520.0, 400.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	var wood_score: int = game.get("_score")
	slice.call("_process_segment", Vector2(400.0, 400.0), Vector2(640.0, 400.0), 800.0)
	await get_tree().process_frame
	_check(not wood.is_retiring and wood.slices_taken == 1, "первый разрез дерева — трещина")
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(400.0, 400.0), Vector2(640.0, 400.0), 800.0)
	await get_tree().process_frame
	_check(game.get("_score") > wood_score, "второй разрез дерева ломает его")

	var ice: ObjectBase = game.call("_spawn_object", "ice", Vector2(300.0, 760.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(230.0, 760.0), Vector2(370.0, 760.0), 1000.0)
	await get_tree().process_frame
	var melting := 0
	for fragment in get_tree().get_nodes_in_group("fragments"):
		if fragment is Fragment and (fragment as Fragment).melt_after > 0.0:
			melting += 1
	_check(melting >= 2, "лёд даёт тающие осколки")

	print("=== CHAIN / GRAVITY ===")
	var chain_target: ObjectBase = game.call("_spawn_object", "fruit", Vector2(560.0, 700.0), Vector2.ZERO)
	await get_tree().process_frame
	var chain_fragment: Fragment = null
	for node in get_tree().get_nodes_in_group("fragments"):
		if node is Fragment:
			var candidate := node as Fragment
			if candidate.slice_depth == 1 and candidate.melt_after < 0.0 and not candidate.is_retiring:
				chain_fragment = candidate
				break
	var chain_score: int = game.get("_score")
	if chain_fragment != null:
		chain_fragment.linear_velocity = Vector2(700.0, 0.0)
		chain_fragment.impacted.emit(chain_fragment, chain_target, chain_target.global_position)
		await _wait_real(0.25)
	_check(chain_fragment != null and game.get("_score") > chain_score, "осколок разрезает другой объект")

	var old_direction := gravity.direction
	gravity.next_direction()
	await get_tree().process_frame
	_check(gravity.direction != old_direction, "гравитация меняет направление")
	_check(hud.get("_gravity_direction") == gravity.direction, "HUD получает направление")
	gravity.set_direction(Vector2.DOWN)
	slice.set("_last_tap_ms", -1000)
	for i in range(2):
		var tap_press := InputEventScreenTouch.new()
		tap_press.index = 0
		tap_press.pressed = true
		tap_press.position = Vector2(300.0, 600.0)
		slice.call("_unhandled_input", tap_press)
		var tap_release := InputEventScreenTouch.new()
		tap_release.index = 0
		tap_release.pressed = false
		tap_release.position = Vector2(300.0, 600.0)
		slice.call("_unhandled_input", tap_release)
	await get_tree().process_frame
	_check(gravity.direction == Vector2.UP, "двойной тап переворачивает гравитацию")

	print("=== 80 FRAGMENT LIMIT ===")
	for i in range(45):
		var extra: ObjectBase = game.call("_spawn_object", "fruit", Vector2(80.0 + float(i % 10) * 60.0, 1000.0), Vector2.ZERO)
		if extra != null:
			extra.freeze = true
			slice.call("_attempt_cut", extra,
				extra.global_position + Vector2(0.0, -80.0),
				extra.global_position + Vector2(0.0, 80.0),
				Vector2.DOWN, 1200.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(get_tree().get_nodes_in_group("fragments").size() <= 80, "лимит 80 осколков соблюдается")
	Engine.time_scale = 1.0

	print("=== BOMB HALO ===")
	var bomb: ObjectBase = game.call("_spawn_object", "bomb", Vector2(400.0, 640.0), Vector2.ZERO)
	await get_tree().process_frame
	_check(bomb.get_node_or_null("BombHalo") != null, "у бомбы есть красный ореол")
	if bomb != null:
		game.call("_on_bomb_hit", bomb)
	await get_tree().process_frame
	_check(game.get("_finished"), "бомба завершает забег")
	_check(hud.get("_overlay").visible, "показан экран результата")
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	print("=== PUZZLE 1 / TARGETS ===")
	Session.start_puzzle(1)
	var puzzle := preload("res://scenes/Game.tscn").instantiate()
	get_tree().root.add_child(puzzle)
	await get_tree().process_frame
	await get_tree().process_frame
	var pm: PuzzleManager = puzzle.get_node("PuzzleManager")
	var targets_root: Node2D = puzzle.get_node("Targets")
	var pslice: SliceSystem = puzzle.get_node("SliceSystem")
	_check(targets_root.get_child_count() == 2, "две цели загружены")
	_check(pm.total_need == 2, "счётчик целей равен 2")
	var puzzle_hud: GameHUD = puzzle.get_node("HUDLayer/HUD")
	_check(puzzle_hud.get("_quick_retry_button").visible, "кнопка «Заново» показана в головоломке")
	var puzzle_fruit: ObjectBase = puzzle.call("_spawn_object", "fruit", Vector2(360.0, 380.0), Vector2.ZERO)
	await get_tree().process_frame
	pslice.call("_attempt_cut", puzzle_fruit,
		Vector2(360.0, 260.0), Vector2(360.0, 500.0), Vector2.DOWN, 1200.0)
	await _wait_real(3.5)
	var filled_now := 0
	for target in targets_root.get_children():
		if target.get("is_filled"):
			filled_now += 1
	_check(filled_now > 0, "осколки физически попадают в цели (%d)" % filled_now)
	if not puzzle.get("_finished"):
		# Добиваем оставшиеся цели напрямую, чтобы проверить завершение и сохранение.
		var spare: ObjectBase = puzzle.call("_spawn_object", "fruit", Vector2(360.0, 380.0), Vector2.ZERO)
		await get_tree().process_frame
		pslice.call("_attempt_cut", spare, Vector2(360.0, 260.0), Vector2(360.0, 500.0), Vector2.DOWN, 1200.0)
		await get_tree().process_frame
		var spare_frags := get_tree().get_nodes_in_group("fragments")
		for target in targets_root.get_children():
			if not target.get("is_filled") and not spare_frags.is_empty():
				target.call("_on_body_entered", spare_frags[0])
				spare_frags.remove_at(0)
		await get_tree().process_frame
	_check(puzzle.get("_finished"), "заполнение всех целей завершает головоломку")
	_check(puzzle_hud.get("_overlay").visible, "показан экран результата головоломки")
	await get_tree().process_frame

	print("=== PROGRESS CONFIG ===")
	SaveManager.record_puzzle(7, 420, 3)
	var cfg := ConfigFile.new()
	var load_error := cfg.load(_save_path)
	_check(load_error == OK, "progress.cfg сохранён")
	_check(int(cfg.get_value("puzzle", "stars_1", 0)) > 0, "победа в головоломке 1 сохранена")
	_check(int(cfg.get_value("puzzle", "stars_7", 0)) == 3, "звёзды головоломки 7 записаны")
	_check(SaveManager.is_puzzle_unlocked(8), "следующая головоломка открыта")

	# Перечитываем файл так, будто игру перезапустили.
	SaveManager.reload_from_disk()
	_check(SaveManager.get_puzzle_stars(7) == 3, "звёзды читаются после перезапуска")
	_check(SaveManager.is_puzzle_unlocked(8), "открытый уровень сохраняется после перезапуска")

	print("=== SAVE MIGRATION 50 → 200 ===")
	# Имитируем файл старой версии: пройдены 1–50, открыт 50-й.
	var old_cfg := ConfigFile.new()
	old_cfg.set_value("meta", "version", 2)
	old_cfg.set_value("progress", "unlocked_puzzle", 50)
	for i in range(1, 51):
		old_cfg.set_value("puzzle", "best_%d" % i, 100 + i)
		old_cfg.set_value("puzzle", "stars_%d" % i, 1 + i % 3)
	_check(old_cfg.save(_save_path) == OK, "создан старый progress.cfg")
	SaveManager.reload_from_disk()
	_check(SaveManager.get_puzzle_stars(1) == 2, "старые звёзды не потеряны")
	_check(SaveManager.get_puzzle_stars(50) == 3, "звёзды 50-го уровня сохранены")
	_check(SaveManager.get_puzzle_stars(200) == 0, "новые 150 уровней начинаются с нуля")
	_check(SaveManager.is_puzzle_unlocked(51), "после 50 уровней открыт 51-й")
	var upgraded := ConfigFile.new()
	_check(upgraded.load(_save_path) == OK, "обновлённый progress.cfg читается")
	_check(int(upgraded.get_value("meta", "version", 0)) == SaveManager.SAVE_VERSION,
		"схема сохранения обновлена")

	print("=== LEVEL SELECT UI ===")
	var select := preload("res://scenes/LevelSelect.tscn").instantiate()
	get_tree().root.add_child(select)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(_count_buttons(select) >= PuzzleData.PUZZLE_COUNT, "сетка выбора содержит 200 уровней")
	var cards := _find_level_cards(select)
	_check(cards.size() == PuzzleData.PUZZLE_COUNT, "ровно 200 карточек уровней")
	var wrong_size := 0
	for card_node in cards:
		var card := card_node as LevelCard
		if card.custom_minimum_size != LevelCard.CARD_SIZE:
			wrong_size += 1
	_check(wrong_size == 0, "все карточки имеют единый увеличенный размер")

	var scroll := select.get("_scroll") as ScrollContainer
	_check(scroll != null, "список уровней использует ScrollContainer")
	if scroll != null:
		scroll.scroll_vertical = 0
		var rect := scroll.get_global_rect()
		var touch_pos := rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.5)
		_check(rect.has_point(touch_pos), "точка свайпа внутри списка")
		var scroll_press := InputEventScreenTouch.new()
		scroll_press.index = 0
		scroll_press.pressed = true
		scroll_press.position = touch_pos
		select.call("_input", scroll_press)
		var scroll_drag := InputEventScreenDrag.new()
		scroll_drag.index = 0
		scroll_drag.position = touch_pos + Vector2(0.0, -140.0)
		scroll_drag.relative = Vector2(0.0, -140.0)
		select.call("_input", scroll_drag)
		await get_tree().process_frame
		_check(scroll.scroll_vertical > 0, "свайп прокручивает список уровней")
		var scroll_release := InputEventScreenTouch.new()
		scroll_release.index = 0
		scroll_release.pressed = false
		scroll_release.position = scroll_drag.position
		select.call("_input", scroll_release)
	select.queue_free()
	await get_tree().process_frame

	Engine.time_scale = 1.0
	_restore_save()
	print("=== RESULT: %s (%d failures) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(0 if failures == 0 else 1)


func _find_fragment(nodes: Array, depth: int) -> Fragment:
	for node in nodes:
		if node is Fragment and not (node as Fragment).is_retiring and (node as Fragment).slice_depth == depth:
			return node as Fragment
	return null


func _count_buttons(root: Node) -> int:
	var total := 0
	for child in root.get_children():
		if child is Button:
			total += 1
		total += _count_buttons(child)
	return total


func _find_level_cards(root: Node) -> Array:
	var result: Array = []
	for child in root.get_children():
		if child is LevelCard:
			result.append(child)
		result.append_array(_find_level_cards(child))
	return result
