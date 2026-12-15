class_name ObjectConfig
extends RefCounted
## Конфигурация многостадийных объектов.
##
## textures — имена кадров из objects_sheet для stage 0, 1, 2.
## split_stage — на каком stage объект окончательно распадается.
## behavior:
##   split           — один разрез до распада;
##   stage_split     — сначала стадии, затем распад;
##   one_shot_split  — разрез сразу перебрасывает в split_stage;
##   composite       — распад на фруктовую и каменную сущности;
##   bomb            — не режется.
##
## Данные — это не сцены, а правила. Размер/максимальная глубина осколков
## по-прежнему могут переопределяться в PuzzleData.gd.

const TYPES := {
	"fruit": {
		"max_stage": 1,
		"textures": ["{sprite}", "{sprite}_cut"],
		"slice_speed_threshold": 0.0,
		"split_stage": 1,
		"pieces": 2,
		"piece_melt": -1.0,
		"stage_melt": -1.0,
		"stage_scales": [1.0, 1.0],
		"behavior": "split",
		"particles": "juice",
	},
	"ice": {
		"max_stage": 2,
		"textures": ["ice_cube", "ice_melting", "ice_particles"],
		"slice_speed_threshold": 0.0,
		"split_stage": 2,
		"pieces": 7,
		"piece_melt": 1.5,
		"stage_melt": 3.0,
		"stage_scales": [1.0, 0.86, 1.0],
		"behavior": "stage_split",
		"particles": "ice",
	},
	"wood": {
		"max_stage": 2,
		"textures": ["wood", "wood_cracked", "wood_split"],
		"slice_speed_threshold": 450.0,
		"split_stage": 2,
		"pieces": 3,
		"piece_melt": -1.0,
		"stage_melt": -1.0,
		"stage_scales": [1.0, 0.96, 1.0],
		"behavior": "stage_split",
		"particles": "wood",
	},
	"stone": {
		"max_stage": 2,
		"textures": ["{sprite}", "{sprite}_cracked", "{sprite}_shattered"],
		"slice_speed_threshold": 1350.0,
		"split_stage": 2,
		"pieces": 4,
		"piece_melt": -1.0,
		"stage_melt": -1.0,
		"stage_scales": [1.0, 0.94, 1.0],
		"behavior": "stage_split",
		"particles": "dust",
	},
	"glass": {
		"max_stage": 2,
		"textures": ["glass_cracked", "glass_cracked", "glass_shard"],
		"slice_speed_threshold": 0.0,
		"split_stage": 2,
		"pieces": 6,
		"piece_melt": 2.0,
		"stage_melt": -1.0,
		"stage_scales": [1.0, 0.9, 1.0],
		"behavior": "one_shot_split",
		"particles": "glass",
	},
	"star": {
		"max_stage": 1,
		"textures": ["star", "star_burst"],
		"slice_speed_threshold": 0.0,
		"split_stage": 1,
		"pieces": 2,
		"piece_melt": -1.0,
		"stage_melt": -1.0,
		"stage_scales": [1.0, 1.0],
		"behavior": "split",
		"particles": "confetti",
	},
	"composite": {
		"max_stage": 1,
		"textures": ["composite", "composite_cracked"],
		"slice_speed_threshold": 900.0,
		"split_stage": 1,
		"pieces": 2,
		"piece_melt": -1.0,
		"stage_melt": -1.0,
		"stage_scales": [1.0, 1.0],
		"behavior": "composite",
		"particles": "juice",
	},
	"frozen_fruit": {
		"max_stage": 2,
		"textures": ["frozen_apple", "apple", "apple_cut"],
		"slice_speed_threshold": 0.0,
		"split_stage": 2,
		"pieces": 2,
		"piece_melt": -1.0,
		"stage_melt": -1.0,
		"stage_scales": [1.0, 1.0, 1.0],
		"behavior": "stage_split",
		"particles": "ice",
	},
	"bomb": {
		"max_stage": 1,
		"textures": ["bomb_red", "bomb_explode"],
		"slice_speed_threshold": 0.0,
		"split_stage": 1,
		"pieces": 0,
		"piece_melt": -1.0,
		"stage_melt": -1.0,
		"stage_scales": [1.0, 1.0],
		"behavior": "bomb",
		"particles": "smoke",
	},
}


static func get_config(type_name: String, sprite_name: String) -> Dictionary:
	var source: Dictionary = TYPES.get(type_name, TYPES["fruit"])
	var config := source.duplicate(true)
	var resolved: Array[String] = []
	for texture_name in config.get("textures", []):
		resolved.append(String(texture_name).replace("{sprite}", sprite_name))
	config["textures"] = resolved
	config["type_name"] = type_name
	return config


static func type_for_kind(kind: int) -> String:
	match kind:
		0:
			return "fruit"
		1:
			return "stone"
		2:
			return "bomb"
		3:
			return "ice"
		4:
			return "wood"
		5:
			return "star"
		6:
			return "glass"
	return "fruit"
