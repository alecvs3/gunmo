class_name LeviathanPowers
extends PetPowerHandler
## Host: The Leviathan's Soul-Forge stacking, Void Lances, Obliteration Beam, and World-Ender
## Supernova abilities.

const RETRY_TICKS: int = 15
const PET_OFFSET := Vector2(-30.0, -30.0)

var wave: int = 0

var _level: Level
## peer_id -> permanent Soul-Forge stacks for the match.
var _stacks: Dictionary = {}
## peer_id -> kills toward Tier 5 Supernova.
var _nova_kills: Dictionary = {}
## peer_id -> next tick for Void Lance / Obliteration Beam.
var _lance_ready: Dictionary = {}
var _beam_ready: Dictionary = {}


func _init(level: Level) -> void:
	_level = level


static func leviathan_of(player: Player) -> Array:
	if player == null:
		return [null, 0, 0]
	var loadout: PlayerLoadout = player.get_loadout()
	var data := loadout.pet() as LeviathanData
	return [data, loadout.pet_tier if data != null else 0, loadout.pet_branch]


func stacks_of(peer_id: int) -> int:
	return int(_stacks.get(peer_id, 0))


func on_wave_started(w: int, _planned_health: int) -> void:
	wave = w


func on_enemy_killed(killer: Player, enemy: ChaserEnemy, _now: int) -> void:
	var info: Array = leviathan_of(killer)
	if info[0] == null:
		return
	var data: LeviathanData = info[0]
	var tier: int = info[1]
	var id: int = killer.peer_id
	var gain: int = data.forge_boss_stacks if enemy.enemy_data.is_boss() else 1
	_stacks[id] = int(_stacks.get(id, 0)) + gain
	if tier >= LeviathanRules.WORLD_ENDER:
		var kills: int = int(_nova_kills.get(id, 0)) + 1
		if kills >= data.supernova_kills:
			_nova_kills[id] = 0
			_trigger_supernova(killer, data, tier)
		else:
			_nova_kills[id] = kills


func tick(players: Array[Player], now: int, auras: PetAuraSystem) -> void:
	for player in players:
		var info: Array = leviathan_of(player)
		if info[0] == null or not player.is_alive:
			continue
		var data: LeviathanData = info[0]
		var tier: int = info[1]
		var branch: int = info[2]
		var stacks: int = stacks_of(player.peer_id)
		var owner_bonus: float = LeviathanRules.owner_forge_bonus(data, tier, stacks)
		if owner_bonus > 0.0:
			auras.add_buff(player.peer_id, 0.0, 0.0, owner_bonus)
		_tick_lances(player, data, tier, branch, stacks, now)
		if tier >= LeviathanRules.TITAN:
			_tick_beam(player, data, tier, stacks, now)


func _tick_lances(
	player: Player, data: LeviathanData, tier: int, branch: int, stacks: int, now: int
) -> void:
	if now < int(_lance_ready.get(player.peer_id, 0)):
		return
	var near: Array[ChaserEnemy] = _enemies_near(player.global_position, data.lance_reach)
	if near.is_empty():
		_lance_ready[player.peer_id] = now + RETRY_TICKS
		return
	var cd: float = (
		LeviathanRules.lance_interval(data, tier)
		* player.get_loadout().path_mods.pet_cooldown_multiplier
	)
	_lance_ready[player.peer_id] = now + roundi(cd * NetClock.tick_rate())
	var gun_dmg: int = player.get_loadout().weapon.weapon_data.damage
	var pylons: int = LeviathanRules.pylon_count(tier)
	var origin: Vector2 = player.global_position + PET_OFFSET
	var mods: PathModifiers = player.get_loadout().path_mods
	for i in mini(pylons, near.size()):
		_fire_lance(player, data, tier, branch, gun_dmg, stacks, mods, origin, near[i])


func _fire_lance(
	player: Player,
	data: LeviathanData,
	tier: int,
	branch: int,
	gun_dmg: int,
	stacks: int,
	mods: PathModifiers,
	origin: Vector2,
	target: ChaserEnemy
) -> void:
	var hb: HitboxComponent = target.hitbox()
	var dmg_type: DamageType.Type = LeviathanRules.adaptive_damage_type(data, tier, hb)
	var dmg: int = roundi(
		(
			LeviathanRules.lance_damage(
				data, tier, branch, gun_dmg, stacks, target.enemy_data.is_boss()
			)
			* mods.pet_damage_multiplier
		)
	)
	hb.hit(maxi(dmg, 1), player.peer_id, Vector2.ZERO, dmg_type, Vector2.ZERO, PET_HIT_ORIGIN)
	_try_execute(player, data, tier, branch, target, hb, dmg_type)
	if tier >= LeviathanRules.DREADNOUGHT and branch == 1:
		_annihilator_blast(player, data, dmg, target.global_position)
	PetEffects.broadcast(
		PetEffects.Kind.VOID_LANCE, PackedVector2Array([origin, target.global_position]), 4.0, 0.22
	)


