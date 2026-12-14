class_name UIStyle
extends RefCounted
## Общие помощники для UI на нарезанных атласах.
## Если текстуры ещё не нарезаны, методы возвращают null — вызывающий код
## использует процедурный стиль.

static func texture_style(
	sheet: String,
	texture_name: String,
	tint: Color = Color.WHITE,
	content_margin: float = 16.0,
	texture_margin: float = 26.0
) -> StyleBoxTexture:
	var texture := AssetLibrary.get_tex(sheet, texture_name)
	if texture == null:
		return null
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.modulate_color = tint
	style.texture_margin_left = texture_margin
	style.texture_margin_right = texture_margin
	style.texture_margin_top = texture_margin
	style.texture_margin_bottom = texture_margin
	style.content_margin_left = content_margin
	style.content_margin_right = content_margin
	style.content_margin_top = content_margin * 0.45
	style.content_margin_bottom = content_margin * 0.45
	return style


static func panel_style(texture_name: String, tint: Color, margin: float = 22.0) -> StyleBoxTexture:
	var style := texture_style("ui", texture_name, tint, margin, 28.0)
	if style == null:
		return null
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style


static func apply_icon(button: Button, icon_name: String, max_width: int = 24) -> void:
	var texture := AssetLibrary.get_tex("ui", icon_name)
	if texture == null:
		return
	button.icon = texture
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", max_width)


static func apply_button_textures(button: Button, color: Color, rarity_pressed: bool = true) -> bool:
	var normal := texture_style("ui", "btn_rounded", Color(color, 0.85), 18.0, 25.0)
	if normal == null:
		return false
	var hover := texture_style("ui", "btn_rounded_pressed" if rarity_pressed else "btn_rounded", Color(color.lightened(0.1), 1.0), 18.0, 25.0)
	var pressed := texture_style("ui", "btn_rounded_pressed", Color(color.lightened(0.2), 1.0), 18.0, 25.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return true
