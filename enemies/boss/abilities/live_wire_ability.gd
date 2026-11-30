class_name LiveWireAbility
extends BossAbility
## Understudy Act III ability: ties pairs of players (or a solo player to an arena stake) with
## a 12 s wire. Safe distance band is 160..440 px; outside hurts both; taut wire cuts enemies
## crossing it for 30 damage every 0.25 s.

enum BandState { SLACK, SAFE, STRETCHED }

const ACTIVE_SECONDS: float = 12.0
const SAFE_MIN_PX: float = 160.0
const SAFE_MAX_PX: float = 440.0
const ENEMY_CUT_DAMAGE: int = 30
const CUT_TICK_SECONDS: float = 0.25
const CUT_WIDTH_PX: float = 18.0
const SOLO_STAKE_OFFSET := Vector2(260, 0)

var anchor_pos: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _active: bool = false


func _init() -> void:
	id = &"live_wire"
	wire_id = BossEvents.AbilityWire.LIVE_WIRE
	duration = ACTIVE_SECONDS
	cooldown = 20.0
	roots_boss = false


static func band_state(pos_a: Vector2, pos_b: Vector2) -> int:
	var d: float = pos_a.distance_to(pos_b)
	if d < SAFE_MIN_PX:
		return BandState.SLACK
	if d > SAFE_MAX_PX:
		return BandState.STRETCHED
	return BandState.SAFE


## True when an enemy at `enemy_pos` crosses a taut (SAFE) wire between `pos_a` and `pos_b`.
static func cuts_enemy(pos_a: Vector2, pos_b: Vector2, enemy_pos: Vector2) -> bool:
	if band_state(pos_a, pos_b) != BandState.SAFE:
		return false
	var closest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy_pos, pos_a, pos_b)
	return closest.distance_to(enemy_pos) <= CUT_WIDTH_PX


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	anchor_pos = (boss.global_position if boss != null else Vector2.ZERO) + SOLO_STAKE_OFFSET
	_elapsed = 0.0
	_active = true
	var ev := BossEvents.EventData.new()
	ev.origin = anchor_pos
	ev.duration = ACTIVE_SECONDS
	return ev


func step(_ctx: Dictionary, delta: float) -> bool:
	if not _active:
		return false
	_elapsed += delta
	if _elapsed >= ACTIVE_SECONDS:
		_active = false
		return false
	return true


func cancel(_ctx: Dictionary) -> void:
	_active = false


func danger_zones() -> Array[Dictionary]:
	if not _active:
		return []
	return [
		{
			"origin": anchor_pos,
			"min_distance": SAFE_MIN_PX + 20.0,
			"max_distance": SAFE_MAX_PX - 20.0,
			"order": BotBossOrders.ORDER_KEEP_DISTANCE,
		}
	]