func _try_execute(
	player: Player,
	data: LeviathanData,
	tier: int,
	branch: int,
	target: ChaserEnemy,
	hb: HitboxComponent,
	dmg_type: DamageType.Type
) -> void:
	if target.is_queued_for_deletion():
		return
	var should_exec: bool = LeviathanRules.should_execute(
		data,
		tier,
		branch,
		hb.health.current_health,
		target.max_health(),
		target.enemy_data.is_boss()
	)
	if should_exec:
		hb.hit(
			hb.health.current_health + 10,
			player.peer_id,
			Vector2.ZERO,
			dmg_type,
			Vector2.ZERO,
			PET_HIT_ORIGIN
		)


func _annihilator_blast(player: Player, data: LeviathanData, lance_dmg: int, at: Vector2) -> void:
	var blast: int = maxi(roundi(lance_dmg * data.annihilator_blast_share), 1)
	for other in _enemies_near(at, data.annihilator_blast_radius):
		other.hitbox().hit(
			blast,
			player.peer_id,
			Vector2.ZERO,
			DamageType.Type.BLAST,
			Vector2.ZERO,
			HitOrigin.Type.PET
		)


func _tick_beam(player: Player, data: LeviathanData, tier: int, stacks: int, now: int) -> void:
	if now < int(_beam_ready.get(player.peer_id, 0)):
		return
	var near: Array[ChaserEnemy] = _enemies_near(player.global_position, data.beam_length)
	if near.is_empty():
		_beam_ready[player.peer_id] = now + RETRY_TICKS
		return
	var cd: float = data.beam_interval * player.get_loadout().path_mods.pet_cooldown_multiplier
	_beam_ready[player.peer_id] = now + roundi(cd * NetClock.tick_rate())
	var dir: Vector2 = player.global_position.direction_to(near[0].global_position)
	var from: Vector2 = player.global_position + PET_OFFSET
	var to: Vector2 = from + dir * data.beam_length
	var mods: PathModifiers = player.get_loadout().path_mods
	for enemy in near:
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(
			enemy.global_position, from, to
		)
		if closest.distance_to(enemy.global_position) <= data.beam_width:
			var hb: HitboxComponent = enemy.hitbox()
			var dmg_type: DamageType.Type = LeviathanRules.adaptive_damage_type(data, tier, hb)
			var dmg: int = roundi(
				(
					LeviathanRules.beam_damage(data, tier, wave, stacks, enemy.enemy_data.is_boss())
					* mods.pet_damage_multiplier
				)
			)
			hb.hit(
				maxi(dmg, 1),
				player.peer_id,
				dir * 180.0,
				dmg_type,
				Vector2.ZERO,
				HitOrigin.Type.PET
			)
	PetEffects.broadcast(
		PetEffects.Kind.VOID_LANCE, PackedVector2Array([from, to]), data.beam_width * 0.5, 0.55
	)


func _trigger_supernova(player: Player, data: LeviathanData, tier: int) -> void:
	var stacks: int = stacks_of(player.peer_id)
	var mods: PathModifiers = player.get_loadout().path_mods
	for enemy in _enemies_near(player.global_position, data.supernova_radius):
		var dmg: int = roundi(
			(
				LeviathanRules.supernova_damage(data, tier, stacks, enemy.enemy_data.is_boss())
				* mods.pet_damage_multiplier
			)
		)
		enemy.hitbox().hit(
			maxi(dmg, 1),
			player.peer_id,
			Vector2.ZERO,
			DamageType.Type.BLAST,
			Vector2.ZERO,
			HitOrigin.Type.PET
		)
	PetEffects.broadcast(
		PetEffects.Kind.SUPERNOVA,
		PackedVector2Array([player.global_position]),
		data.supernova_radius,
		0.85
	)


func _enemies_near(at: Vector2, reach: float) -> Array[ChaserEnemy]:
	var found: Array[ChaserEnemy] = []
	for node in _level.get_tree().get_nodes_in_group(Groups.ENEMIES):
		var enemy := node as ChaserEnemy
		if enemy != null and not enemy.is_queued_for_deletion():
			if enemy.global_position.distance_to(at) <= reach:
				found.append(enemy)
	found.sort_custom(
		func(a: ChaserEnemy, b: ChaserEnemy) -> bool:
			return (
				a.global_position.distance_squared_to(at)
				< b.global_position.distance_squared_to(at)
			)
	)
	return found
