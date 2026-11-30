class_name ShieldFx
extends Node2D
## Procedural hexagonal glass dome (#D8ECF0) assembling over 1.2 s, cracking at 75/50/25%,
## pulsing on hit, and bursting into radial shards + Vulnerable gold ring on break.

const SHARD_COUNT: int = 24
const SHATTER_DURATION: float = 0.65

var radius: float = 68.0
var _active: bool = false
var _hp_ratio: float = 1.0
var _assemble: float = 0.0
var _hit_flash: float = 0.0
var _shatter_age: float = -1.0


func open_shield(shield_radius: float = 68.0) -> void:
	radius = shield_radius
	_active = true
	_hp_ratio = 1.0
	_assemble = 0.0
	_shatter_age = -1.0
	queue_redraw()


func update_ratio(ratio: float) -> void:
	if ratio < _hp_ratio:
		_hit_flash = 1.0
	_hp_ratio = clampf(ratio, 0.0, 1.0)
	if _hp_ratio <= 0.0 and _active:
		shatter()
	queue_redraw()


func shatter() -> void:
	_active = false
	_shatter_age = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	var dirty: bool = false
	if _active:
		_assemble = minf(_assemble + delta / ShieldRules.ASSEMBLE_SECONDS, 1.0)
		if _hit_flash > 0.0:
			_hit_flash = maxf(_hit_flash - delta * 5.0, 0.0)
		dirty = true
	if _shatter_age >= 0.0:
		_shatter_age += delta
		if _shatter_age >= SHATTER_DURATION:
			_shatter_age = -1.0
		dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	if _active:
		_draw_dome()
	if _shatter_age >= 0.0:
		_draw_shatter()


func _draw_dome() -> void:
	var r: float = radius * (0.4 + 0.6 * _assemble)
	var fill := Color(FxPalette.SHIELD_GLASS, 0.20 + 0.25 * _hit_flash)
	var rim := FxPalette.SHIELD_GLASS.lerp(Color.WHITE, _hit_flash)
	var pts := PackedVector2Array()
	for i in 7:
		pts.append(Vector2.from_angle(TAU * float(i) / 6.0) * r)
	draw_colored_polygon(pts.slice(0, 6), fill)
	draw_polyline(pts, rim, 3.5, true)
	var cracks: int = 0
	if _hp_ratio <= 0.75:
		cracks += 2
	if _hp_ratio <= 0.50:
		cracks += 3
	if _hp_ratio <= 0.25:
		cracks += 4
	for c in cracks:
		var ang: float = TAU * float(c) / maxf(float(cracks), 1.0) + 0.3
		draw_line(Vector2.ZERO, Vector2.from_angle(ang) * (r * 0.85), Color.WHITE, 1.8)


func _draw_shatter() -> void:
	var t: float = clampf(_shatter_age / SHATTER_DURATION, 0.0, 1.0)
	var fade: float = 1.0 - t
	draw_arc(
		Vector2.ZERO,
		radius * (1.0 + t * 1.4),
		0.0,
		TAU,
		36,
		Color(FxPalette.VULNERABLE_GOLD, fade),
		4.0
	)
	for i in SHARD_COUNT:
		var ang: float = TAU * float(i) / float(SHARD_COUNT)
		var dist: float = radius * (0.7 + t * 1.8)
		var p: Vector2 = Vector2.from_angle(ang) * dist
		draw_circle(p, 3.5 * fade, Color(FxPalette.SHIELD_GLASS, fade))
