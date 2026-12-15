extends Node

var failures := 0


func _ready() -> void:
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if ok:
		print("OK ", text)
	else:
		failures += 1
		push_error("FAIL " + text)


func _run() -> void:
	var data := PuzzleData.all()
	var total := PuzzleData.PUZZLE_COUNT
	_check(data.size() == total, "%d головоломок в PuzzleData" % total)
	var ids := {}
	var names := {}
	for puzzle in data:
		var id := int(puzzle.get("id", 0))
		_check(id >= 1 and id <= total, "id в диапазоне: %d" % id)
		ids[id] = true
		names[String(puzzle.get("name", ""))] = true
		_check(not puzzle.get("objects", []).is_empty(), "есть объекты у #%d" % id)
		_check(not puzzle.get("targets", []).is_empty(), "есть цели у #%d" % id)
		_check(float(puzzle.get("time_limit", 0.0)) > 0.0, "таймер у #%d" % id)
		_check(int(puzzle.get("par", 0)) >= 1, "par у #%d" % id)
		for target in puzzle.get("targets", []):
			_check(int(target.get("need", 1)) >= 1, "need >= 1 у #%d" % id)
			var pos: Vector2 = target.get("pos", Vector2.ZERO)
			var target_radius := float(target.get("radius", 0.0))
			_check(pos.x >= 0.0 and pos.x <= 1.0 and pos.y >= 0.0 and pos.y <= 1.0,
				"цель в границах у #%d" % id)
			_check(target_radius > 0.0 and target_radius < 0.15, "радиус цели у #%d" % id)
		for object_data in puzzle.get("objects", []):
			var pos: Vector2 = object_data.get("pos", Vector2.ZERO)
			_check(pos.x >= 0.0 and pos.x <= 1.0 and pos.y >= 0.0 and pos.y <= 1.0,
				"объект в границах у #%d" % id)
			var typ := String(object_data.get("type", ""))
			_check(typ in ["fruit", "stone", "bomb", "ice", "wood", "star", "glass"],
				"тип объекта у #%d: %s" % [id, typ])
	_check(ids.size() == total, "все id уникальны")
	_check(names.size() == total, "все названия уникальны")
	_check(PuzzleData.THEMES.size() == 16, "16 тем")

	for id in range(1, total + 1):
		Session.start_puzzle(id)
		var game := preload("res://scenes/Game.tscn").instantiate()
		get_tree().root.add_child(game)
		await get_tree().process_frame
		await get_tree().process_frame
		var pm: PuzzleManager = game.get_node("PuzzleManager")
		var cfg := PuzzleData.get_puzzle(id)
		var target_count := game.get_node("Targets").get_child_count()
		var expected_targets := (cfg.get("targets", []) as Array).size()
		var objects := get_tree().get_nodes_in_group("objects").size()
		var expected_objects := (cfg.get("objects", []) as Array).size()
		if target_count != expected_targets or objects != expected_objects:
			failures += 1
			push_error("FAIL #%d targets=%d/%d objects=%d/%d" % [id, target_count, expected_targets, objects, expected_objects])
		else:
			print("OK #%02d %s · целей %d · нужно %d" % [id, cfg.get("name", ""), target_count, pm.total_need])
		game.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	print("RESULT: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)
