class_name BotBossOrders
extends RefCounted
## Pure generic bot decisions for boss fights. Reads BossDirector's published danger zones and
## maps them to the six generic orders (leave, stay_out, focus, hold_fire, bait, keep_distance)
## so bots never need boss-specific code.

const ORDER_LEAVE: StringName = &"leave"
const ORDER_STAY_OUT: StringName = &"stay_out"
const ORDER_FOCUS: StringName = &"focus"
const ORDER_HOLD_FIRE: StringName = &"hold_fire"
const ORDER_BAIT: StringName = &"bait"
const ORDER_KEEP_DISTANCE: StringName = &"keep_distance"

const DEFAULT_SAFE_MARGIN: float = 28.0


## Outward unit vector to escape any active `leave` or `stay_out` zone containing `bot_pos`
## (within radius + margin), or Vector2.ZERO if already safe.
static func escape_vector(
	bot_pos: Vector2, zones: Array[Dictionary], margin: float = DEFAULT_SAFE_MARGIN
) -> Vector2:
	var push := Vector2.ZERO
	for zone in zones:
		var order: StringName = zone.get("order", &"")
		if order != ORDER_LEAVE and order != ORDER_STAY_OUT:
			continue
		var origin: Vector2 = zone.get("origin", Vector2.ZERO)
		var radius: float = float(zone.get("radius", 0.0)) + margin
		var delta: Vector2 = bot_pos - origin
		var dist: float = delta.length()
		if dist < radius:
			var away: Vector2 = delta / dist if dist > 0.01 else Vector2.RIGHT
			push += away * (1.0 - dist / maxf(radius, 1.0) + 0.5)
	return push.normalized() if push.length_squared() > 0.0001 else Vector2.ZERO


## True when any published zone tells bots to stop firing (e.g. Hold Your Fire).
static func should_hold_fire(zones: Array[Dictionary]) -> bool:
	for zone in zones:
		if zone.get("order", &"") == ORDER_HOLD_FIRE:
			return true
	return false


## World point of the first `focus` target (e.g. Shield or Runaway Heart), or null if none.
static func focus_target(zones: Array[Dictionary]) -> Variant:
	for zone in zones:
		if zone.get("order", &"") == ORDER_FOCUS:
			return zone.get("origin", Vector2.ZERO)
	return null


## Desired spacing offset for `keep_distance` (e.g. Live Wire safe band) or Vector2.ZERO.
static func spacing_vector(bot_pos: Vector2, zones: Array[Dictionary]) -> Vector2:
	for zone in zones:
		if zone.get("order", &"") != ORDER_KEEP_DISTANCE:
			continue
		var anchor: Vector2 = zone.get("origin", Vector2.ZERO)
		var min_d: float = float(zone.get("min_distance", 180.0))
		var max_d: float = float(zone.get("max_distance", 420.0))
		var dist: float = bot_pos.distance_to(anchor)
		if dist < min_d:
			return (bot_pos - anchor).normalized()
		if dist > max_d:
			return (anchor - bot_pos).normalized()
	return Vector2.ZERO
