class_name SoldierPowers
extends PetPowerHandler
## Host: The Vanguard (Soldier) abilities — immediate Tier 1 Covering Fire, Suppression Rally,
## Tier 3 Twin-Gunship (+ Fork A Breacher / Fork B Warhorn), Overdrive + rockets, and Tier 5
## 3-lane Valkyrie Carpet Airstrike (with PathModifiers.airstrike_kill_reduction wired).

const RETRY_TICKS: int = 15
const SIGHT_CHECKS: int = 3
const PET_OFFSET := Vector2(-30.0, -30.0)

var wave: int = 0

var _level: Level
var _kills_since: Dictionary = {}
var _kill_ticks: Dictionary = {}
## peer_id -> [end_tick, fire_rate, move_bonus, damage_bonus].
var _rallied: Dictionary = {}
var _cover_ready: Dictionary = {}
var _cover_shots: Dictionary = {}
## Airstrikes waiting for warning: [tick, owner_id, from, to].
var _pending: Array[Array] = []


func _init(level: Level) -> void:
	_level = level


static func soldier_of(player: Player) -> Array:
	if player == null:
		return [null, 0, 0]
	var loadout: PlayerLoadout = player.get_loadout()
	var data := loadout.pet() as SoldierData
	return [data, loadout.pet_tier if data != null else 0, loadout.pet_branch]


func on_wave_started(w: int, _planned_health: int) -> void:
	wave = w
	clear()


func on_enemy_killed(killer: Player, _enemy: ChaserEnemy, now: int) -> void:
	on_kill(killer, now)


func on_kill(killer: Player, now: int) -> void:
	var info: Array = soldier_of(killer)
	if info[0] == null:
		return
	var data: SoldierData = info[0]
	var tier: int = info[1]
	var branch: int = info[2]
	var id: int = killer.peer_id
	_kills_since[id] = int(_kills_since.get(id, 0)) + 1
	if SoldierRules.rally_ready(data, tier, int(_kills_since[id])):
		_kills_since[id] = 0
		_rally(killer, data, tier, branch, now)
	var needed: int = maxi(
		data.airstrike_kills - killer.get_loadout().path_mods.airstrike_kill_reduction, 1
	)
	var ticks: Array[int] = []
	ticks.assign(_kill_ticks.get(id, []))
	ticks.append(now)
	_kill_ticks[id] = ticks.slice(-needed)
	if tier >= SoldierRules.AIRSTRIKE and _recent_kills(_kill_ticks[id], data, now) >= needed:
		_kill_ticks[id] = [] as Array[int]
		_call_airstrike(killer, data, now)


func tick(players: Array[Player], now: int, auras: PetAuraSystem) -> void:
	var someone_down: bool = players.any(func(p: Player) -> bool: return p.is_downed())
	for player in players:
		_push_buffs(player, now, someone_down, auras)
		var info: Array = soldier_of(player)
		if info[0] != null and player.is_alive:
			_cover(player, info[0], info[1], info[2], now)
	_strike_due(now)


func clear() -> void:
	_pending.clear()


func _push_buffs(player: Player, now: int, someone_down: bool, auras: PetAuraSystem) -> void:
	var info: Array = soldier_of(player)
	var teammate_down: bool = someone_down and not player.is_downed()
	var damage: float = 0.0
	var move: float = 0.0
	if info[0] != null:
		damage = SoldierRules.damage_bonus(info[0], info[1], teammate_down)
		move = SoldierRules.move_bonus(info[0], info[1], teammate_down)
	var rally: Array = _rallied.get(player.peer_id, [0, 0.0, 0.0, 0.0])
	var active: bool = now < int(rally[0])
	var fire: float = float(rally[1]) if active else 0.0
	if active:
		move += float(rally[2])
		damage += float(rally[3])
	var flag: int = PetAuraSystem.AURA_VANGUARD if active else 0
	if fire > 0.0 or move > 0.0 or damage > 0.0 or flag != 0:
		auras.add_buff(player.peer_id, fire, move, damage, 1.0, 1.0, flag)


