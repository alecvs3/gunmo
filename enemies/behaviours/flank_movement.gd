class_name FlankMovement
extends EnemyMovement
## Comes in from the side or behind (the Flanker): while it is in front of its target it walks
## round it on a ring of `ring_radius`, a step at a time, the shorter way towards the target's
## back (the opposite of where the target aims). Once it is within `behind_degrees` of that back,
## or within `strike_distance` of the target, it runs straight in. Straight in front, where both
## ways are as long, its id picks the side (even: one way, odd: the other), so a group splits.
## Pure and stateless like every movement: no randomness, the same inputs give the same point.

## How far out it circles the target (px).
@export_range(0.0, 2000.0) var ring_radius: float = 220.0
## How close to the target's back (degrees either side) counts as behind: it runs in.
@export_range(0.0, 180.0) var behind_degrees: float = 50.0
## Closer than this it runs in wherever it is, instead of circling at arm's length (px).
@export_range(0.0, 1000.0) var strike_distance: float = 110.0
## How far round the ring each goal is ahead of where it stands (degrees).
@export_range(1.0, 90.0) var swing_degrees: float = 60.0
## Within this many degrees of straight in front, both ways count as equal: the id picks.
@export_range(0.0, 90.0) var front_degrees: float = 20.0


## Without knowing where the target aims, it treats the target as facing it.
func goal(own: Vector2, target: Vector2) -> Vector2:
	return goal_towards(own, target, (own - target).angle(), 0)


## The point to walk to: a point further round the ring, or the target itself.
func goal_towards(own: Vector2, target: Vector2, target_aim: float, id: int) -> Vector2:
	var offset: Vector2 = own - target
	if offset.length() <= strike_distance:
		return target
	var bearing: float = offset.angle()
	var to_back: float = angle_difference(bearing, target_aim + PI)
	if absf(to_back) <= deg_to_rad(behind_degrees):
		return target
	var side: float = flank_side(to_back, id, deg_to_rad(front_degrees))
	var step: float = minf(deg_to_rad(swing_degrees), absf(to_back))
	return target + Vector2.from_angle(bearing + side * step) * ring_radius


## Pure: which way round it goes (+1 = counter-clockwise, the way angles grow; -1 = clockwise).
## `to_back`: the signed angle from where it stands round to the target's back. Within
## `front_band` radians of straight in front, the id decides.
static func flank_side(to_back: float, id: int, front_band: float) -> float:
	if PI - absf(to_back) <= front_band:
		return 1.0 if posmod(id, 2) == 0 else -1.0
	return 1.0 if to_back >= 0.0 else -1.0
