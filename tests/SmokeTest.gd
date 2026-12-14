extends Node
## Быстрый headless-тест прототипа.
## Запуск: godot --headless --path . res://tests/SmokeTest.tscn

var _failures: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  OK  ", message)
	else:
		_failures += 1
		push_error("FAIL " + message)


func _run() -> void:
	print("=== GEOMETRY ===")
	var square := PackedVector2Array([
		Vector2(-50.0, -50.0),
		Vector2(50.0, -50.0),
		Vector2(50.0, 50.0),
		Vector2(-50.0, 50.0),
	])
	var halves := PolygonCutter.split_polygon(square, Vector2(0.0, -80.0), Vector2(0.0, 80.0))
	_check(halves.size() == 2, "квадрат делится на две половины")
	if halves.size() == 2:
		_check(absf(PolygonCutter.polygon_area(halves[0]) - 5000.0) < 2.0, "площадь левой половины")
		_check(absf(PolygonCutter.polygon_area(halves[1]) - 5000.0) < 2.0, "площадь правой половины")
		var c0 := PolygonCutter.centroid_of(halves[0])
		var c1 := PolygonCutter.centroid_of(halves[1])
		_check(c0.x < 0.0 and c1.x > 0.0, "центры масс половин по разные стороны")

	print("=== CAMPAIGN / SLICING ===")
	Session.start_campaign(1)
	var game := preload("res://scenes/Game.tscn").instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	await get_tree().process_frame

	var slice: SliceSystem = game.get_node("SliceSystem")
	var hud: GameHUD = game.get_node("HUDLayer/HUD")
	var gravity: GravityManager = game.get_node("Gravity")
	_check(slice != null, "SliceSystem существует")
	_check(hud != null, "HUD существует")

	game.set("_running", false)
	game.set("_target_score", 99999) # не даём тестовым разрезам завершить кампанию досрочно
	var fruit: ObjectBase = game.call("_spawn_object", "fruit", Vector2(360.0, 640.0), Vector2.ZERO)
	await get_tree().process_frame
	_check(fruit != null and not fruit.is_retiring, "фрукт заспавнен")
	var score_before: int = game.get("_score")
	var objects_before := get_tree().get_nodes_in_group("objects").size()

	# Свайп через настоящий обработчик ввода. Центр экрана = центр камеры (360, 640).
	var screen_center: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.pressed = true
	press.position = screen_center + Vector2(0.0, -130.0)
	slice.call("_unhandled_input", press)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = screen_center + Vector2(0.0, 130.0)
	slice.call("_unhandled_input", drag)
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = screen_center + Vector2(0.0, 130.0)
	slice.call("_unhandled_input", release)
	await get_tree().process_frame
	await get_tree().process_frame
	var fragments := get_tree().get_nodes_in_group("fragments")
	_check(fragments.size() >= 2, "после свайпа появились осколки (%d)" % fragments.size())
	_check(game.get("_score") > score_before, "очки начислены")
	_check(hud.get("_score_label").text == str(game.get("_score")), "HUD показывает очки")
	_check(get_tree().get_nodes_in_group("objects").size() < objects_before + 1, "исходный объект убран/в пуле")

	print("=== STONE / SPEED GATE ===")
	var stone: ObjectBase = game.call("_spawn_object", "stone", Vector2(210.0, 300.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	var score_stone: int = game.get("_score")
	slice.call("_process_segment", Vector2(120.0, 300.0), Vector2(300.0, 300.0), 300.0)
	await get_tree().process_frame
	_check(not stone.is_retiring and game.get("_score") == score_stone, "медленный свайп не режет камень")
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(120.0, 300.0), Vector2(300.0, 300.0), 2200.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(game.get("_score") > score_stone, "быстрый свайп режет камень")
	_check(get_tree().get_nodes_in_group("fragments").size() >= 6, "камень даёт 4 осколка")

	print("=== WOOD / TWO CUTS ===")
	var wood: ObjectBase = game.call("_spawn_object", "wood", Vector2(510.0, 320.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	var score_wood: int = game.get("_score")
	slice.call("_process_segment", Vector2(390.0, 320.0), Vector2(630.0, 320.0), 900.0)
	await get_tree().process_frame
	_check(not wood.is_retiring and wood.slices_taken == 1, "первый разрез дерева даёт трещину")
	_check(game.get("_score") == score_wood, "за трещину очки не начисляются")
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(390.0, 320.0), Vector2(630.0, 320.0), 900.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(game.get("_score") > score_wood, "второй разрез ломает дерево")

	print("=== ICE / MELTING ===")
	var ice: ObjectBase = game.call("_spawn_object", "ice", Vector2(500.0, 540.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	slice.call("_process_segment", Vector2(420.0, 540.0), Vector2(580.0, 540.0), 1200.0)
	await get_tree().process_frame
	var ice_fragments := 0
	for fragment in get_tree().get_nodes_in_group("fragments"):
		if fragment is Fragment and (fragment as Fragment).melt_after > 0.0:
			ice_fragments += 1
	_check(ice_fragments >= 2, "льдинка даёт тающие осколки")
	await get_tree().create_timer(2.7).timeout
	var remaining_ice := 0
	for fragment in get_tree().get_nodes_in_group("fragments"):
		if fragment is Fragment and (fragment as Fragment).melt_after > 0.0:
			remaining_ice += 1
	_check(remaining_ice < ice_fragments, "ледяные осколки исчезли через 2 секунды")

	print("=== STAR / CONCAVE POLYGON ===")
	var star: ObjectBase = game.call("_spawn_object", "star", Vector2(330.0, 840.0), Vector2.ZERO)
	await get_tree().process_frame
	slice.get("_cut_this_stroke").clear()
	var score_star: int = game.get("_score")
	slice.call("_process_segment", Vector2(250.0, 840.0), Vector2(410.0, 840.0), 1000.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(game.get("_score") >= score_star + 50, "звезда разрезается и даёт бонус")
	_check(get_tree().get_nodes_in_group("fragments").size() >= 4, "у звезды появились осколки")

	print("=== CHAIN REACTION ===")
	var chain_target: ObjectBase = game.call("_spawn_object", "fruit", Vector2(560.0, 720.0), Vector2.ZERO)
	await get_tree().process_frame
	var chain_fragment: Fragment = null
	for fragment in get_tree().get_nodes_in_group("fragments"):
		if fragment is Fragment and not (fragment as Fragment).is_melting():
			chain_fragment = fragment
			break
	var score_chain: int = game.get("_score")
	if chain_fragment != null:
		chain_fragment.linear_velocity = Vector2(700.0, 0.0)
		chain_fragment.impacted.emit(chain_fragment, chain_target, chain_target.global_position)
		await get_tree().process_frame
		await get_tree().process_frame
	_check(chain_fragment != null and game.get("_score") > score_chain, "осколок разрезает другой объект")

	print("=== GRAVITY / DOUBLE TAP ===")
	var old_direction := gravity.direction
	gravity.next_direction()
	await get_tree().process_frame
	_check(gravity.direction != old_direction, "гравитация меняет направление")
	_check(hud.get("_gravity_direction") == gravity.direction, "HUD получает направление гравитации")

	gravity.set_direction(Vector2.DOWN)
	for tap in range(2):
		var tap_press := InputEventScreenTouch.new()
		tap_press.index = 0
		tap_press.pressed = true
		tap_press.position = Vector2(260.0, 640.0)
		slice.call("_unhandled_input", tap_press)
		var tap_release := InputEventScreenTouch.new()
		tap_release.index = 0
		tap_release.pressed = false
		tap_release.position = Vector2(260.0, 640.0)
		slice.call("_unhandled_input", tap_release)
	await get_tree().process_frame
	_check(gravity.direction == Vector2.UP, "двойной тап переворачивает гравитацию")

	print("=== BOMB ===")
	var bomb: ObjectBase = game.call("_spawn_object", "bomb", Vector2(360.0, 760.0), Vector2.ZERO)
	await get_tree().process_frame
	if bomb != null:
		game.call("_on_bomb_hit", bomb)
	await get_tree().process_frame
	_check(game.get("_finished"), "бомба завершает забег")
	_check(hud.get("_overlay").visible, "показан экран поражения")

	print("=== PUZZLE ===")
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	Session.start_puzzle(1)
	var puzzle := preload("res://scenes/Game.tscn").instantiate()
	get_tree().root.add_child(puzzle)
	await get_tree().process_frame
	await get_tree().process_frame
	puzzle.set("_running", false)
	var targets_root: Node2D = puzzle.get_node("Targets")
	_check(targets_root.get_child_count() == 2, "в головоломке две цели")
	var puzzle_fruit: ObjectBase = puzzle.call("_spawn_object", "fruit", Vector2(360.0, 400.0), Vector2.ZERO)
	await get_tree().process_frame
	var pslice: SliceSystem = puzzle.get_node("SliceSystem")
	pslice.call("_attempt_cut", puzzle_fruit, Vector2(360.0, 320.0), Vector2(360.0, 500.0), Vector2.DOWN, 1200.0)
	await get_tree().process_frame
	var p_frags := get_tree().get_nodes_in_group("fragments")
	_check(p_frags.size() >= 2, "в головоломке появились осколки")
	await get_tree().create_timer(4.0).timeout
	var physical_fills := 0
	for target in targets_root.get_children():
		if target.get("is_filled"):
			physical_fills += 1
			print("  физическая цель заполнена: ", target.position)
	_check(physical_fills > 0, "осколки физически долетают до целей (%d)" % physical_fills)
	if not p_frags.is_empty():
		for target in targets_root.get_children():
			target.call("_on_body_entered", p_frags[0])
		await get_tree().process_frame
		_check(puzzle.get("_finished"), "заполнение всех целей завершает головоломку")
		_check(puzzle.get_node("HUDLayer/HUD").get("_overlay").visible, "показан экран результата")

	Engine.time_scale = 1.0
	_check(FileAccess.file_exists("user://gravity_slice.cfg"), "прогресс сохранён через ConfigFile")

	print("=== ENDLESS ===")
	puzzle.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	Session.start_endless()
	var endless := preload("res://scenes/Game.tscn").instantiate()
	get_tree().root.add_child(endless)
	await get_tree().create_timer(2.4).timeout
	_check(endless.get("_mode") == Session.Mode.ENDLESS, "режим бесконечности запущен")
	_check(get_tree().get_nodes_in_group("objects").size() > 0, "бесконечность процедурно спавнит объекты")
	_check(endless.get_node("HUDLayer/HUD").get("_mode_label").text == "БЕСКОНЕЧНОСТЬ", "HUD режима бесконечности")
	endless.queue_free()
	await get_tree().process_frame

	var save_path := ProjectSettings.globalize_path("user://gravity_slice.cfg")
	if FileAccess.file_exists("user://gravity_slice.cfg"):
		DirAccess.remove_absolute(save_path)

	print("=== RESULT: %s (%d failures) ===" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(0 if _failures == 0 else 1)
