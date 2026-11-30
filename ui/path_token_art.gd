class_name PathTokenArt
extends RefCounted
## Renders Path nodes across 4 silhouettes (Origin, Minor, Notable/Bridge, Capstone),
## 5 visual states, procedural vector emblems (when no SVG icon is assigned), additive halos,
## teammate orbital pips, and glowing outer archetype banners.

enum Look { OWNED, AVAILABLE, LOCKED, LOCKED_OUT }

const COLOURS: Array[Color] = [
	Color(0.45, 0.85, 0.5, 1),
	Color(1, 0.85, 0.35, 1),
	Color(0.5, 0.53, 0.58, 1),
	Color(0.88, 0.32, 0.3, 1),
]
const NAMES: Array[String] = ["Owned", "Available", "Locked", "Locked out"]
const SELECTED := Color(0.4, 0.85, 1, 1)
const FACE := Color(0.085, 0.100, 0.135, 1)
const RING_WIDTH: float = 2.6
const RING_POINTS: int = 44

static var _pill_style: StyleBoxFlat = null


static func look(status: PathRules.Status, locked_out: bool) -> Look:
	if locked_out:
		return Look.LOCKED_OUT
	return [Look.OWNED, Look.AVAILABLE, Look.LOCKED][status] as Look


static func is_dim(shown: Look) -> bool:
	return shown == Look.LOCKED or shown == Look.LOCKED_OUT


static func radius_for(path_node: PathNode) -> float:
	if path_node == null:
		return 18.0
	match path_node.kind:
		PathNode.Kind.ORIGIN:
			return 28.0
		PathNode.Kind.NOTABLE, PathNode.Kind.BRIDGE:
			return 23.0
		PathNode.Kind.CAPSTONE:
			return 29.0
	return 18.0


static func draw(
	canvas: Control,
	centre: Vector2,
	radius: float,
	path_node: PathNode,
	shown: Look,
	selected: bool,
	accent: Color = PathPalette.GOLD_BODY,
	alpha_scale: float = 1.0
) -> void:
	var dim: bool = is_dim(shown)
	var ring_col: Color = _ring_colour(shown, accent)
	var fill_col: Color = PathPalette.LOCKED_CORE if dim else Color(FACE.lerp(ring_col, 0.16), 1.0)
	canvas.draw_circle(centre, radius, Color(fill_col, alpha_scale), true, -1.0, true)
	var inner_alpha: float = (0.10 if dim else 0.28) * alpha_scale
	canvas.draw_circle(centre, radius * 0.82, Color(ring_col, inner_alpha), true, -1.0, true)
	var rw: float = maxf(RING_WIDTH * (radius / 22.0), 1.6)
	_draw_rings(canvas, centre, radius, ring_col, rw, alpha_scale, dim, selected)
	_draw_ornament(canvas, centre, radius, path_node, ring_col, alpha_scale, dim)
	_draw_face(
		canvas, centre, radius, path_node, Color(1, 1, 1, (0.52 if dim else 0.96) * alpha_scale)
	)
	if shown == Look.LOCKED_OUT:
		var reach := Vector2(radius, radius) * 0.52
		var flip := Vector2(reach.x, -reach.y)
		var red := Color(PathPalette.EXCLUDED_RED, alpha_scale)
		canvas.draw_line(centre - reach, centre + reach, red, rw, true)
		canvas.draw_line(centre - flip, centre + flip, red, rw, true)


static func _draw_rings(
	canvas: Control,
	centre: Vector2,
	radius: float,
	ring_col: Color,
	rw: float,
	alpha: float,
	dim: bool,
	selected: bool
) -> void:
	var shadow := Color(0.02, 0.03, 0.05, 0.65 * alpha)
	canvas.draw_arc(centre, radius + rw * 0.55, 0.0, TAU, RING_POINTS, shadow, 1.6, true)
	var rim := Color(ring_col, (0.55 if dim else 1.0) * alpha)
	canvas.draw_arc(centre, radius, 0.0, TAU, RING_POINTS, rim, rw, true)
	if not dim:
		var spec := Color(1.0, 0.98, 0.90, 0.22 * alpha)
		canvas.draw_arc(centre, radius * 0.84, 0.0, TAU, RING_POINTS, spec, 1.0, true)
	if selected:
		canvas.draw_arc(
			centre, radius + 5.0, 0.0, TAU, RING_POINTS, Color(SELECTED, alpha), 2.2, true
		)


