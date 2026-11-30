class_name WizardPowers
extends PetPowerHandler
## Host: The Arcanist (Wizard) abilities — deterministic seeded Arc Resonance, Gravity Frost Rune,
## Tier 3 Prism Conduit (+ Fork A Chain Storm / Fork B Rift Detonator), Sovereign Hex (2 targets),
## and Astral Singularity Tempest.

const RETRY_TICKS: int = 15

var _level: Level
## peer id -> next tick each ability may fire: {"arc", "rune", "hex", "tempest"}.
var _ready_at: Dictionary = {}
## Tempest strikes waiting for their warning to run out: [tick, owner id, enemies].
var _pending: Array[Array] = []
var _dealing: bool = false


func _init(level: Level) -> void:
	_level = level


static func wizard_of(player: Player) -> Array:
	if player == null:
		return [null, 0, 0]
	var loadout: PlayerLoadout = player.get_loadout()
	var data := loadout.pet() as WizardData
	return [data, loadout.pet_tier if data != null else 0, loadout.pet_branch]


func on_enemy_damaged(source: Player, enemy: ChaserEnemy, amount: int, now: int) -> void:
	on_hit(source, enemy, amount, now)


func on_enemy_killed(killer: Player, enemy: ChaserEnemy, now: int) -> void:
	var wizard: Array = wizard_of(killer)
	if _dealing or wizard[0] == null or enemy == null:
		return
	if (
		int(wizard[1]) >= WizardRules.CONDUCTION
		and int(wizard[2]) == 1
		and enemy.status.is_hexed(now)
	):
		_rift_detonate(killer, wizard[0], enemy)


func on_hit(player: Player, enemy: ChaserEnemy, amount: int, now: int) -> void:
	var wizard: Array = wizard_of(player)
	if _dealing or wizard[0] == null or enemy == null:
		return
	var data: WizardData = wizard[0]
	var tier: int = wizard[1]
	var branch: int = wizard[2]
	var timers: Dictionary = _timers(player.peer_id)
	var chance: float = WizardRules.arc_chance(data, tier)
	if tier >= WizardRules.CONDUCTION and branch == 0:
		chance = minf(chance * 2.0, 0.95)
	if now < int(timers["arc"]) or _roll(player.peer_id, enemy.get_instance_id(), now) >= chance:
		return
	var mods: PathModifiers = player.get_loadout().path_mods
	var base_cd: float = 0.15 if tier >= WizardRules.CONDUCTION else data.arc_cooldown
	if tier >= WizardRules.CONDUCTION and branch == 0:
		base_cd *= 0.5
	timers["arc"] = now + _ticks(base_cd * mods.arc_cooldown_multiplier)
	_fire_arc(player, data, tier, enemy, amount, now, mods)


func _fire_arc(
	player: Player,
	data: WizardData,
	tier: int,
	enemy: ChaserEnemy,
	amount: int,
	now: int,
	mods: PathModifiers
) -> void:
	var origin: ChaserEnemy = _hexed_near(enemy, data.arc_radius * 2.0, now)
	var others: Array[ChaserEnemy] = _enemies_except(origin)
	var places: Array[Vector2] = []
	for other in others:
		places.append(other.global_position)
	var jumps: int = (
		WizardRules.arc_jumps(data, tier, origin.status.is_slowed(now)) + mods.extra_arc_jumps
	)
	var radius: float = data.arc_radius * mods.pet_radius_multiplier
	var path := PackedVector2Array([enemy.global_position, origin.global_position])
	for index in WizardRules.chain(origin.global_position, places, jumps, radius):
		var target: ChaserEnemy = others[index]
		var slowed: bool = target.status.is_slowed(now)
		var dmg: int = roundi(
			WizardRules.arc_damage(data, tier, amount, slowed) * mods.pet_damage_multiplier
		)
		_deal(target, maxi(dmg, 1), player.peer_id, data)
		path.append(places[index])
	if path.size() > 2:
		PetEffects.broadcast(PetEffects.Kind.ARC, path, 0.0, 0.25)


func _rift_detonate(player: Player, data: WizardData, dead: ChaserEnemy) -> void:
	var nova_dmg: int = maxi(roundi(dead.max_health() * 0.25), 25)
	for other in _enemies_near(dead.global_position, data.arc_radius * 1.15):
		if other != dead:
			_deal(other, nova_dmg, player.peer_id, data)
	PetEffects.broadcast(
		PetEffects.Kind.HEX,
		PackedVector2Array([dead.global_position]),
		data.arc_radius * 1.15,
		0.45
	)


func tick(players: Array[Player], now: int, auras: PetAuraSystem) -> void:
	for player in players:
		var wizard: Array = wizard_of(player)
		if wizard[0] != null and player.is_alive:
			_cast(player, wizard[0], wizard[1], now)
			if int(wizard[1]) >= WizardRules.HEX:
				auras.add_buff(player.peer_id, 0.0, 0.0, 0.0, 1.0, 1.0, PetAuraSystem.AURA_ARCANIST)
	_strike_due(now)


func clear() -> void:
	_pending.clear()


func _cast(player: Player, data: WizardData, tier: int, now: int) -> void:
	var timers: Dictionary = _timers(player.peer_id)
	var cd: float = player.get_loadout().path_mods.pet_cooldown_multiplier
	var rune: float = WizardRules.rune_interval(data, tier) * cd
	if rune > 0.0 and now >= int(timers["rune"]):
		timers["rune"] = now + (_ticks(rune) if _drop_rune(player, data, now) else RETRY_TICKS)
	var hex: float = WizardRules.hex_interval(data, tier) * cd
	if hex > 0.0 and now >= int(timers["hex"]):
		timers["hex"] = now + (_ticks(hex) if _hex(player, data, now) else RETRY_TICKS)
	var tempest: float = WizardRules.tempest_interval(data, tier) * cd
	if tempest > 0.0 and now >= int(timers["tempest"]):
		var cast: bool = _call_tempest(player, data, now)
		timers["tempest"] = now + (_ticks(tempest) if cast else RETRY_TICKS)


