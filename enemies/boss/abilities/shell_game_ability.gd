class_name ShellGameAbility
extends BossAbility
## Understudy hides inside one of 3 domes and runs 4 seeded swaps (0.9 s each) so every client
## shows the exact same shuffle, then opens a 5.0 s pick window.
## Ignores HitOrigin.Type.BLAST so grenades cannot pick all 3 domes simultaneously.

const SWAP_COUNT: int = 4
const SWAP_SECONDS: float = 0.9
const PICK_SECONDS: float = 5.0
const RIGHT_STUN_SECONDS: float = 4.0
const WRONG_BURST_DAMAGE: int = 35
const WRONG_BURST_RADIUS: float = 140.0

var shuffle_seed: int = 1
var real_dome: int = 0
var swaps: Array[Vector2i] = []

var _elapsed: float = 0.0
var _active: bool = false
var _picked: bool = false


func _init() -> void:
	id = &"shell_game"
	wire_id = BossEvents.AbilityWire.SHELL_GAME
	duration = SWAP_COUNT * SWAP_SECONDS + PICK_SECONDS
	cooldown = 20.0
	roots_boss = true


## Pure deterministic shuffle from `seed_value`: returns {swaps, real_dome}.
static func build_shuffle(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var dome: int = rng.randi_range(0, 2)
	var pairs: Array[Vector2i] = []
	for _i in SWAP_COUNT:
		var a: int = rng.randi_range(0, 2)
		var b: int = (a + rng.randi_range(1, 2)) % 3
		pairs.append(Vector2i(a, b))
		if dome == a:
			dome = b
		elif dome == b:
			dome = a
	return {"swaps": pairs, "real_dome": dome}


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	shuffle_seed += 137
	var plan: Dictionary = build_shuffle(shuffle_seed)
	swaps = plan["swaps"]
	real_dome = int(plan["real_dome"])
	_elapsed = 0.0
	_active = true
	_picked = false
	var ev := BossEvents.EventData.new()
	ev.origin = boss.global_position if boss != null else Vector2.ZERO
	ev.duration = duration
	ev.value_a = shuffle_seed
	return ev


func is_pick_open() -> bool:
	return _active and not _picked and _elapsed >= SWAP_COUNT * SWAP_SECONDS


## Returns &"ignored", &"right", or &"wrong". Ignores BLAST origin to prevent multi-dome cheese.
func pick_dome(dome_index: int, origin: int, director: BossDirector) -> StringName:
	if not is_pick_open() or origin == HitOrigin.Type.BLAST:
		return &"ignored"
	_picked = true
	_active = false
	if dome_index == real_dome:
		if director != null:
			var scale: float = director.act_machine.consume_stun_scale(&"shell_game")
			director.set_vulnerable(RIGHT_STUN_SECONDS * scale)
		return &"right"
	return &"wrong"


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
