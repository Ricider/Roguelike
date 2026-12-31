# HudTheme: the look of the map screen's HUD (flat dark panels, thin bronze edges, gold
# accents), its colours and its line icons (Assets/UI/hud). The map screen sets it as its
# theme, so every panel on it (shop, report, briefings, hover cards) follows. It covers the
# same type variations as the project's pixel theme (PrimaryButton, SelectedButton,
# DangerButton, GoldPanel, TitleLabel).
extends RefCounted
class_name HudTheme

const GOLD := Color(0.96, 0.8, 0.44)
const TEXT := Color(0.91, 0.92, 0.94)
const DIM := Color(0.64, 0.68, 0.75)
const GOOD := Color(0.5, 0.88, 0.52)
const BAD := Color(1.0, 0.47, 0.42)
const INK := Color(0.055, 0.07, 0.095)
const PANEL := Color(0.062, 0.078, 0.105, 0.94)
const EDGE := Color(0.62, 0.52, 0.32, 0.55)
const LINE := Color(0.4, 0.46, 0.55, 0.35)

static var _theme: Theme = null

static func icon(icon_name: String) -> Texture2D:
	return load("res://Assets/UI/hud/%s.svg" % icon_name) as Texture2D

static func bold() -> Font:
	return load("res://Assets/Fonts/AtkinsonHyperlegible-Bold.ttf") as Font

# A flat box: background, edge colour and width, corner radius, content margins (x, y).
static func box(bg: Color, edge: Color, width: int = 1, radius: int = 4, pad := Vector2(12, 8)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	return sb

static func panel_box(pad := Vector2(14, 12)) -> StyleBoxFlat:
	var sb := box(PANEL, EDGE, 1, 5, pad)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	return sb

static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme

static func _button(t: Theme, type: String, bg: Color, edge: Color, fg: Color) -> void:
	var pad := Vector2(14, 7)
	t.set_stylebox("normal", type, box(bg, edge, 1, 4, pad))
	t.set_stylebox("hover", type, box(bg.lightened(0.1), GOLD, 1, 4, pad))
	t.set_stylebox("pressed", type, box(bg.darkened(0.25), GOLD, 1, 4, pad))
	t.set_stylebox("hover_pressed", type, box(bg.darkened(0.15), GOLD, 1, 4, pad))
	t.set_stylebox("disabled", type, box(Color(bg.darkened(0.35), bg.a * 0.7), Color(edge, edge.a * 0.4), 1, 4, pad))
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	for st in ["font_color", "font_focus_color", "icon_normal_color", "icon_focus_color"]:
		t.set_color(st, type, fg)
	for st in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(st, type, fg.lightened(0.3) if fg.get_luminance() > 0.4 else fg)
	for st in ["font_disabled_color", "icon_disabled_color"]:
		t.set_color(st, type, Color(0.55, 0.58, 0.63, 0.7))
	t.set_color("font_outline_color", type, Color(0, 0, 0, 0))
	t.set_constant("outline_size", type, 0)

static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = load("res://Assets/Fonts/AtkinsonHyperlegible-Regular.ttf") as Font
	t.default_font_size = 16
	for v in ["PrimaryButton", "SelectedButton", "DangerButton"]:
		t.set_type_variation(v, "Button")
	t.set_type_variation("GoldPanel", "PanelContainer")
	t.set_type_variation("TitleLabel", "Label")
	_button(t, "Button", Color(0.135, 0.165, 0.215, 0.96), Color(0.4, 0.46, 0.55, 0.5), TEXT)
	_button(t, "PrimaryButton", Color(0.86, 0.65, 0.25), Color(1.0, 0.86, 0.52), Color(0.12, 0.08, 0.02))
	_button(t, "SelectedButton", Color(0.27, 0.225, 0.125, 0.97), GOLD, GOLD)
	_button(t, "DangerButton", Color(0.42, 0.12, 0.11, 0.97), Color(0.85, 0.35, 0.3), TEXT)
	t.set_font("font", "PrimaryButton", bold())
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	t.set_stylebox("panel", "GoldPanel", panel_box(Vector2(20, 16)))
	t.set_stylebox("panel", "TooltipPanel", panel_box(Vector2(10, 8)))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_color("font_color", "Label", TEXT)
	t.set_constant("outline_size", "Label", 0)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_constant("outline_size", "RichTextLabel", 0)
	var title := FontVariation.new()
	title.base_font = bold()
	title.spacing_glyph = 1
	t.set_font("font", "TitleLabel", title)
	t.set_constant("outline_size", "TitleLabel", 0)
	t.set_constant("shadow_offset_x", "TitleLabel", 0)
	t.set_constant("shadow_offset_y", "TitleLabel", 0)
	t.set_color("font_shadow_color", "TitleLabel", Color(0, 0, 0, 0))
	for bar in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, box(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 0, 3, Vector2(3, 3)))
		t.set_stylebox("grabber", bar, box(Color(0.62, 0.52, 0.32, 0.6), Color(0, 0, 0, 0), 0, 3, Vector2(3, 3)))
		t.set_stylebox("grabber_highlight", bar, box(Color(0.8, 0.67, 0.4, 0.8), Color(0, 0, 0, 0), 0, 3, Vector2(3, 3)))
		t.set_stylebox("grabber_pressed", bar, box(GOLD, Color(0, 0, 0, 0), 0, 3, Vector2(3, 3)))
	return t
