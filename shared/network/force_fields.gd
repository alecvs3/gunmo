class_name ForceFields
extends RefCounted
## Deterministic tick-indexed Pull force fields evaluated identically on host and owner client.
## Stays registered for 1.0 s (60 ticks) after ending so lag-compensated rewinds match, and
## announces early snap-shut 0.30 s (18 ticks) ahead so prediction stays under 8 px error.

const LINGER_TICKS: int = 60
const EARLY_SNAP_LEAD_TICKS: int = 18
const RIM_SPEED: float = 80.0
const MOUTH_SPEED: float = 250.0
const DEFAULT_RADIUS: float = 430.0
const CONTACT_RADIUS: float = 70.0
const BASE_PLAYER_SPEED: float = 220.0
const FALLOFF_EXP: float = 1.38


class Field:
	var id: int = 0
	var origin: Vector2 = Vector2.ZERO
	var radius: float = DEFAULT_RADIUS
	var strength: float = 1.0
	var start_tick: int = 0
	var end_tick: int = 0
	var snap_shut_tick: int = 0

	func effective_end_tick() -> int:
		if snap_shut_tick > 0:
			return mini(end_tick, snap_shut_tick)
		return end_tick

	func is_active_at(tick: int) -> bool:
		return tick >= start_tick and tick < effective_end_tick()


static var active: ForceFields = null

var _fields: Array[Field] = []


## Evaluates the active match's force fields (returns Vector2.ZERO if none active).
static func current_velocity(pos: Vector2, tick: int, move_speed: float) -> Vector2:
	return active.velocity_at(pos, tick, move_speed) if active != null else Vector2.ZERO


## Speed-build scaling (DECISIONS.md #3): pull grows with 70% of bonus move speed.
static func speed_scale(move_speed: float) -> float:
	return 1.0 + 0.7 * maxf(move_speed / BASE_PLAYER_SPEED - 1.0, 0.0)


## Clamps an untrusted client tick before evaluating force fields on the host.
static func clamp_client_tick(client_tick: int, host_tick: int, max_rewind_ticks: int) -> int:
	return clampi(client_tick, maxi(host_tick - max_rewind_ticks, 0), host_tick)


## Pull speed (px/s) at distance `dist` from mouth for a player with `move_speed`.
static func pull_speed_at(dist: float, radius: float, strength: float, move_speed: float) -> float:
	if dist >= radius or strength <= 0.0:
		return 0.0
	var scale: float = strength * speed_scale(move_speed)
	if dist <= CONTACT_RADIUS:
		return MOUTH_SPEED * scale
	var span: float = maxf(radius - CONTACT_RADIUS, 1.0)
	var t: float = clampf((radius - dist) / span, 0.0, 1.0)
	return lerpf(RIM_SPEED, MOUTH_SPEED, pow(t, FALLOFF_EXP)) * scale


## Distance from origin where pull speed equals `move_speed` (each player's personal PNR ring).
static func point_of_no_return(radius: float, strength: float, move_speed: float) -> float:
	var scale: float = strength * speed_scale(move_speed)
	if scale <= 0.0 or MOUTH_SPEED * scale <= move_speed:
		return 0.0
	if RIM_SPEED * scale >= move_speed:
		return radius
	var ratio: float = clampf(
		(move_speed / scale - RIM_SPEED) / (MOUTH_SPEED - RIM_SPEED), 0.0, 1.0
	)
	var t: float = pow(ratio, 1.0 / FALLOFF_EXP)
	return radius - t * (radius - CONTACT_RADIUS)


func register(field: Field) -> void:
	for i in _fields.size():
		if _fields[i].id == field.id:
			_fields[i] = field
			return
	_fields.append(field)


func schedule_snap_shut(field_id: int, current_tick: int) -> int:
	var target: int = current_tick + EARLY_SNAP_LEAD_TICKS
	for f in _fields:
		if f.id == field_id:
			f.snap_shut_tick = target
			return target
	return 0


func prune(current_tick: int) -> void:
	_fields = _fields.filter(
		func(f: Field) -> bool: return current_tick <= f.effective_end_tick() + LINGER_TICKS
	)


func count() -> int:
	return _fields.size()


## Total pull velocity (px/s) at `pos` on `tick` for a player with `move_speed`.
func velocity_at(pos: Vector2, tick: int, move_speed: float) -> Vector2:
	var total := Vector2.ZERO
	for f in _fields:
		if not f.is_active_at(tick):
			continue
		var to_mouth: Vector2 = f.origin - pos
		var dist: float = to_mouth.length()
		if dist < 0.01 or dist >= f.radius:
			continue
		var spd: float = pull_speed_at(dist, f.radius, f.strength, move_speed)
		total += (to_mouth / dist) * spd
	return total
