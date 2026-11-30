class_name ActTransitionFx
extends Node2D
## Boss Act-transition projectile-clearing shockwave (1.6 s) and boss death sequence (3.6-5.0 s),
## with optional zoom-punch gated by GameSettings.comfort.monitor_safe_zoom and FlashBudget.

const ACT_TRANSITION_SECONDS: float = 1.6
const DEATH_MIN_SECONDS: float = 3.6
const DEATH_MAX_SECONDS: float = 5.0
const SHOCKWAVE_MAX_RADIUS: float = 520.0
const ZOOM_PUNCH_PEAK: float = 1.03

var _active: bool = false
var _elapsed: float = 0.0
var _duration: float = ACT_TRANSITION_SECONDS
var _color: Color = FxPalette.VULNERABLE_GOLD
var _radius: float = 0.0


static func death_duration_for(boss_id: int) -> float:
	match boss_id:
		1:
			return 3.6
		2:
			return 4.2
		_:
			return 5.0


static func zoom_punch_factor(progress: float, monitor_safe_zoom: bool) -> float:
	if not monitor_safe_zoom:
		return 1.0
	var env: float = sin(clampf(progress, 0.0, 1.0) * PI)
	return lerpf(1.0, ZOOM_PUNCH_PEAK, env)


func play_act_transition(accent: Color, flash_budget: FlashBudget = null) -> float:
	_active = true
	_elapsed = 0.0
	_duration = ACT_TRANSITION_SECONDS
	_color = accent
	_radius = 0.0
	queue_redraw()
	if flash_budget != null:
		var reduced: bool = GameSettings.comfort.reduced_flash if GameSettings != null else false
		return flash_budget.request(0.20, reduced)
	return 0.20


func play_death(boss_id: int, accent: Color, flash_budget: FlashBudget = null) -> float:
	_active = true
	_elapsed = 0.0
	_duration = death_duration_for(boss_id)
	_color = accent
	_radius = 0.0
	queue_redraw()
	if flash_budget != null:
		var reduced: bool = GameSettings.comfort.reduced_flash if GameSettings != null else false
		return flash_budget.request(0.30, reduced)
	return 0.30


func current_shockwave_radius() -> float:
	return _radius


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	var t: float = clampf(_elapsed / maxf(_duration, 0.01), 0.0, 1.0)
	_radius = SHOCKWAVE_MAX_RADIUS * t
	if _elapsed >= _duration:
		_active = false
	queue_redraw()


func _draw() -> void:
	if not _active:
		return
	var fade: float = clampf(1.0 - _elapsed / maxf(_duration, 0.01), 0.0, 1.0)
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, Color(_color, fade * 0.85), 5.0, true)
