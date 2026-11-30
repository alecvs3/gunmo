class_name PathPalette
extends RefCounted
## Visual palette tokens, cached additive radial glow texture, and glass-slate UI style helpers
## harmonized with HudMenu's tactical slate and gold frame.

const GOLD_HOT := Color(1.0, 0.95, 0.70, 1.0)
const GOLD_BODY := Color(1.0, 0.83, 0.32, 1.0)
const GOLD_AURA := Color(1.0, 0.61, 0.14, 1.0)
const PREVIEW_CYAN := Color(0.48, 0.92, 1.0, 1.0)
const LOCKED_CORE := Color(0.068, 0.078, 0.105, 1.0)
const LOCKED_RIM := Color(0.28, 0.32, 0.40, 1.0)
const LOCKED_EDGE := Color(0.30, 0.35, 0.44, 0.46)
const FRONTIER_EDGE := Color(0.86, 0.74, 0.40, 0.62)
const EXCLUDED_RED := Color(0.88, 0.32, 0.30, 1.0)
const GLASS_BG := Color(0.075, 0.088, 0.115, 0.90)
const GLASS_BG_HOVER := Color(0.115, 0.135, 0.175, 0.94)
const GLASS_BORDER := Color(1.0, 0.85, 0.35, 0.34)
const GLASS_BORDER_FOCUS := Color(1.0, 0.85, 0.35, 0.72)

const FAMILY_COLOURS: Dictionary = {
	&"ordnance": Color(0.92, 0.38, 0.34, 1.0),
	&"precision": Color(0.30, 0.82, 0.88, 1.0),
	&"vanguard": Color(0.32, 0.82, 0.54, 1.0),
	&"tactician": Color(0.64, 0.50, 0.96, 1.0),
}

static var _glow_tex: GradientTexture2D = null


static func family_colour(family: StringName) -> Color:
	return FAMILY_COLOURS.get(family, GOLD_BODY) as Color


static func node_accent(tree: PathTree, path_node: PathNode) -> Color:
	if path_node == null:
		return GOLD_BODY
	if tree != null and not path_node.cluster.is_empty():
		for cl in tree.clusters:
			if cl != null and cl.id == path_node.cluster:
				return cl.color
	if not path_node.family.is_empty():
		return family_colour(path_node.family)
	return GOLD_BODY


static func glow_texture() -> GradientTexture2D:
	if _glow_tex != null:
		return _glow_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.32), Color(1, 1, 1, 0.0)])
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = grad
	_glow_tex = tex
	return _glow_tex


static func glass_box(
	border: Color = GLASS_BORDER, width: int = 1, radius: int = 6
) -> StyleBoxFlat:
	return glass_control(GLASS_BG, border, width, radius, 10.0, 8.0)


static func glass_control(
	fill: Color = GLASS_BG,
	border: Color = GLASS_BORDER,
	width: int = 1,
	radius: int = 6,
	pad_x: float = 10.0,
	pad_y: float = 4.0
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box


static func style_search(edit: LineEdit) -> void:
	edit.add_theme_stylebox_override(
		"normal", glass_control(Color(0.055, 0.065, 0.088, 0.90), Color(GOLD_BODY, 0.28))
	)
	edit.add_theme_stylebox_override(
		"focus", glass_control(Color(0.072, 0.086, 0.116, 0.96), GLASS_BORDER_FOCUS)
	)
	edit.add_theme_color_override("font_color", Color(0.94, 0.95, 0.98, 1.0))
	edit.add_theme_color_override("font_placeholder_color", Color(0.54, 0.58, 0.66, 0.85))
	edit.add_theme_color_override("caret_color", GOLD_BODY)


static func style_button(btn: Button, accent: Color = GOLD_BODY) -> void:
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_stylebox_override(
		"normal", glass_control(Color(0.090, 0.105, 0.140, 0.86), Color(accent, 0.34))
	)
	btn.add_theme_stylebox_override("hover", glass_control(GLASS_BG_HOVER, Color(accent, 0.72)))
	btn.add_theme_stylebox_override("pressed", glass_control(Color(accent, 0.24), accent))
	btn.add_theme_stylebox_override(
		"disabled", glass_control(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.12))
	)
	btn.add_theme_color_override("font_color", Color(0.90, 0.92, 0.96, 1.0))
	btn.add_theme_color_override("font_hover_color", accent)