func _drop_rune(player: Player, data: WizardData, now: int) -> bool:
	var near: Array[ChaserEnemy] = _enemies_near(player.global_position, data.rune_reach)
	if near.is_empty():
		return false
	var places: Array[Vector2] = []
	for enemy in near:
		places.append(enemy.global_position)
	var at: Vector2 = WizardRules.densest(places, data.rune_radius)
	for enemy in _enemies_near(at, data.rune_radius):
		enemy.status.slow(data.rune_slow, now + _ticks(data.rune_seconds), now)
		var pull: Vector2 = enemy.global_position.direction_to(at) * 24.0
		enemy.global_position += pull
	PetEffects.broadcast(
		PetEffects.Kind.RUNE, PackedVector2Array([at]), data.rune_radius, data.rune_seconds
	)
	return true


func _hex(player: Player, data: WizardData, now: int) -> bool:
	var near: Array[ChaserEnemy] = _enemies_near(player.global_position, data.hex_reach)
	if near.is_empty():
		return false
	near.sort_custom(
		func(a: ChaserEnemy, b: ChaserEnemy) -> bool:
			if a.enemy_data.is_boss() != b.enemy_data.is_boss():
				return a.enemy_data.is_boss()
			return a.max_health() > b.max_health()
	)
	var pts := PackedVector2Array()
	for target in near.slice(0, 2):
		target.status.hex(data.hex_bonus, now + _ticks(data.hex_seconds), now)
		pts.append(target.global_position)
	PetEffects.broadcast(PetEffects.Kind.HEX, pts, 36.0)
	return true


func _call_tempest(player: Player, data: WizardData, now: int) -> bool:
	var near: Array[ChaserEnemy] = _enemies_near(player.global_position, data.tempest_reach)
	if near.is_empty():
		return false
	near.sort_custom(
		func(a: ChaserEnemy, b: ChaserEnemy) -> bool:
			return hash([a.get_instance_id(), now]) < hash([b.get_instance_id(), now])
	)
	var struck: Array[ChaserEnemy] = near.slice(0, data.tempest_bolts)
	var places := PackedVector2Array()
	for enemy in struck:
		places.append(enemy.global_position)
	PetEffects.broadcast(PetEffects.Kind.TEMPEST_WARNING, places, 30.0, data.tempest_warning)
	_pending.append([now + _ticks(data.tempest_warning), player.peer_id, struck])
	return true


func _strike_due(now: int) -> void:
	var still: Array[Array] = []
	for strike in _pending:
		if now < int(strike[0]):
			still.append(strike)
			continue
		var owner: Player = _level.player(int(strike[1]))
		var wizard: Array = wizard_of(owner)
		if wizard[0] == null:
			continue
		for enemy in still_standing(strike[2]):
			var boss: bool = enemy.enemy_data.is_boss()
			var damage: int = WizardRules.tempest_damage(wizard[0], enemy.max_health(), boss)
			_deal(enemy, damage, int(strike[1]), wizard[0], HitOrigin.Type.PET_PERCENT)
			var sky: Vector2 = enemy.global_position + Vector2(0, -220)
			PetEffects.broadcast(
				PetEffects.Kind.ARC, PackedVector2Array([sky, enemy.global_position]), 0.0, 0.3
			)
	_pending = still


static func still_standing(marked: Array) -> Array[ChaserEnemy]:
	var standing: Array[ChaserEnemy] = []
	for enemy: Variant in marked:
		if is_instance_valid(enemy) and not (enemy as Node).is_queued_for_deletion():
			standing.append(enemy as ChaserEnemy)
	return standing


func _deal(
	enemy: ChaserEnemy,
	damage: int,
	owner_id: int,
	data: WizardData,
	origin: int = HitOrigin.Type.PET
) -> void:
	_dealing = true
	enemy.hitbox().hit(damage, owner_id, Vector2.ZERO, data.damage_type, Vector2.ZERO, origin)
	_dealing = false


func _hexed_near(enemy: ChaserEnemy, reach: float, now: int) -> ChaserEnemy:
	for other in _enemies_near(enemy.global_position, reach):
		if other.status.is_hexed(now):
			return other
	return enemy


func _enemies_near(at: Vector2, reach: float) -> Array[ChaserEnemy]:
	var found: Array[ChaserEnemy] = []
	for other in _enemies_except(null):
		if other.global_position.distance_to(at) <= reach:
			found.append(other)
	return found


func _enemies_except(skip: ChaserEnemy) -> Array[ChaserEnemy]:
	var found: Array[ChaserEnemy] = []
	for node in _level.get_tree().get_nodes_in_group(Groups.ENEMIES):
		var enemy := node as ChaserEnemy
		if enemy != null and enemy != skip and not enemy.is_queued_for_deletion():
			found.append(enemy)
	return found


func _timers(peer_id: int) -> Dictionary:
	if not _ready_at.has(peer_id):
		_ready_at[peer_id] = {"arc": 0, "rune": 0, "hex": 0, "tempest": 0}
	return _ready_at[peer_id]


static func _roll(peer_id: int, target_id: int, now: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([peer_id, target_id, now])
	return rng.randf()


static func _ticks(seconds: float) -> int:
	return roundi(seconds * NetClock.tick_rate())
