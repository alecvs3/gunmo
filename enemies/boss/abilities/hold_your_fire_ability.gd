class_name HoldYourFireAbility
extends BossAbility
## Listener swallows bullets for 3.0 s (+40% damage taken while open), then spits each player's
## own hits back at them (capped at 15 bolts per player, 16 damage per bolt).

const ABSORB_SECONDS: float = 3.0
const BONUS_DAMAGE_MULT: float = 1.40
const MAX_BOLTS_PER_PLAYER: int = 15
const BOLT_DAMAGE: int = 16
const DAMAGE_PER_BOLT: int = 120

var on_spit_barrage: Callable = Callable()

var _elapsed: float = 0.0
var _active: bool = false
var _absorbed_damage: Dictionary[int, int] = {}


func _init() -> void:
	id = &"hold_your_fire"
	wire_id = BossEvents.AbilityWire.HOLD_YOUR_FIRE
	duration = ABSORB_SECONDS
	cooldown = 16.0
	roots_boss = true


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	var director: BossDirector = ctx.get("director") as BossDirector
	_elapsed = 0.0
	_active = true
	_absorbed_damage.clear()
	if director != null:
		director.damage_gate.vulnerable_multiplier = BONUS_DAMAGE_MULT
	var ev := BossEvents.EventData.new()
	ev.origin = boss.global_position if boss != null else Vector2.ZERO
	ev.duration = ABSORB_SECONDS
	return ev


func record_player_hit(peer_id: int, damage: int) -> void:
	if not _active or peer_id <= 0 or damage <= 0:
		return
	_absorbed_damage[peer_id] = _absorbed_damage.get(peer_id, 0) + damage


func bolts_for_peer(peer_id: int) -> int:
	var total: int = _absorbed_damage.get(peer_id, 0)
	if total <= 0:
		return 0
	return clampi(ceili(float(total) / float(DAMAGE_PER_BOLT)), 1, MAX_BOLTS_PER_PLAYER)


func step(ctx: Dictionary, delta: float) -> bool:
	if not _active:
		return false
	_elapsed += delta
	if _elapsed < ABSORB_SECONDS:
		return true
	_active = false
	var director: BossDirector = ctx.get("director") as BossDirector
	if director != null:
		director.damage_gate.vulnerable_multiplier = 1.0
	if on_spit_barrage.is_valid():
		var barrage: Dictionary[int, int] = {}
		for peer_id in _absorbed_damage:
			barrage[peer_id] = bolts_for_peer(peer_id)
		on_spit_barrage.call(barrage)
	return false


func cancel(ctx: Dictionary) -> void:
	_active = false
	var director: BossDirector = ctx.get("director") as BossDirector
	if director != null:
		director.damage_gate.vulnerable_multiplier = 1.0


func danger_zones() -> Array[Dictionary]:
	if not _active:
		return []
	return [{"origin": Vector2.ZERO, "order": BotBossOrders.ORDER_HOLD_FIRE}]