static func draw_glow_halo(
	glow_canvas: Control,
	centre: Vector2,
	radius: float,
	shown: Look,
	accent: Color,
	pulse_alpha: float,
	highlighted: bool
) -> void:
	var tex: Texture2D = PathPalette.glow_texture()
	if shown == Look.OWNED:
		var sz := Vector2.ONE * (radius * 3.8)
		glow_canvas.draw_texture_rect(
			tex, Rect2(centre - sz * 0.5, sz), false, Color(PathPalette.GOLD_AURA, 0.55)
		)
	elif shown == Look.AVAILABLE:
		var sz := Vector2.ONE * (radius * (3.2 + 0.45 * pulse_alpha))
		glow_canvas.draw_texture_rect(
			tex, Rect2(centre - sz * 0.5, sz), false, Color(accent, 0.35 + 0.25 * pulse_alpha)
		)
		glow_canvas.draw_arc(
			centre,
			radius + 3.0 + pulse_alpha * 2.5,
			0.0,
			TAU,
			36,
			Color(PathPalette.GOLD_HOT, 0.45 * pulse_alpha),
			1.6,
			true
		)
	if highlighted:
		var sz := Vector2.ONE * (radius * 4.2)
		glow_canvas.draw_texture_rect(
			tex, Rect2(centre - sz * 0.5, sz), false, Color(PathPalette.PREVIEW_CYAN, 0.50)
		)


static func draw_team_pips(
	canvas: Control, centre: Vector2, radius: float, names: Array[String]
) -> void:
	if names.is_empty():
		return
	var count: int = mini(names.size(), 4)
	for i in count:
		var angle: float = -PI * 0.25 + float(i) * 0.45
		var at: Vector2 = centre + Vector2.from_angle(angle) * (radius + 4.5)
		canvas.draw_circle(at, 3.6, Color.BLACK, true, -1.0, true)
		canvas.draw_circle(at, 2.6, PathNodeToken.team_colour(names[i]), true, -1.0, true)


static func draw_banner_pill(
	canvas: Control, centre: Vector2, text: String, colour: Color, font_size: int = 12
) -> void:
	if _pill_style == null:
		_pill_style = StyleBoxFlat.new()
		_pill_style.set_border_width_all(1)
		_pill_style.anti_aliasing = true
		_pill_style.anti_aliasing_size = 1.0
		_pill_style.shadow_color = Color(0.01, 0.02, 0.04, 0.42)
		_pill_style.shadow_size = 5
		_pill_style.shadow_offset = Vector2(0.0, 2.0)
	var font: Font = canvas.get_theme_default_font()
	var sz: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pad := Vector2(16.0, 5.0)
	var pill_size: Vector2 = sz + pad * 2.0
	var rect := Rect2(centre - pill_size * 0.5, pill_size)
	_pill_style.set_corner_radius_all(int(ceil(pill_size.y * 0.5)))
	_pill_style.bg_color = Color(0.075, 0.090, 0.120, 0.86).lerp(Color(colour, 0.86), 0.10)
	_pill_style.border_color = Color(colour, 0.52)
	canvas.draw_style_box(_pill_style, rect)
	var pip_dx: float = sz.x * 0.5 + 8.0
	var pip_col := Color(colour, 0.82)
	canvas.draw_circle(Vector2(centre.x - pip_dx, centre.y), 2.0, pip_col, true, -1.0, true)
	canvas.draw_circle(Vector2(centre.x + pip_dx, centre.y), 2.0, pip_col, true, -1.0, true)
	var baseline: float = (
		centre.y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	)
	var label_col: Color = colour.lerp(Color(0.95, 0.96, 1.0, 1.0), 0.45)
	draw_centred(canvas, text, centre.x, baseline + 1.0, font_size, Color(0.02, 0.03, 0.05, 0.72))
	draw_centred(canvas, text, centre.x, baseline, font_size, label_col)


static func draw_centred(
	canvas: Control, text: String, centre_x: float, baseline: float, font_size: int, colour: Color
) -> void:
	var font: Font = canvas.get_theme_default_font()
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	canvas.draw_string(
		font,
		Vector2(centre_x - width / 2.0, baseline),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		colour
	)


static func _ring_colour(shown: Look, accent: Color) -> Color:
	match shown:
		Look.OWNED:
			return PathPalette.GOLD_BODY
		Look.AVAILABLE:
			return accent
		Look.LOCKED_OUT:
			return PathPalette.EXCLUDED_RED
	return PathPalette.LOCKED_RIM.lerp(accent, 0.22)


static func _draw_ornament(
	canvas: Control,
	centre: Vector2,
	radius: float,
	path_node: PathNode,
	col: Color,
	alpha_scale: float,
	dim: bool
) -> void:
	if path_node == null:
		return
	var a: float = (0.35 if dim else 0.85) * alpha_scale
	if path_node.kind == PathNode.Kind.CAPSTONE or path_node.kind == PathNode.Kind.ORIGIN:
		canvas.draw_arc(centre, radius + 3.0, 0.0, TAU, RING_POINTS, Color(col, a * 0.6), 1.2, true)
		for k in 4:
			var tip: Vector2 = centre + Vector2.from_angle(float(k) * PI * 0.5) * (radius + 3.5)
			canvas.draw_circle(tip, 2.2, Color(col, a), true, -1.0, true)
	elif path_node.kind == PathNode.Kind.BRIDGE:
		var pts := PackedVector2Array(
			[
				centre + Vector2(0, -(radius + 3.0)),
				centre + Vector2(radius + 3.0, 0),
				centre + Vector2(0, radius + 3.0),
				centre + Vector2(-(radius + 3.0), 0),
				centre + Vector2(0, -(radius + 3.0)),
			]
		)
		canvas.draw_polyline(pts, Color(col, a * 0.65), 1.4, true)


