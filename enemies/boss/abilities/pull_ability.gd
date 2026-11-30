class_name PullAbility
extends BossAbility
## Host-side Pull runner: 2.0 s inhale (no force), then 4.0 s ForceFields pull.
## Supports team interrupt early snap-shut (0.30 s ahead), Listener first-victim mouth shut,
## 240 px spit-out, and once-per-fight solo wave-20 mercy with 2 s devour immunity.

var radius: float = ForceFields.DEFAULT_RADIUS
var strength: float = 1.0
var duo_interrupt_hp: int = 2500
var player_count: int = 2
var shut_on_first_devour: bool = true
var allow_solo_mercy: bool = false
var force_fields: ForceFields
var on_hero_callout: Callable = Callable()

var _origin: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _field_id: int = 0
var _field_registered: bool = false
var _interrupt_damage: int = 0
var _interrupt_goal: int = 2500
var _snapped: bool = false
var _solo_mercy_used: bool = false
var _devour_count: int = 0
var _active: bool = false


func _init() -> void:
	id = &"pull"
	wire_id = BossEvents.AbilityWire.PULL
	duration = PullRules.INHALE_SECONDS + PullRules.PULL_SECONDS
	cooldown = PullRules.COOLDOWN_SECONDS
	roots_boss = true


func configure(
	pull_strength: float,
	interrupt_duo: int,
	players: int,
	shuts_after_one: bool,
	solo_mercy: bool = false
) -> void:
	strength = pull_strength
	duo_interrupt_hp = interrupt_duo
	player_count = maxi(players, 1)
	shut_on_first_devour = shuts_after_one
	allow_solo_mercy = solo_mercy


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	_origin = boss.global_position if boss != null else Vector2.ZERO
	_elapsed = 0.0
	_field_registered = false
	_interrupt_damage = 0
	_interrupt_goal = PullRules.interrupt_threshold(duo_interrupt_hp, player_count)
	_snapped = false
	_devour_count = 0
	_active = true
	_field_id += 1
	var ev := BossEvents.EventData.new()
	ev.origin = _origin
	ev.radius = radius
	ev.duration = duration
	ev.value_a = roundi(strength * 100.0)
	ev.value_b = _interrupt_goal
	return ev


func step(_ctx: Dictionary, delta: float) -> bool:
	if not _active:
		return false
	_elapsed += delta
	if _elapsed >= PullRules.INHALE_SECONDS and not _field_registered:
		_register_field()
	if _elapsed >= duration or _snapped:
		_active = false
		return false
	return true


func cancel(_ctx: Dictionary) -> void:
	_active = false


## Records team damage during active Pull; returns true if the Pull snapped shut early.
func record_interrupt_damage(amount: int, rescuer_name: String = "") -> bool:
	if not _active or _snapped or amount <= 0:
		return false
	_interrupt_damage += amount
	if _interrupt_damage >= _interrupt_goal:
		_snapped = true
		if force_fields != null and _field_registered:
			force_fields.schedule_snap_shut(_field_id, NetworkManager.clock.tick)
		if on_hero_callout.is_valid() and not rescuer_name.is_empty():
			on_hero_callout.call(PullRules.hero_callout(rescuer_name))
		return true
	return false


## Handles a player touching the mouth (<= 70 px). Returns {spit_pos, mercy_saved, mouth_shut}.
func resolve_contact(player_pos: Vector2, is_solo: bool) -> Dictionary:
	var away: Vector2 = _origin.direction_to(player_pos)
	var spit_pos: Vector2 = PullRules.spit_out_position(_origin, away)
	if is_solo and allow_solo_mercy and not _solo_mercy_used:
		_solo_mercy_used = true
		_active = false
		return {"spit_pos": spit_pos, "mercy_saved": true, "mouth_shut": true}
	_devour_count += 1
	var shut: bool = shut_on_first_devour
	if shut:
		_active = false
	return {"spit_pos": spit_pos, "mercy_saved": false, "mouth_shut": shut}


func danger_zones() -> Array[Dictionary]:
	if not _active:
		return []
	return [
		{
			"kind": DangerOverlay.ShapeKind.PULL,
			"origin": _origin,
			"radius": radius,
			"order": BotBossOrders.ORDER_STAY_OUT,
		}
	]


func _register_field() -> void:
	_field_registered = true
	if force_fields == null:
		return
	var f := ForceFields.Field.new()
	f.id = _field_id
	f.origin = _origin
	f.radius = radius
	f.strength = strength
	var now: int = NetworkManager.clock.tick
	f.start_tick = now
	f.end_tick = now + roundi(PullRules.PULL_SECONDS * NetClock.tick_rate())
	force_fields.register(f)
