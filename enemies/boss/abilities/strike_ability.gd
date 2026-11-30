class_name StrikeAbility
extends BossAbility
## Host-side Strike runner: roots the boss for 2.0 s, broadcasts CAST_START with radius/origin,
## then judges every living player inside `radius` (ignoring walls) using StrikeRules.damage_for.

var radius: float = 240.0
var flat_damage: int = 45
var max_hp_share: float = 0.70

var _origin: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _resolved: bool = false


func _init() -> void:
	id = &"strike"
	wire_id = BossEvents.AbilityWire.STRIKE
	duration = StrikeRules.WARNING_SECONDS
	cooldown = 10.0
	roots_boss = true


func configure(strike_radius: float, flat: int, share: float, cd: float) -> void:
	radius = strike_radius
	flat_damage = flat
	max_hp_share = share
	cooldown = cd


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	_origin = boss.global_position if boss != null else Vector2.ZERO
	_elapsed = 0.0
	_resolved = false
	var ev := BossEvents.EventData.new()
	ev.origin = _origin
	ev.radius = radius
	ev.duration = StrikeRules.WARNING_SECONDS
	return ev


func step(ctx: Dictionary, delta: float) -> bool:
	_elapsed += delta
	if _elapsed < StrikeRules.WARNING_SECONDS:
		return true
	if not _resolved:
		_resolved = true
		_strike_players(ctx)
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
			"radius": radius + StrikeRules.RING_VISUAL_MARGIN,
			"progress": clampf(_elapsed / StrikeRules.WARNING_SECONDS, 0.0, 1.0),
			"order": &"leave",
		}
	]


func _strike_players(ctx: Dictionary) -> void:
	var boss: Node = ctx.get("boss") as Node
	if boss == null or not boss.is_inside_tree():
		return
	for node in boss.get_tree().get_nodes_in_group(Groups.PLAYERS):
		var player := node as Player
		if player == null or not player.is_alive:
			continue
		if not StrikeRules.is_inside_judged(player.global_position, _origin, radius):
			continue
		var hb: HitboxComponent = player.get_node_or_null("HitboxComponent") as HitboxComponent
		if hb == null or hb.health == null:
			continue
		var dmg: int = StrikeRules.damage_for(
			flat_damage, max_hp_share, hb.health.max_health, hb.health.damage_taken_multiplier
		)
		var away: Vector2 = _origin.direction_to(player.global_position)
		hb.hit(dmg, 0, away * 220.0, DamageType.Type.ARCANE, Vector2.ZERO, HitOrigin.Type.BOSS)
