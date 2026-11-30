class_name FosterLook
extends Node2D
## Procedural "stage light on concrete" renderer for The Foster:
## grounded contact shadow, warm amber floor-bounce light, patched apron body, ladle arms,
## 7 glowing sacs that empty across Acts (7 -> 5 -> 3 -> 1) and recoil on hit, plus gold
## Vulnerable rim-flash.

const APRON_COLOR := Color("#6E5846")
const OUTLINE_COLOR := Color("#161214")
const SAC_AMBER := Color("#F4A63B")
const SAC_EMPTY := Color("#2B2320")
const SAC_COUNTS_BY_ACT: Array[int] = [7, 5, 3, 1]

var act_index: int = 0
var vulnerable: bool = false
var _hit_recoil: Vector2 = Vector2.ZERO
var _hit_flash: float = 0.0
var _wobble_time: float = 0.0


static func filled_sacs_for_act(act: int) -> int:
	return SAC_COUNTS_BY_ACT[clampi(act, 0, SAC_COUNTS_BY_ACT.size() - 1)]


func pulse_hit(incoming_dir: Vector2) -> void:
	var dir: Vector2 = (
		incoming_dir.normalized() if incoming_dir.length_squared() > 0.01 else Vector2.RIGHT
	)
	_hit_recoil = dir * 6.0
	_hit_flash = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	_wobble_time += delta * 6.0
	var dirty: bool = false
	if _hit_recoil.length_squared() > 0.01:
		_hit_recoil = _hit_recoil.lerp(Vector2.ZERO, clampf(delta * 14.0, 0.0, 1.0))
		dirty = true
	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta * 7.0, 0.0)
		dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	var offset: Vector2 = _hit_recoil
	# Grounded contact shadow + warm amber floor-bounce light
	draw_circle(Vector2(0, 10), 46.0, Color(0.0, 0.0, 0.0, 0.36))
	draw_circle(offset, 54.0, Color(SAC_AMBER.r, SAC_AMBER.g, SAC_AMBER.b, 0.14))
	# Wide hunched patched apron silhouette + thick outline
	var body_col: Color = APRON_COLOR.lerp(Color.WHITE, _hit_flash * 0.45)
	draw_circle(offset, 38.0, OUTLINE_COLOR)
	draw_circle(offset, 34.0, body_col)
	# Ladle arms
	draw_line(offset + Vector2(-28, -10), offset + Vector2(-46, 14), OUTLINE_COLOR, 7.0)
	draw_line(offset + Vector2(28, -10), offset + Vector2(46, 14), OUTLINE_COLOR, 7.0)
	# 7 glowing sacs that empty across acts
	var filled: int = filled_sacs_for_act(act_index)
	for i in 7:
		var ang: float = -PI * 0.85 + PI * 0.70 * (float(i) / 6.0)
		var wobble: float = sin(_wobble_time + float(i)) * (2.5 * _hit_flash)
		var pos: Vector2 = offset + Vector2.from_angle(ang) * (24.0 + wobble)
		draw_circle(pos, 7.0, OUTLINE_COLOR)
		draw_circle(pos, 5.2, SAC_AMBER if i < filled else SAC_EMPTY)
	if vulnerable:
		draw_arc(offset, 42.0, 0.0, TAU, 36, FxPalette.VULNERABLE_GOLD, 3.5, true)
