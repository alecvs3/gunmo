class_name LateSelfAbility
extends BossAbility
## Understudy signature ability: up to 4 player ghosts walk the exact path each player walked
## 3.5 s ago for 12.0 s. Touching a ghost deals 35 damage and applies 1.5 s Dizzy.

const ACTIVE_SECONDS: float = 12.0
const MAX_GHOSTS: int = 4
const TOUCH_RADIUS: float = 24.0
const TOUCH_DAMAGE: int = 35
const DIZZY_SECONDS: float = 1.5
const HIT_COOLDOWN: float = 1.5

var recorder := PathRecorder.new()
var ghost_positions: Dictionary[int, Vector2] = {}

var _elapsed: float = 0.0
var _active: bool = false
var _hit_cd: Dictionary[int, float] = {}


func _init() -> void:
	id = &"late_self"
	wire_id = BossEvents.AbilityWire.LATE_SELF
	duration = ACTIVE_SECONDS
	cooldown = 18.0
	roots_boss = false


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	_elapsed = 0.0
	_active = true
	ghost_positions.clear()
	_hit_cd.clear()
	var ev := BossEvents.EventData.new()
	ev.origin = boss.global_position if boss != null else Vector2.ZERO
	ev.duration = ACTIVE_SECONDS
	return ev


func update_ghosts(peer_ids: Array[int], now_s: float) -> void:
	ghost_positions.clear()
	var count: int = 0
	for peer_id in peer_ids:
		if count >= MAX_GHOSTS:
			break
		var pos: Variant = recorder.position_delayed(peer_id, now_s)
		if pos is Vector2:
			ghost_positions[peer_id] = pos
			count += 1


## True if `player_pos` touches any active ghost and isn't on hit cooldown.
func check_touch(peer_id: int, player_pos: Vector2) -> bool:
	if not _active or _hit_cd.get(peer_id, 0.0) > 0.0:
		return false
	for gpos in ghost_positions.values():
		if player_pos.distance_squared_to(gpos) <= TOUCH_RADIUS * TOUCH_RADIUS:
			_hit_cd[peer_id] = HIT_COOLDOWN
			return true
	return false


func step(_ctx: Dictionary, delta: float) -> bool:
	if not _active:
		return false
	_elapsed += delta
	for peer_id in _hit_cd.keys():
		var left: float = _hit_cd[peer_id] - delta
		if left <= 0.0:
			_hit_cd.erase(peer_id)
		else:
			_hit_cd[peer_id] = left
	if _elapsed >= ACTIVE_SECONDS:
		_active = false
		ghost_positions.clear()
		return false
	return true


func cancel(_ctx: Dictionary) -> void:
	_active = false
	ghost_positions.clear()


func danger_zones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for gpos in ghost_positions.values():
		(
			out
			. append(
				{
					"kind": DangerOverlay.ShapeKind.GENERIC,
					"origin": gpos,
					"radius": TOUCH_RADIUS + 20.0,
					"order": BotBossOrders.ORDER_LEAVE,
				}
			)
		)
	return out
