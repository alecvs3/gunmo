class_name TheClickAbility
extends BossAbility
## Listener signature ability: listens blindly for 4.0 s; the first player to reload (including
## a cancelled reload or weapon swap!) is locked for a 1.0 s warning + 620 px/s dash.
## Slamming into a wall stuns Listener for 3.5 s (with ActMachine diminishing returns).

enum Phase { LISTENING, WARNING, DASHING, STUNNED, DONE }

const LISTEN_SECONDS: float = 4.0
const WARNING_SECONDS: float = 1.0
const DASH_SPEED: float = 620.0
const DASH_MAX_SECONDS: float = 0.85
const BASE_STUN_SECONDS: float = 3.5

var dash_damage: int = 60
var phase: int = Phase.DONE
var locked_peer_id: int = 0
var locked_target_pos: Vector2 = Vector2.ZERO

var _elapsed: float = 0.0
var _stun_left: float = 0.0
var _shots_by_peer: Dictionary[int, int] = {}
var _last_pos_by_peer: Dictionary[int, Vector2] = {}


func _init() -> void:
	id = &"the_click"
	wire_id = BossEvents.AbilityWire.THE_CLICK
	duration = LISTEN_SECONDS + WARNING_SECONDS + DASH_MAX_SECONDS
	cooldown = 12.0
	roots_boss = true


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	phase = Phase.LISTENING
	locked_peer_id = 0
	locked_target_pos = Vector2.ZERO
	_elapsed = 0.0
	_stun_left = 0.0
	_shots_by_peer.clear()
	_last_pos_by_peer.clear()
	var ev := BossEvents.EventData.new()
	ev.origin = boss.global_position if boss != null else Vector2.ZERO
	ev.duration = LISTEN_SECONDS
	return ev


## Counts any reload start, cancelled reload, or weapon swap as a trigger during LISTENING.
func notify_reload(peer_id: int, pos: Vector2, _cancelled_or_swap: bool = false) -> bool:
	if phase != Phase.LISTENING or peer_id == 0:
		return false
	_lock_onto(peer_id, pos)
	return true


func record_shot(peer_id: int, pos: Vector2) -> void:
	if phase != Phase.LISTENING or peer_id == 0:
		return
	_shots_by_peer[peer_id] = _shots_by_peer.get(peer_id, 0) + 1
	_last_pos_by_peer[peer_id] = pos


## Wall slam knocks Listener out with per-act diminishing returns and opens Vulnerable.
func on_wall_impact(director: BossDirector) -> float:
	if phase != Phase.DASHING:
		return 0.0
	var scale: float = (
		director.act_machine.consume_stun_scale(&"click_wall") if director != null else 1.0
	)
	_stun_left = BASE_STUN_SECONDS * scale
	phase = Phase.STUNNED
	if director != null:
		director.set_vulnerable(_stun_left)
	return _stun_left


func step(_ctx: Dictionary, delta: float) -> bool:
	if phase == Phase.DONE:
		return false
	_elapsed += delta
	match phase:
		Phase.LISTENING:
			if _elapsed >= LISTEN_SECONDS:
				_fallback_loudest()
		Phase.WARNING:
			if _elapsed >= WARNING_SECONDS:
				phase = Phase.DASHING
				_elapsed = 0.0
		Phase.DASHING:
			if _elapsed >= DASH_MAX_SECONDS:
				phase = Phase.DONE
		Phase.STUNNED:
			_stun_left -= delta
			if _stun_left <= 0.0:
				phase = Phase.DONE
	return phase != Phase.DONE


func cancel(_ctx: Dictionary) -> void:
	phase = Phase.DONE


func danger_zones() -> Array[Dictionary]:
	if phase == Phase.LISTENING:
		return [{"origin": Vector2.ZERO, "order": BotBossOrders.ORDER_BAIT}]
	if phase == Phase.WARNING or phase == Phase.DASHING:
		return [
			{
				"kind": DangerOverlay.ShapeKind.GENERIC,
				"origin": locked_target_pos,
				"radius": 90.0,
				"order": BotBossOrders.ORDER_LEAVE,
			}
		]
	return []


func _lock_onto(peer_id: int, pos: Vector2) -> void:
	locked_peer_id = peer_id
	locked_target_pos = pos
	phase = Phase.WARNING
	_elapsed = 0.0


func _fallback_loudest() -> void:
	var best_peer: int = 0
	var best_shots: int = 0
	for peer_id in _shots_by_peer:
		if _shots_by_peer[peer_id] > best_shots:
			best_shots = _shots_by_peer[peer_id]
			best_peer = peer_id
	if best_peer != 0:
		_lock_onto(best_peer, _last_pos_by_peer.get(best_peer, Vector2.ZERO))
	else:
		phase = Phase.DONE
