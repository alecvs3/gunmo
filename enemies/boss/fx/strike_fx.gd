class_name StrikeFx
extends Node2D
## Strike visual presenter: drives DangerOverlay ring (radius + 8 px), 1.6 s silence window,
## 3-pass additive midpoint lightning at 2.0 s (respecting reduced_flash), rising embers,
## and 9 s glowing floor scorch.

const BOLT_DURATION: float = 0.85
const SCORCH_DURATION: float = 9.0
const ZONE_ID: StringName = &"boss_strike"

var danger_overlay: DangerOverlay
var boss_audio: BossAudio

var _active: bool = false
var _origin: Vector2 = Vector2.ZERO
var _radius: float = 240.0
var _elapsed: float = 0.0
var _silence_triggered: bool = false
var _bolt_triggered: bool = false
var _bolt_age: float = 0.0
var _scorch_age: float = -1.0
var _scorch_pos: Vector2 = Vector2.ZERO
var _scorch_radius: float = 0.0
var _bolts: Array[PackedVector2Array] = []
var _seed: int = 1


func start_strike(origin: Vector2, radius: float, seed_value: int) -> void:
	_active = true
	_origin = origin
	_radius = radius
	_elapsed = 0.0
	_silence_triggered = false
	_bolt_triggered = false
	_bolt_age = 0.0
	_bolts.clear()
	_seed = seed_value
	queue_redraw()


func cancel() -> void:
	_active = false
	if danger_overlay != null:
		danger_overlay.clear_zone(ZONE_ID)
	if boss_audio != null and boss_audio.is_silence_active():
		boss_audio.restore_buses()
	queue_redraw()


func _process(delta: float) -> void:
	var dirty: bool = false
	if _scorch_age >= 0.0:
		_scorch_age += delta
		if _scorch_age >= SCORCH_DURATION:
			_scorch_age = -1.0
		dirty = true
	if _active:
		dirty = true
		_step_active(delta)
	if dirty:
		queue_redraw()


func _step_active(delta: float) -> void:
	_elapsed += delta
	if _elapsed < StrikeRules.WARNING_SECONDS:
		_update_warning()
		return
	if not _bolt_triggered:
		_fire_bolt()
	_bolt_age += delta
	if _bolt_age >= BOLT_DURATION:
		_active = false
		_bolts.clear()


func _update_warning() -> void:
	if danger_overlay != null:
		(
			danger_overlay
			. set_zone(
				ZONE_ID,
				{
					"kind": DangerOverlay.ShapeKind.STRIKE,
					"origin": _origin,
					"radius": _radius + StrikeRules.RING_VISUAL_MARGIN,
					"progress": clampf(_elapsed / StrikeRules.WARNING_SECONDS, 0.0, 1.0),
				}
			)
		)
	if not _silence_triggered and _elapsed >= StrikeRules.SILENCE_START:
		_silence_triggered = true
		if boss_audio != null:
			boss_audio.start_strike_silence()


func _fire_bolt() -> void:
	_bolt_triggered = true
	if danger_overlay != null:
		danger_overlay.clear_zone(ZONE_ID)
	if boss_audio != null:
		boss_audio.restore_buses()
	_scorch_age = 0.0
	_scorch_pos = _origin
	_scorch_radius = _radius
	_bolts = BoltGeometry.generate(_origin + Vector2(0, -260), _origin, _seed)
	for i in 4:
		var tip: Vector2 = _origin + Vector2.from_angle(TAU * float(i) / 4.0) * (_radius * 0.72)
		_bolts.append_array(BoltGeometry.generate(_origin, tip, _seed + i * 31 + 7))


func _draw() -> void:
	if _scorch_age >= 0.0:
		var alpha: float = clampf(1.0 - _scorch_age / SCORCH_DURATION, 0.0, 1.0) * 0.35
		draw_circle(_scorch_pos, _scorch_radius * 0.92, Color(0.05, 0.14, 0.24, alpha))
	if _bolt_triggered and not _bolts.is_empty():
		var fade: float = clampf(1.0 - _bolt_age / BOLT_DURATION, 0.0, 1.0)
		var reduced: bool = GameSettings.comfort.reduced_flash if GameSettings != null else false
		var width_scale: float = 0.75 if reduced else 1.0
		for poly in _bolts:
			if poly.size() < 2:
				continue
			draw_polyline(poly, Color(FxPalette.STRIKE_DEEP, fade * 0.6), 10.0 * width_scale, true)
			draw_polyline(poly, Color(FxPalette.STRIKE_BLUE, fade * 0.9), 5.0 * width_scale, true)
			draw_polyline(poly, Color(1.0, 1.0, 1.0, fade), 2.0 * width_scale, true)
