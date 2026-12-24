# Where the interface gets its pictures: vector flags and icons (tools/make_svg_art.py)
# and card portraits rendered from the 3D models (tools/dev/bake_portraits.gd). Each
# falls back to the older art when a file is missing.
extends RefCounted
class_name Art

static func _first(paths: Array) -> Texture2D:
	for p in paths:
		if ResourceLoader.exists(p):
			return load(p) as Texture2D
	return null

static func flag(nation: String) -> Texture2D:
	return _first(["res://Assets/Players/%s/flag_hd.svg" % nation, "res://Assets/Players/%s/flag.png" % nation])

static func portrait_path(card_name: String, nation: String = "") -> String:
	var own := "res://Assets/Portraits/%s/%s.webp" % [card_name, nation]
	return own if nation != "" and ResourceLoader.exists(own) else "res://Assets/Portraits/%s/State Troops.webp" % card_name

static func portrait(card_name: String, nation: String = "") -> Texture2D:
	return _first([portrait_path(card_name, nation)])

# A card's picture as a control of `size` (the 3D portrait, else the old sprite).
static func card(card_name: String, size: Vector2, nation: String = "") -> Control:
	var tex := portrait(card_name, nation)
	if tex == null:
		return Card.create_sprite_for(card_name, size, nation)
	return picture(tex, size)

static func modifier(mod_name: String, size: Vector2) -> Control:
	var tex := _first(["res://Assets/UI/modifiers/%s.svg" % mod_name])
	if tex == null:
		return Modifier.create_sprite_for(mod_name, size)
	return picture(tex, size)

static func picture(tex: Texture2D, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE # (first: it frees the size from the texture's)
	t.custom_minimum_size = size
	t.size = size
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
