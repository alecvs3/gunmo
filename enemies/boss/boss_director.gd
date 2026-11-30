class_name BossDirector
extends Node
## Host-only sidecar that runs a revamped boss fight: owns ActMachine, AbilityBag, DamageGate,
## and registered BossAbility runners, publishing topic-5 BossEvents to local BossStage and peers.

var profile: BossProfile
var stage: BossStage
var act_machine := ActMachine.new()
var ability_bag := AbilityBag.new()
var damage_gate := DamageGate.new()

var _boss: ChaserEnemy
var _boss_health: HealthComponent
var _abilities: Dictionary[StringName, BossAbility] = {}
var _active_ability: BossAbility
var _gap_left: float = 2.0
var _vulnerable_left: float = 0.0
var _seed_value: int = 1
var _active: bool = false
var _cooldowns: Dictionary[StringName, float] = {}


func register_ability(ability: BossAbility) -> void:
	_abilities[ability.id] = ability


func start_fight(
	boss: ChaserEnemy, boss_profile: BossProfile, seed_value: int, start_act: int = 0
) -> void:
	_boss = boss
	profile = boss_profile
	_seed_value = seed_value
	_active = true
	_active_ability = null
	_cooldowns.clear()
	_vulnerable_left = 0.0
	_gap_left = profile.base_gap
	act_machine.configure(profile.thresholds_array(), profile.target_length)
	act_machine.act_index = clampi(start_act, 0, profile.act_thresholds.size())
	_setup_damage_gate()
	_refill_bag_for_act()
	_publish(_make_event(BossEvents.Kind.FIGHT_START))


func end_fight() -> void:
	if not _active:
		return
	if _active_ability != null:
		_active_ability.cancel(_context())
		_active_ability = null
	if _boss != null and is_instance_valid(_boss):
		_boss.anchored = false
	if _boss_health != null and is_instance_valid(_boss_health):
		_boss_health.damage_filter = Callable()
	_active = false
	_publish(_make_event(BossEvents.Kind.FIGHT_END))


func set_vulnerable(seconds: float) -> void:
	_vulnerable_left = maxf(_vulnerable_left, seconds)
	damage_gate.vulnerable_multiplier = 1.5 if _vulnerable_left > 0.0 else 1.0
	var ev: BossEvents.EventData = _make_event(BossEvents.Kind.VULNERABLE)
	ev.duration = _vulnerable_left
	_publish(ev)


func build_snapshot_event() -> BossEvents.EventData:
	var ev: BossEvents.EventData = _make_event(BossEvents.Kind.SNAPSHOT)
	ev.ability_id = (
		_active_ability.wire_id if _active_ability != null else BossEvents.AbilityWire.NONE
	)
	ev.value_a = damage_gate.shield_hp
	ev.value_b = damage_gate.shield_max_hp
	return ev


func sync_late_joiner(peer_id: int) -> void:
	if _active:
		BossEvents.send_to(peer_id, build_snapshot_event())


func active_danger_zones() -> Array[Dictionary]:
	if _active_ability == null:
		return []
	return _active_ability.danger_zones()


func _physics_process(delta: float) -> void:
	if not _active or not multiplayer.is_server():
		return
	if _boss == null or not is_instance_valid(_boss) or _boss_health.is_dead():
		end_fight()
		return
	_step_timers(delta)
	_step_act_and_abilities(delta)


func _step_timers(delta: float) -> void:
	act_machine.step(delta)
	for key in _cooldowns.keys():
		_cooldowns[key] = maxf(_cooldowns[key] - delta, 0.0)
	if _vulnerable_left > 0.0:
		_vulnerable_left = maxf(_vulnerable_left - delta, 0.0)
		if _vulnerable_left <= 0.0:
			damage_gate.vulnerable_multiplier = 1.0
	if damage_gate.step_shield(delta):
		_on_shield_broken()


func _step_act_and_abilities(delta: float) -> void:
	if _active_ability != null:
		if not _active_ability.step(_context(), delta):
			_finish_ability()
		return
	if act_machine.try_advance(_boss_health.current_health, _boss_health.max_health, false):
		_refill_bag_for_act()
		_publish(_make_event(BossEvents.Kind.ACT_CHANGED))
	_gap_left -= delta
	if _gap_left <= 0.0:
		_try_start_next_ability()


func _try_start_next_ability() -> void:
	var picked: StringName = ability_bag.draw()
	if picked.is_empty() or not _abilities.has(picked):
		_gap_left = 0.5
		return
	if _cooldowns.get(picked, 0.0) > 0.0:
		_gap_left = 0.25
		return
	_active_ability = _abilities[picked]
	if _active_ability.roots_boss:
		_boss.anchored = true
	var ev: BossEvents.EventData = _active_ability.start(_context())
	ev.kind = BossEvents.Kind.CAST_START
	ev.boss_id = profile.boss_id
	ev.act_index = act_machine.act_index
	ev.ability_id = _active_ability.wire_id
	ev.start_tick = NetworkManager.clock.tick
	_publish(ev)


func _finish_ability() -> void:
	var finished: BossAbility = _active_ability
	_active_ability = null
	if finished.roots_boss and is_instance_valid(_boss):
		_boss.anchored = false
	_cooldowns[finished.id] = finished.cooldown
	var final_act: bool = act_machine.act_index >= profile.act_thresholds.size()
	var base: float = profile.final_act_gap if final_act else profile.base_gap
	_gap_left = base * act_machine.gap_multiplier()
	var ev: BossEvents.EventData = _make_event(BossEvents.Kind.CAST_END)
	ev.ability_id = finished.wire_id
	_publish(ev)


func _on_shield_broken() -> void:
	var ev: BossEvents.EventData = _make_event(BossEvents.Kind.SHIELD_STATE)
	ev.value_a = 0
	ev.value_b = damage_gate.shield_max_hp
	_publish(ev)
	set_vulnerable(4.0)


func _setup_damage_gate() -> void:
	_boss_health = _boss.get_node("HealthComponent") as HealthComponent
	damage_gate.act_machine = act_machine
	damage_gate.max_health = _boss_health.max_health
	damage_gate.current_health_getter = func() -> int: return _boss_health.current_health
	damage_gate.act_locked_getter = func() -> bool:
		return _active_ability != null or act_machine.act_elapsed < ActMachine.MIN_ACT_SECONDS
	_boss_health.damage_filter = func(s: int, src: int, dt: int, orig: int) -> int:
		return damage_gate.filter_damage(s, src, dt, orig, _boss_health.damage_taken_multiplier)


func _refill_bag_for_act() -> void:
	var pool: Array[StringName] = profile.abilities_for_act(act_machine.act_index)
	ability_bag.configure(pool, _seed_value + act_machine.act_index * 997)


func _context() -> Dictionary:
	return {"boss": _boss, "director": self, "profile": profile, "act": act_machine.act_index}


func _make_event(kind: int) -> BossEvents.EventData:
	var ev := BossEvents.EventData.new()
	ev.kind = kind
	ev.boss_id = profile.boss_id if profile != null else 0
	ev.act_index = act_machine.act_index
	ev.start_tick = NetworkManager.clock.tick
	ev.origin = (
		_boss.global_position if _boss != null and is_instance_valid(_boss) else Vector2.ZERO
	)
	return ev


func _publish(ev: BossEvents.EventData) -> void:
	if stage != null:
		stage.apply_event(ev)
	BossEvents.broadcast(ev)
