class_name HaloStrikeAbility
extends BossAbility
## Listener Act 5 inverted Strike: safe INSIDE 135 px, deadly outside (135..480 px).
## Uses the same 2.0 s warning and StrikeRules.damage_for(60, 0.64, ...).

const SAFE_INNER_RADIUS: float = 135.0
const OUTER_RADIUS: float = 480.0
const FLAT_DAMAGE: int = 60
const MAX_HP_SHARE: float = 0.64

var _origin: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _resolved: bool = false


func _init() -> void:
	id = &"halo_strike"
	wire_id = BossEvents.AbilityWire.HALO_STRIKE
	duration = StrikeRules.WARNING_SECONDS
	cooldown = 8.0
	roots_boss = true


static func is_in_deadly_ring(player_pos: Vector2, origin: Vector2) -> bool:
	var d: float = player_pos.distance_to(origin)
	return d > SAFE_INNER_RADIUS and d <= OUTER_RADIUS


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	_origin = boss.global_position if boss != null else Vector2.ZERO
	_elapsed = 0.0
	_resolved = false
	var ev := BossEvents.EventData.new()
	ev.origin = _origin
	ev.radius = OUTER_RADIUS
	ev.duration = StrikeRules.WARNING_SECONDS
	ev.value_a = roundi(SAFE_INNER_RADIUS)
	return ev


func step(ctx: Dictionary, delta: float) -> bool:
	_elapsed += delta
	if _elapsed < StrikeRules.WARNING_SECONDS:
		return true
	if not _resolved:
		_resolved = true
		_resolve_hits(ctx)
	return false


func cancel(_ctx: Dictionary) -> void:
	_resolved = true


func danger_zones() -> Array[Dictionary]:
	if _resolved:
		return []
	return [
		{
			"kind": DangerOverlay.ShapeKind.STRIKE,
			"origin": _origin,
			"radius": SAFE_INNER_RADIUS,
			"order": BotBossOrders.ORDER_FOCUS,
		}
	]


func _resolve_hits(ctx: Dictionary) -> void:
	var boss: Node = ctx.get("boss") as Node
	if boss == null or not boss.is_inside_tree():
		return
	for node in boss.get_tree().get_nodes_in_group(Groups.PLAYERS):
		var player := node as Player
		if player == null or not player.is_alive:
			continue
		if not is_in_deadly_ring(player.global_position, _origin):
			continue
		var hb: HitboxComponent = player.get_node_or_null("HitboxComponent") as HitboxComponent
		if hb == null or hb.health == null:
			continue
		var dmg: int = StrikeRules.damage_for(
			FLAT_DAMAGE, MAX_HP_SHARE, hb.health.max_health, hb.health.damage_taken_multiplier
		)
		hb.hit(dmg, 0, Vector2.ZERO, DamageType.Type.ARCANE, Vector2.ZERO, HitOrigin.Type.BOSS)
