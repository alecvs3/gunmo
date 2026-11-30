class_name ListenerLook
extends Node2D
## Procedural bone-and-teal renderer for The Listener: grounded shadow, teal floor-bounce light,
## tall faceless frame, two enormous V-shaped cone ears, swinging bell mouth (freezes during
## Pull inhale and vibrates on hit), and Vulnerable gold rim.

const BONE_COLOR := Color("#E5E0D4")
const TEAL_COLOR := Color("#4CC2BA")
const OUTLINE_COLOR := Color("#12171B")

var inhaling: bool = false
var vulnerable: bool = false
var _bell_phase: float = 0.0
var _hit_vibe: float = 0.0


func pulse_hit() -> void:
	_hit_vibe = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	if not inhaling:
		_bell_phase += delta * 3.5
	if _hit_vibe > 0.0:
		_hit_vibe = maxf(_hit_vibe - delta * 6.0, 0.0)
	queue_redraw()


func _draw() -> void:
	var vibe: float = sin(_bell_phase * 9.0) * (4.0 * _hit_vibe)
	var center := Vector2(vibe, 0.0)
	draw_circle(Vector2(0, 12), 42.0, Color(0.0, 0.0, 0.0, 0.36))
	draw_circle(center, 52.0, Color(TEAL_COLOR.r, TEAL_COLOR.g, TEAL_COLOR.b, 0.14))
	# Two enormous V-shaped cone ears
	var left_ear := PackedVector2Array(
		[center + Vector2(-8, -8), center + Vector2(-48, -36), center + Vector2(-24, -46)]
	)
	var right_ear := PackedVector2Array(
		[center + Vector2(8, -8), center + Vector2(48, -36), center + Vector2(24, -46)]
	)
	draw_colored_polygon(left_ear, TEAL_COLOR)
	draw_colored_polygon(right_ear, TEAL_COLOR)
	# Faceless bone body
	draw_circle(center, 30.0, OUTLINE_COLOR)
	draw_circle(center, 26.0, BONE_COLOR.lerp(Color.WHITE, _hit_vibe * 0.4))
	# Swinging bell mouth (freezes dead still on Pull inhale!)
	var swing: float = 0.0 if inhaling else sin(_bell_phase) * 7.0
	var bell_pos: Vector2 = center + Vector2(swing, 12.0)
	draw_circle(bell_pos, 11.0, OUTLINE_COLOR)
	draw_circle(bell_pos, 8.0, TEAL_COLOR)
	if vulnerable:
		draw_arc(center, 40.0, 0.0, TAU, 36, FxPalette.VULNERABLE_GOLD, 3.5, true)