static func _draw_face(
	canvas: Control, centre: Vector2, radius: float, path_node: PathNode, tint: Color
) -> void:
	if path_node != null and path_node.icon != null:
		var side := Vector2.ONE * radius * 1.15
		canvas.draw_texture_rect(path_node.icon, Rect2(centre - side * 0.5, side), false, tint)
		return
	if (
		path_node != null
		and _draw_procedural_emblem(canvas, centre, radius * 0.52, path_node, tint)
	):
		return
	var font_size: int = maxi(roundi(radius * 0.85), 9)
	var font: Font = canvas.get_theme_default_font()
	var middle: float = (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	var letter: String = path_node.display_name.left(1).to_upper() if path_node != null else "?"
	draw_centred(canvas, letter, centre.x, centre.y + middle, font_size, tint)


static func _draw_procedural_emblem(
	canvas: Control, c: Vector2, r: float, path_node: PathNode, tint: Color
) -> bool:
	var tags: Array[StringName] = path_node.tags
	if path_node.kind == PathNode.Kind.ORIGIN or &"boss" in tags:
		_draw_star(canvas, c, r, tint)
		return true
	if &"health" in tags or &"sustain" in tags or &"defense" in tags or &"vanguard" in tags:
		_draw_shield(canvas, c, r, tint)
		return true
	if &"economy" in tags or &"shop" in tags or &"cores" in tags:
		_draw_diamond(canvas, c, r, tint)
		return true
	if &"mobility" in tags or &"speed" in tags or &"reload" in tags:
		_draw_chevrons(canvas, c, r, tint)
		return true
	if &"shotgun" in tags or &"rifle" in tags or &"pierce" in tags or &"blast" in tags:
		_draw_crosshair(canvas, c, r, tint)
		return true
	return false


static func _draw_star(canvas: Control, c: Vector2, r: float, tint: Color) -> void:
	var star := PackedVector2Array()
	for k in 8:
		var rad: float = r if k % 2 == 0 else r * 0.45
		star.append(c + Vector2.from_angle(float(k) * PI * 0.25 - PI * 0.5) * rad)
	canvas.draw_colored_polygon(star, tint)


static func _draw_shield(canvas: Control, c: Vector2, r: float, tint: Color) -> void:
	var pts := PackedVector2Array(
		[
			c + Vector2(0, -r),
			c + Vector2(r * 0.85, -r * 0.45),
			c + Vector2(r * 0.65, r * 0.45),
			c + Vector2(0, r),
			c + Vector2(-r * 0.65, r * 0.45),
			c + Vector2(-r * 0.85, -r * 0.45),
			c + Vector2(0, -r),
		]
	)
	canvas.draw_polyline(pts, tint, 2.0, true)


static func _draw_diamond(canvas: Control, c: Vector2, r: float, tint: Color) -> void:
	var pts := PackedVector2Array(
		[c + Vector2(0, -r), c + Vector2(r * 0.78, 0), c + Vector2(0, r), c + Vector2(-r * 0.78, 0)]
	)
	canvas.draw_colored_polygon(pts, Color(tint, tint.a * 0.35))
	canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), tint, 2.0, true)


static func _draw_chevrons(canvas: Control, c: Vector2, r: float, tint: Color) -> void:
	var top := PackedVector2Array(
		[c + Vector2(-r * 0.7, r * 0.35), c + Vector2(0, -r * 0.55), c + Vector2(r * 0.7, r * 0.35)]
	)
	canvas.draw_polyline(top, tint, 2.2, true)
	var bot := PackedVector2Array(
		[
			top[0] + Vector2(0, r * 0.45),
			top[1] + Vector2(0, r * 0.45),
			top[2] + Vector2(0, r * 0.45)
		]
	)
	canvas.draw_polyline(bot, tint, 1.6, true)


static func _draw_crosshair(canvas: Control, c: Vector2, r: float, tint: Color) -> void:
	canvas.draw_arc(c, r * 0.65, 0.0, TAU, 24, tint, 1.8, true)
	canvas.draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), tint, 1.6, true)
	canvas.draw_line(c + Vector2(0, -r), c + Vector2(0, r), tint, 1.6, true)
