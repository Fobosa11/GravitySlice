extends Node
## Autoload: кэш нарезанных текстур.
## Имена и структура листов задаются AtlasProcessor.

const UI_DIR := "res://assets/sliced/ui/"
const OBJECTS_DIR := "res://assets/sliced/objects/"
const SHEET_UI := "ui"
const SHEET_OBJECTS := "objects"
const SOURCE_UI := "res://assets/ui_sheet.png"
const SOURCE_OBJECTS := "res://assets/objects_sheet.png"

var _paths: Dictionary = {}
var _textures: Dictionary = {}
var _atlases: Dictionary = {}


func _ready() -> void:
	_build_index(UI_DIR, AtlasProcessor.ui_names(), SHEET_UI)
	_build_index(OBJECTS_DIR, AtlasProcessor.objects_names(), SHEET_OBJECTS)


func _build_index(directory: String, names: Array, sheet: String) -> void:
	var index := {}
	for i in range(names.size()):
		index[String(names[i])] = directory.path_join(String(names[i]) + ".png")
	_paths[sheet] = index


## Загрузить и закэшировать нарезанную текстуру. null — ассет ещё не нарезан.
func get_tex(sheet: String, name: String) -> Texture2D:
	var key := sheet + ":" + name
	if _textures.has(key):
		return _textures[key]
	var path := String(_paths.get(sheet, {}).get(name, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var texture := load(path) as Texture2D
	if texture != null:
		_textures[key] = texture
	return texture


## AtlasTexture напрямую из исходного листа — резервный путь без нарезки.
func get_atlas(sheet: String, name: String) -> AtlasTexture:
	var key := sheet + ":" + name
	if _atlases.has(key):
		return _atlases[key]
	var names: Array = AtlasProcessor.ui_names() if sheet == SHEET_UI else AtlasProcessor.objects_names()
	var index := names.find(name)
	if index < 0:
		return null
	var source_path := SOURCE_UI if sheet == SHEET_UI else SOURCE_OBJECTS
	if not ResourceLoader.exists(source_path):
		return null
	var source := load(source_path) as Texture2D
	if source == null:
		return null
	var col := index % 8
	var row := index / 8
	var atlas := AtlasTexture.new()
	atlas.atlas = source
	# 2 px по периметру — те же границы, что и у физической нарезки.
	atlas.region = Rect2(col * 128 + 2, row * 128 + 2, 124, 124)
	_atlases[key] = atlas
	return atlas


func get_asset_path(sheet: String, name: String) -> String:
	return String(_paths.get(sheet, {}).get(name, ""))


func has_asset(sheet: String, name: String) -> bool:
	var path := get_asset_path(sheet, name)
	return path != "" and ResourceLoader.exists(path)


func clear_cache() -> void:
	_textures.clear()
	_atlases.clear()
