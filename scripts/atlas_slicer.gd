@tool
extends EditorScript
## EditorScript: нарезает res://assets/ui_sheet.png и objects_sheet.png.
## Запуск: открыть скрипт в редакторе Godot и нажать File > Run.
##
## Вся тяжёлая работа — в AtlasProcessor, чтобы тот же код можно было
## проверить из обычной сцены или CI без запуска редактора.

func _run() -> void:
	var report := AtlasProcessor.slice_all()
	print("=== Atlas Slicer ===")
	print("Сохранено файлов: ", report.get("saved", 0))
	print("Очищено пикселей: ", report.get("cleared_pixels", 0))
	var skipped: Array = report.get("skipped", [])
	if not skipped.is_empty():
		print("Пропущено: ", skipped)
	print("Готово. Переимпортируй assets/sliced в редакторе.")
