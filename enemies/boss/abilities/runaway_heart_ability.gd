class_name RunawayHeartAbility
extends BossAbility
## Foster's heart leaps out and runs (170 px/s, 14 s chase, +25% damage taken on the heart while
## the blind body is invulnerable). 4+ players spawn additional hearts.

const HEART_SPEED: float = 170.0
const CHASE_SECONDS: float = 14.0
const HEART_DAMAGE_MULT: float = 1.25

var player_count: int = 2
var heart_positions: Array[Vector2] = []
var body_invulnerable: bool = false

var _elapsed: float = 0.0
var _active: bool = false


func _init() -> void:
	id = &"runaway_heart"
	wire_id = BossEvents.AbilityWire.RUNAWAY_HEART
	duration = CHASE_SECONDS
	cooldown = 20.0
	roots_boss = false


static func hearts_for_players(players: int) -> int:
	if players >= 7:
		return 3
	if players >= 4:
		return 2
	return 1


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	var origin: Vector2 = boss.global_position if boss != null else Vector2.ZERO
	_elapsed = 0.0
	_active = true
	body_invulnerable = true
	heart_positions.clear()
	var n: int = hearts_for_players(player_count)
	for i in n:
		var ang: float = TAU * float(i) / float(n)
		heart_positions.append(origin + Vector2.from_angle(ang) * 90.0)
	var ev := BossEvents.EventData.new()
	ev.origin = origin
	ev.duration = CHASE_SECONDS
	ev.value_a = n
	return ev


func step(_ctx: Dictionary, delta: float) -> bool:
	if not _active:
		return false
	_elapsed += delta
	if _elapsed >= CHASE_SECONDS:
		_active = false
		body_invulnerable = false
		heart_positions.clear()
		return false
	return true


func cancel(_ctx: Dictionary) -> void:
	_active = false
	body_invulnerable = false
	heart_positions.clear()


func danger_zones() -> Array[Dictionary]:
	if not _active or heart_positions.is_empty():
		return []
	return [{"origin": heart_positions[0], "order": BotBossOrders.ORDER_FOCUS}]
