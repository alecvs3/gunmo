class_name RotatingShieldRules
extends RefCounted
## Pure angular gap math for The Listener's rotating Shield (two opposing gaps rotating steadily).

const ROTATION_SPEED: float = 0.85
const GAP_HALF_ANGLE: float = 0.36


static func angle_at(elapsed: float) -> float:
	return wrapf(elapsed * ROTATION_SPEED, -PI, PI)


## True when a shot arriving from `incoming_angle` passes through either opposing gap.
static func passes_through_gap(incoming_angle: float, shield_angle: float) -> bool:
	var diff_a: float = absf(angle_difference(incoming_angle, shield_angle))
	var diff_b: float = absf(angle_difference(incoming_angle, shield_angle + PI))
	return diff_a <= GAP_HALF_ANGLE or diff_b <= GAP_HALF_ANGLE