func _rally(owner: Player, data: SoldierData, tier: int, branch: int, now: int) -> void:
	var mods: PathModifiers = owner.get_loadout().path_mods
	var warhorn: bool = tier >= SoldierRules.COVER and branch == 1
	var seconds: float = (
		(data.rally_seconds + mods.rally_duration_bonus) * (2.0 if warhorn else 1.0)
	)
	var until: int = now + roundi(seconds * NetClock.tick_rate())
	var fire_bonus: float = SoldierRules.rally_fire_rate(data, tier)
	var move_bonus: float = 0.15 if warhorn else 0.0
	var dmg_bonus: float = 0.30 if tier >= SoldierRules.AIRSTRIKE else 0.0
	var places := PackedVector2Array()
	for player in _level.players():
		if not player.is_alive or (player == owner and not SoldierRules.rally_includes_owner(tier)):
			continue
		if (
			not warhorn
			and player.global_position.distance_to(owner.global_position) > data.rally_reach
		):
			continue
		var old: Array = _rallied.get(player.peer_id, [0, 0.0, 0.0, 0.0])
		_rallied[player.peer_id] = [
			maxi(int(old[0]), until),
			maxf(float(old[1]), fire_bonus),
			maxf(float(old[2]), move_bonus),
			maxf(float(old[3]), dmg_bonus),
		]
		places.append(player.global_position)
	if not places.is_empty():
		PetEffects.broadcast(PetEffects.Kind.RALLY, places, 34.0, 0.6)


func _cover(player: Player, data: SoldierData, tier: int, branch: int, now: int) -> void:
	if tier < SoldierRules.DRILL or now < int(_cover_ready.get(player.peer_id, 0)):
		return
	var target: ChaserEnemy = _nearest_enemy(player, data.cover_reach)
	if target == null:
		_cover_ready[player.peer_id] = now + RETRY_TICKS
		return
	var mods: PathModifiers = player.get_loadout().path_mods
	var interval: float = data.cover_interval * mods.pet_cooldown_multiplier
	_cover_ready[player.peer_id] = now + roundi(interval * NetClock.tick_rate())
	var gun: int = player.get_loadout().weapon.weapon_data.damage
	var bursts: int = 2 if tier >= SoldierRules.COVER else 1
	var dmg_type: DamageType.Type = (
		DamageType.Type.PIERCE if tier >= SoldierRules.COVER and branch == 0 else data.damage_type
	)
	var base: int = maxi(roundi(gun * data.cover_damage_share), maxi(data.cover_min_damage, 1))
	if tier >= SoldierRules.COVER and branch == 0 and target.enemy_data.is_boss():
		base = roundi(base * 1.5)
	var damage: int = maxi(roundi(base * mods.pet_damage_multiplier), 1)
	var shots: int = int(_cover_shots.get(player.peer_id, 0)) + 1
	_cover_shots[player.peer_id] = shots
	for _i in bursts:
		if not target.is_queued_for_deletion():
			target.hitbox().hit(
				damage, player.peer_id, Vector2.ZERO, dmg_type, Vector2.ZERO, PET_HIT_ORIGIN
			)
	if tier >= SoldierRules.LAST_STAND and shots % 3 == 0:
		_micro_rocket(player, target.global_position, damage)
	var muzzle: Vector2 = player.global_position + PET_OFFSET
	PetEffects.broadcast(
		PetEffects.Kind.TRACER, PackedVector2Array([muzzle, target.global_position]), 2.5, 0.12
	)


func _micro_rocket(player: Player, at: Vector2, damage: int) -> void:
	for node in _level.get_tree().get_nodes_in_group(Groups.ENEMIES):
		var enemy := node as ChaserEnemy
		if enemy != null and not enemy.is_queued_for_deletion():
			if enemy.global_position.distance_to(at) <= 85.0:
				enemy.hitbox().hit(
					damage,
					player.peer_id,
					Vector2.ZERO,
					DamageType.Type.BLAST,
					Vector2.ZERO,
					PET_HIT_ORIGIN
				)


