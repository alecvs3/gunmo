class_name ShieldAbility
extends BossAbility
## Host-side Shield runner: plants the boss, opens DamageGate shield, spawns called adds up to
## the cap (12-add reward limit), and on break halves nearby add HP + grants 4 s Vulnerable.

var duo_shield_hp: int = 2100
var player_count: int = 2
var add_spawner: Callable = Callable()
var called_total_in_fight: int = 0

var _origin: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _spawn_timer: float = 0.0
var _casts_done: int = 0
var _active: bool = false


func _init() -> void:
	id = &"shield"
	wire_id = BossEvents.AbilityWire.SHIELD
	duration = DamageGate.SHIELD_FORCE_BREAK_SECONDS
	cooldown = 18.0
	roots_boss = true


func configure(hp_for_duo: int, players: int) -> void:
	duo_shield_hp = hp_for_duo
	player_count = maxi(players, 1)


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	var director: BossDirector = ctx.get("director") as BossDirector
	_origin = boss.global_position if boss != null else Vector2.ZERO
	_elapsed = 0.0
	_spawn_timer = ShieldRules.ASSEMBLE_SECONDS
	_active = true
	var hp: int = ShieldRules.shield_hp_for(duo_shield_hp, player_count, _casts_done > 0)
	_casts_done += 1
	if director != null:
		director.damage_gate.open_shield(hp)
	var ev := BossEvents.EventData.new()
	ev.origin = _origin
	ev.radius = 90.0
	ev.duration = ShieldRules.ASSEMBLE_SECONDS
	ev.value_a = hp
	ev.value_b = hp
	return ev


func step(ctx: Dictionary, delta: float) -> bool:
	var director: BossDirector = ctx.get("director") as BossDirector
	if not _active or director == null:
		return false
	_elapsed += delta
	if not director.damage_gate.has_shield():
		_active = false
		_on_break(ctx, director)
		return false
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = ShieldRules.swarm_interval(_elapsed)
		_call_batch()
	return true


func cancel(_ctx: Dictionary) -> void:
	_active = false


func danger_zones() -> Array[Dictionary]:
	if not _active:
		return []
	return [
		{
			"kind": DangerOverlay.ShapeKind.GENERIC,
			"origin": _origin,
			"radius": 90.0,
			"order": BotBossOrders.ORDER_FOCUS,
		}
	]


func _call_batch() -> void:
	if not add_spawner.is_valid():
		return
	var batch: int = mini(4, ShieldRules.max_called_alive(player_count))
	for _i in batch:
		var rewarded: bool = ShieldRules.grants_reward(called_total_in_fight)
		called_total_in_fight += 1
		add_spawner.call(_origin, rewarded)


func _on_break(_ctx: Dictionary, director: BossDirector) -> void:
	director.set_vulnerable(ShieldRules.VULNERABLE_ON_BREAK)
