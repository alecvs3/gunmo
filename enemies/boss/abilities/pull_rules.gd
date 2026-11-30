class_name PullRules
extends RefCounted
## Pure Pull timing, rescue interrupt, clearance strength cap, spit-out, and solo mercy rules.

const INHALE_SECONDS: float = 2.0
const PULL_SECONDS: float = 4.0
const COOLDOWN_SECONDS: float = 22.0
const SPIT_OUT_DISTANCE: float = 240.0
const DEVOUR_IMMUNITY_SECONDS: float = 2.0
const BRAVE_BONUS_RADIUS: float = 300.0
const BRAVE_BONUS_MAX_SECONDS: float = 3.0
const FULL_CLEARANCE_PX: float = 420.0
const MIN_CLEARANCE_PX: float = 180.0


## Team interrupt damage threshold scaled like boss HP (2,500 Listener / 5,500 Understudy duo).
static func interrupt_threshold(duo_threshold: int, player_count: int) -> int:
	return maxi(roundi(float(duo_threshold) * HealthUnits.boss_scale_for(player_count)), 500)


## Caps Pull strength on narrow maps (Pit / Outpost) so escape stays fair.
static func strength_for_clearance(desired: float, clearance_px: float) -> float:
	if clearance_px >= FULL_CLEARANCE_PX:
		return desired
	var ratio: float = clampf(
		(clearance_px - MIN_CLEARANCE_PX) / (FULL_CLEARANCE_PX - MIN_CLEARANCE_PX), 0.0, 1.0
	)
	return minf(desired, lerpf(0.70, 1.0, ratio))


## Where a devoured victim is spat out so teammates can revive them safely.
static func spit_out_position(origin: Vector2, away_dir: Vector2) -> Vector2:
	var dir: Vector2 = away_dir.normalized() if away_dir.length_squared() > 0.01 else Vector2.RIGHT
	return origin + dir * SPIT_OUT_DISTANCE


## Team-hero callout shown when a teammate interrupts a Pull or saves a devoured ally.
static func hero_callout(rescuer_name: String, victim_name: String = "") -> String:
	if not victim_name.is_empty():
		return "%s saved %s from the Pull!" % [rescuer_name, victim_name]
	return "%s snapped the Pull shut!" % rescuer_name
