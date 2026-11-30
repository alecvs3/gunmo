class_name StrikeRules
extends RefCounted
## Pure Strike timing, damage, and fairness rules (Foster / Listener / Understudy).
## Warning is always 2.0 s; drawn ring is 8 px larger than judged radius; ignores walls;
## never one-shots a player from full health.

const WARNING_SECONDS: float = 2.0
const SILENCE_START: float = 1.6
const RING_VISUAL_MARGIN: float = 8.0
const BASE_MOVE_SPEED: float = 220.0
const DESIGN_LATENCY: float = 0.16
const DESIGN_REACTION: float = 0.20


## Larger of `flat` and `share * max_hp * sqrt(armor_mult)`, capped at `max_hp - 1` so one hit
## never kills from full health.
static func damage_for(flat: int, share: float, max_hp: int, armor_mult: float) -> int:
	if max_hp <= 1:
		return 1
	var armor_root: float = sqrt(clampf(armor_mult, 0.25, 1.0))
	var pct_dmg: int = roundi(float(max_hp) * clampf(share, 0.0, 1.0) * armor_root)
	var raw: int = maxi(flat, pct_dmg)
	return clampi(raw, 1, max_hp - 1)


static func is_inside_judged(player_pos: Vector2, origin: Vector2, radius: float) -> bool:
	return player_pos.distance_squared_to(origin) <= radius * radius


## Distance beyond `radius` a base-speed player clears when reacting within `reaction_s` at
## `latency_s` latency (positive = escapable from touching the boss).
static func escape_margin_px(
	radius: float,
	move_speed: float = BASE_MOVE_SPEED,
	latency_s: float = DESIGN_LATENCY,
	reaction_s: float = DESIGN_REACTION
) -> float:
	var move_time: float = maxf(WARNING_SECONDS - latency_s - reaction_s, 0.0)
	return move_speed * move_time - radius
