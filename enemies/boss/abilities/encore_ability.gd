class_name EncoreAbility
extends BossAbility
## Understudy Act V showstopper: 4 arena wedges light up in a deterministic seeded musical
## sequence, then strike in that exact order.

const WEDGE_COUNT: int = 4
const PREVIEW_STEP_SECONDS: float = 0.75
const STRIKE_STEP_SECONDS: float = 0.65

var sequence_seed: int = 1
var sequence: Array[int] = [0, 1, 2, 3]

var _elapsed: float = 0.0
var _active: bool = false


func _init() -> void:
	id = &"encore"
	wire_id = BossEvents.AbilityWire.ENCORE
	duration = float(WEDGE_COUNT) * (PREVIEW_STEP_SECONDS + STRIKE_STEP_SECONDS)
	cooldown = 16.0
	roots_boss = true


static func sequence_from_seed(seed_value: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array[int] = [0, 1, 2, 3]
	for i in range(out.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## Maps a world angle (-PI..PI) to quadrant wedge index 0..3.
static func wedge_for_angle(angle: float) -> int:
	var norm: float = fposmod(angle, TAU)
	return clampi(int(floor(norm / (PI * 0.5))), 0, WEDGE_COUNT - 1)


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	sequence_seed += 97
	sequence = sequence_from_seed(sequence_seed)
	_elapsed = 0.0
	_active = true
	var ev := BossEvents.EventData.new()
	ev.origin = boss.global_position if boss != null else Vector2.ZERO
	ev.duration = duration
	ev.value_a = sequence_seed
	return ev


## Returns the currently striking wedge index (0..3), or -1 while still previewing.
func active_strike_wedge() -> int:
	var preview_total: float = float(WEDGE_COUNT) * PREVIEW_STEP_SECONDS
	if not _active or _elapsed < preview_total:
		return -1
	var idx: int = int(floor((_elapsed - preview_total) / STRIKE_STEP_SECONDS))
	return sequence[idx] if idx >= 0 and idx < sequence.size() else -1


func step(_ctx: Dictionary, delta: float) -> bool:
	if not _active:
		return false
	_elapsed += delta
	if _elapsed >= duration:
		_active = false
		return false
	return true


func cancel(_ctx: Dictionary) -> void:
	_active = false
