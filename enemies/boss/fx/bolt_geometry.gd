class_name BoltGeometry
extends RefCounted
## Pure midpoint-displacement lightning generator (14% jitter, 0.54 decay, 3-deep branches).
## Deterministic from seed; requires zero art files.

const JITTER_SHARE: float = 0.14
const DECAY: float = 0.54
const SUBDIVISIONS: int = 4
const MAX_BRANCH_DEPTH: int = 3


## Returns an array of polylines: index 0 is the main trunk, subsequent entries are branches.
static func generate(from: Vector2, to: Vector2, seed_value: int) -> Array[PackedVector2Array]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array[PackedVector2Array] = []
	var trunk: PackedVector2Array = _displace(from, to, SUBDIVISIONS, rng)
	out.append(trunk)
	_spawn_branches(trunk, 1, rng, out)
	return out


static func _displace(
	from: Vector2, to: Vector2, levels: int, rng: RandomNumberGenerator
) -> PackedVector2Array:
	var pts: Array[Vector2] = [from, to]
	var spread: float = from.distance_to(to) * JITTER_SHARE
	for _lvl in levels:
		var next: Array[Vector2] = [pts[0]]
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var perp: Vector2 = (b - a).orthogonal().normalized()
			var mid: Vector2 = (a + b) * 0.5 + perp * rng.randf_range(-spread, spread)
			next.append(mid)
			next.append(b)
		pts = next
		spread *= DECAY
	return PackedVector2Array(pts)


static func _spawn_branches(
	parent: PackedVector2Array,
	depth: int,
	rng: RandomNumberGenerator,
	out: Array[PackedVector2Array]
) -> void:
	if depth > MAX_BRANCH_DEPTH or parent.size() < 4:
		return
	var branch_count: int = 2 if depth == 1 else 1
	var total_len: float = parent[0].distance_to(parent[parent.size() - 1])
	for _b in branch_count:
		var idx: int = rng.randi_range(1, parent.size() - 2)
		var origin: Vector2 = parent[idx]
		var dir: Vector2 = (parent[idx + 1] - parent[idx - 1]).normalized()
		var angle: float = rng.randf_range(0.35, 0.75) * (-1.0 if rng.randf() < 0.5 else 1.0)
		var length: float = total_len * pow(0.55, float(depth))
		var tip: Vector2 = origin + dir.rotated(angle) * length
		var poly: PackedVector2Array = _displace(origin, tip, maxi(SUBDIVISIONS - depth, 2), rng)
		out.append(poly)
		_spawn_branches(poly, depth + 1, rng, out)
