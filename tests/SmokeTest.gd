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
				_check(not third.can_slice_again, "на max_slice_depth резка запрещена")
				third.min_area_to_slice = 999999.0
				_check(not third.accepts_slice_at(2000.0), "min_area_to_slice блокирует резку")

	print("=== MULTI-STAGE OBJECTS ===")
	var stone_score: int = game.get("_score")
	var stone: ObjectBase = game.call("_spawn_object", "stone", Vector2(180.0, 400.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(80.0, 400.0), Vector2(280.0, 400.0), 300.0)
	_check(not stone.is_retiring and stone.stage == 0, "медленный свайп не режет камень")
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(80.0, 400.0), Vector2(280.0, 400.0), 2200.0)
	await get_tree().process_frame
	_check(not stone.is_retiring and stone.stage == 1, "первый разрез камня — трещина")
	_check(game.get("_score") == stone_score, "за трещину камня очки не начислены")
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(80.0, 400.0), Vector2(280.0, 400.0), 2200.0)
	await get_tree().process_frame
	_check(stone.is_retiring, "второй разрез раскалывает камень")
	_check(game.get("_score") > stone_score, "очки за камень начислены после распада")

	var wood_score: int = game.get("_score")
	var wood: ObjectBase = game.call("_spawn_object", "wood", Vector2(520.0, 400.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(400.0, 400.0), Vector2(640.0, 400.0), 800.0)
	await get_tree().process_frame
	_check(not wood.is_retiring and wood.stage == 1, "первый разрез дерева — трещина")
	_check(game.get("_score") == wood_score, "за трещину дерева очки не начислены")
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(400.0, 400.0), Vector2(640.0, 400.0), 800.0)
	await get_tree().process_frame
	_check(wood.is_retiring, "второй разрез ломает дерево")
	_check(game.get("_score") > wood_score, "очки за дерево начислены после распада")

	var ice_score: int = game.get("_score")
	var ice: ObjectBase = game.call("_spawn_object", "ice", Vector2(300.0, 760.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(230.0, 760.0), Vector2(370.0, 760.0), 1000.0)
	await get_tree().process_frame
	_check(not ice.is_retiring and ice.stage == 1, "первый разрез льда оставляет треснувший куб")
	_check(game.get("_score") == ice_score, "лёд не начисляет очки на stage 1")
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(230.0, 760.0), Vector2(370.0, 760.0), 1000.0)
	await get_tree().process_frame
	_check(ice.is_retiring, "второй разрез разбивает лёд")
	var melting := 0
	for fragment in get_tree().get_nodes_in_group("fragments"):
		if fragment is Fragment and (fragment as Fragment).melt_after > 0.0:
			melting += 1
	_check(melting >= 6, "лёд даёт 6–8 быстро тающих осколков")

	print("=== GLASS / AUTO-MELT ===")
	var glass: ObjectBase = game.call("_spawn_object", "glass", Vector2(400.0, 900.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	slice.call("_attempt_cut", glass,
		glass.global_position + Vector2(-70.0, 0.0),
		glass.global_position + Vector2(70.0, 0.0),
		Vector2.RIGHT, 1000.0)
	await get_tree().process_frame
	_check(glass.is_retiring, "стекло распадается от одного разреза")
	var glass_shards := 0
	for fragment in get_tree().get_nodes_in_group("fragments"):
		if fragment is Fragment and absf((fragment as Fragment).melt_after - 2.0) < 0.01:
			glass_shards += 1
	_check(glass_shards >= 4, "стекло даёт 4–6 хрупких осколков")

	var melting_ice: ObjectBase = game.call("_spawn_object", "ice", Vector2(600.0, 760.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	slice.call("_attempt_cut", melting_ice,
		melting_ice.global_position + Vector2(-70.0, 0.0),
		melting_ice.global_position + Vector2(70.0, 0.0),
		Vector2.RIGHT, 1000.0)
	await get_tree().process_frame
	_check(float(melting_ice.get("_stage_melt_timer")) > 2.5, "треснувший лёд тает сам за 3 секунды")
	melting_ice.set("_stage_melt_timer", 0.1)
	await _wait_real(0.9)
	_check(melting_ice.is_retiring, "лёд исчезает без второго разреза")

	print("=== COMPOSITE / FROZEN FRUIT ===")
	var objects_before_composite := get_tree().get_nodes_in_group("objects").size()
	var composite: ObjectBase = game.call("_spawn_object", "composite", Vector2(560.0, 900.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	slice.call("_attempt_cut", composite,
		composite.global_position + Vector2(0.0, -80.0),
		composite.global_position + Vector2(0.0, 80.0),
		Vector2.DOWN, 1400.0)
	await get_tree().process_frame
	_check(composite.is_retiring, "композит распадается на две сущности")
	_check(get_tree().get_nodes_in_group("objects").size() == objects_before_composite + 2,
		"композит создаёт фрукт и камень")

	var frozen: ObjectBase = game.call("_spawn_object", "frozen_fruit", Vector2(200.0, 900.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	slice.call("_attempt_cut", frozen,
		frozen.global_position + Vector2(-70.0, 0.0),
		frozen.global_position + Vector2(70.0, 0.0),
		Vector2.RIGHT, 1200.0)
	await get_tree().process_frame
	_check(not frozen.is_retiring and frozen.stage == 1, "первый разрез снимает лёд с фрукта")
	_check(frozen.sprite_name == "apple", "после снятия льда остаётся яблоко")
	slice.get("_cut_this_stroke").clear()
	slice.call("_attempt_cut", frozen,
		frozen.global_position + Vector2(-70.0, 0.0),
		frozen.global_position + Vector2(70.0, 0.0),
		Vector2.RIGHT, 1200.0)
	await get_tree().process_frame
	_check(frozen.is_retiring, "второй разрез делит размороженный фрукт")

	print("=== CHAIN / GRAVITY ===")
	var chain_target: ObjectBase = game.call("_spawn_object", "fruit", Vector2(560.0, 700.0), Vector2.ZERO)
	await get_tree().process_frame
	var chain_fragment: Fragment = _find_fragment(get_tree().get_nodes_in_group("fragments"), 1)
	var chain_score: int = game.get("_score")
	if chain_fragment != null:
		chain_fragment.linear_velocity = Vector2(700.0, 0.0)
		chain_fragment.impacted.emit(chain_fragment, chain_target, chain_target.global_position)
		await get_tree().process_frame
		await get_tree().process_frame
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

	print("=== BOMB ===")
	var bomb: ObjectBase = game.call("_spawn_object", "bomb", Vector2(400.0, 640.0), Vector2.ZERO)
	await get_tree().process_frame
	_check(bomb.get_node_or_null("BombVisual") != null, "у бомбы есть BombVisual")
	_check(bomb.sprite_name == "bomb_red", "бомба использует bomb_red, а не фруктовый спрайт")
	var bomb_visual := bomb.get_node_or_null("BombVisual")
	if bomb_visual != null:
		var alert_before: float = bomb_visual.get("_alert")
		slice.get("_cut_this_stroke").clear()
		slice.call("_process_segment",
			bomb.global_position + Vector2(-80.0, -75.0),
			bomb.global_position + Vector2(80.0, -75.0), 900.0)
		var alert_after: float = bomb_visual.get("_alert")
		_check(alert_after > alert_before, "бомба реагирует на приближение свайпа")
	if bomb != null:
		slice.get("_cut_this_stroke").clear()
		slice.call("_process_segment",
			bomb.global_position + Vector2(-100.0, 0.0),
			bomb.global_position + Vector2(100.0, 0.0), 1200.0)
	await get_tree().process_frame
	_check(game.get("_finished"), "свайп по бомбе завершает забег")
	_check(bomb.is_retiring, "бомба не делится на осколки")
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
	_check(int(cfg.get_value("puzzle", "stars_7", 0)) == 3, "звёзды головоломки 7 записаны")
	_check(SaveManager.is_puzzle_unlocked(8), "следующая головоломка открыта")

	print("=== LEVEL SELECT UI ===")
	var select := preload("res://scenes/LevelSelect.tscn").instantiate()
	get_tree().root.add_child(select)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(_count_buttons(select) >= 50, "сетка выбора содержит 50 уровней")
	var cards := _find_level_cards(select)
	_check(cards.size() == 50, "ровно 50 карточек уровней")
	var wrong_size := 0
	for card_node in cards:
		var card := card_node as LevelCard
		if card.custom_minimum_size != LevelCard.CARD_SIZE:
			wrong_size += 1
	_check(wrong_size == 0, "все карточки имеют единый размер 110×110")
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
