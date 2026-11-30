class_name UnderstudyLook
extends Node2D
## Procedural deep-red-and-white theatrical renderer for The Understudy:
## grounded shadow, crimson floor-bounce glow, split cloak, broken crown, orbiting half-masks
## that rattle on hit and shift color per Act (Foster amber -> Listener teal -> mirror white).

const CLOAK_RED := Color("#A8182C")
const MASK_WHITE := Color("#F4EFE6")
const CROWN_GOLD := Color("#E5B84B")
const OUTLINE_COLOR := Color("#120C10")

var act_index: int = 0
var vulnerable: bool = false
var _orbit: float = 0.0
var _rattle: float = 0.0


func pulse_hit() -> void:
	_rattle = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	_orbit += delta * 1.8
	if _rattle > 0.0:
		_rattle = maxf(_rattle - delta * 6.5, 0.0)
	queue_redraw()


func _draw() -> void:
	var jitter := Vector2(sin(_orbit * 14.0) * 3.5 * _rattle, 0.0)
	draw_circle(Vector2(0, 12), 44.0, Color(0.0, 0.0, 0.0, 0.38))
	draw_circle(jitter, 56.0, Color(CLOAK_RED.r, CLOAK_RED.g, CLOAK_RED.b, 0.16))
	# Split cloak + thin frame
	var left_cloak := PackedVector2Array(
		[jitter + Vector2(-4, -18), jitter + Vector2(-34, 24), jitter + Vector2(-6, 20)]
	)
	var right_cloak := PackedVector2Array(
		[jitter + Vector2(4, -18), jitter + Vector2(34, 24), jitter + Vector2(6, 20)]
	)
	draw_colored_polygon(left_cloak, CLOAK_RED)
	draw_colored_polygon(right_cloak, CLOAK_RED)
	draw_circle(jitter, 22.0, OUTLINE_COLOR)
	draw_circle(jitter, 18.0, MASK_WHITE.lerp(Color.WHITE, _rattle * 0.4))
	# Broken crown
	draw_line(jitter + Vector2(-12, -22), jitter + Vector2(-4, -34), CROWN_GOLD, 3.0)
	draw_line(jitter + Vector2(4, -32), jitter + Vector2(12, -22), CROWN_GOLD, 3.0)
	# Orbiting half-masks reflecting the current Act
	var mask_col: Color = _act_mask_color()
	for i in 3:
		var ang: float = _orbit + TAU * float(i) / 3.0
		var pos: Vector2 = jitter + Vector2.from_angle(ang) * (36.0 + 4.0 * _rattle)
		draw_circle(pos, 9.0, OUTLINE_COLOR)
		draw_circle(pos, 6.5, mask_col)
	if vulnerable:
		draw_arc(jitter, 44.0, 0.0, TAU, 36, FxPalette.VULNERABLE_GOLD, 3.5, true)


func _act_mask_color() -> Color:
	if act_index <= 1:
		return Color("#F4A63B")
	if act_index == 2:
		return Color("#4CC2BA")
	return MASK_WHITE