func _call_airstrike(owner: Player, data: SoldierData, now: int) -> void:
	var places: Array[Vector2] = []
	for node in _level.get_tree().get_nodes_in_group(Groups.ENEMIES):
		var enemy := node as ChaserEnemy
		if (
			enemy != null
			and enemy.global_position.distance_to(owner.global_position) < data.airstrike_length
		):
			places.append(enemy.global_position)
	var toward: Vector2 = WizardRules.densest(places, data.airstrike_width * 2.0)
	var dir: Vector2 = Vector2.from_angle(owner.aim)
	if toward != Vector2.INF and not toward.is_equal_approx(owner.global_position):
		dir = owner.global_position.direction_to(toward)
	var perp: Vector2 = dir.orthogonal() * (data.airstrike_width * 1.3)
	var due: int = now + roundi(data.airstrike_warning * NetClock.tick_rate())
	for lane in [-1.0, 0.0, 1.0]:
		var from: Vector2 = owner.global_position + dir * 60.0 + perp * lane
		var to: Vector2 = from + dir * data.airstrike_length
		PetEffects.broadcast(
			PetEffects.Kind.STRIKE_WARNING,
			PackedVector2Array([from, to]),
			data.airstrike_width,
			data.airstrike_warning
		)
		_pending.append([due, owner.peer_id, from, to])


func _strike_due(now: int) -> void:
	var still: Array[Array] = []
	for strike in _pending:
		if now < int(strike[0]):
			still.append(strike)
			continue
		var info: Array = soldier_of(_level.player(int(strike[1])))
		if info[0] == null:
			continue
		var data: SoldierData = info[0]
		PetEffects.broadcast(
			PetEffects.Kind.STRIKE,
			PackedVector2Array([strike[2], strike[3]]),
			data.airstrike_width,
			0.4
		)
		for node in _level.get_tree().get_nodes_in_group(Groups.ENEMIES):
			var enemy := node as ChaserEnemy
			if enemy == null or enemy.is_queued_for_deletion():
				continue
			if SoldierRules.under_strike(
				enemy.global_position, strike[2], strike[3], data.airstrike_width
			):
				var damage: int = SoldierRules.airstrike_damage(
					data, wave, enemy.enemy_data.is_boss()
				)
				enemy.hitbox().hit(
					damage,
					int(strike[1]),
					Vector2.ZERO,
					data.damage_type,
					Vector2.ZERO,
					PET_HIT_ORIGIN
				)
	_pending = still


func _nearest_enemy(player: Player, reach: float) -> ChaserEnemy:
	var near: Array[ChaserEnemy] = []
	for node in _level.get_tree().get_nodes_in_group(Groups.ENEMIES):
		var enemy := node as ChaserEnemy
		if enemy == null or enemy.is_queued_for_deletion():
			continue
		if enemy.global_position.distance_to(player.global_position) <= reach:
			near.append(enemy)
	var from: Vector2 = player.global_position
	near.sort_custom(
		func(a: ChaserEnemy, b: ChaserEnemy) -> bool:
			return (
				a.global_position.distance_squared_to(from)
				< b.global_position.distance_squared_to(from)
			)
	)
	for enemy in near.slice(0, SIGHT_CHECKS):
		if _clear_line(from, enemy.global_position):
			return enemy
	return null


func _clear_line(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, Bullet.WORLD_MASK)
	return _level.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


static func _recent_kills(kill_ticks: Array[int], data: SoldierData, now: int) -> int:
	var window: int = roundi(data.airstrike_window * NetClock.tick_rate())
	var recent: int = 0
	for t in kill_ticks:
		if now - t <= window:
			recent += 1
	return recent
