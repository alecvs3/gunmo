class_name BankerPowers
extends PetPowerHandler
## Host: The Banker's economy, Core-priority, interest, dividend, and Gilded Barrage abilities.

const RETRY_TICKS: int = 20

var _level: Level
## enemy instance_id -> [banker_peer_id, expire_tick].
var _marked: Dictionary = {}
## peer_id -> next tick to cast mark / barrage.
var _mark_ready: Dictionary = {}
var _barrage_ready: Dictionary = {}
## peer_id -> kills toward Core Siphon; peer_id -> cumulative interest toward T5 Team Core.
var _siphon_kills: Dictionary = {}
var _interest_bank: Dictionary = {}


func _init(level: Level) -> void:
	_level = level


static func banker_of(player: Player) -> Array:
	if player == null:
		return [null, 0, 0]
	var loadout: PlayerLoadout = player.get_loadout()
	var data := loadout.pet() as BankerData
	return [data, loadout.pet_tier if data != null else 0, loadout.pet_branch]


static func best_team_banker(players: Array[Player]) -> Array:
	var best: Array = [null, 0, 0, null]
	for player in players:
		if not player.is_alive:
			continue
		var info: Array = banker_of(player)
		if info[0] != null and int(info[1]) > int(best[1]):
			best = [info[0], info[1], info[2], player]
	return best


func clear() -> void:
	_marked.clear()


func tick(players: Array[Player], now: int, auras: PetAuraSystem) -> void:
	_prune_marks(now)
	var team_best: Array = best_team_banker(players)
	for player in players:
		_apply_auras(player, team_best, auras)
		var info: Array = banker_of(player)
		if info[0] == null or not player.is_alive:
			continue
		_tick_mark(player, info[0], info[1], now)
		if int(info[1]) >= BankerRules.MIDAS:
			_tick_barrage(player, info[0], now)


func _apply_auras(player: Player, team_best: Array, auras: PetAuraSystem) -> void:
	var info: Array = banker_of(player)
	var dmg_bonus: float = 0.0
	if info[0] != null:
		dmg_bonus = BankerRules.bullion_damage_bonus(
			info[0], info[1], info[2], player.get_wallet().credits
		)
	var team_discount: float = 1.0
	var flag: int = 0
	if team_best[0] != null and int(team_best[1]) >= BankerRules.DIVIDEND:
		flag = PetAuraSystem.AURA_BANKER
		if team_best[3] != player:
			team_discount = BankerRules.team_shop_discount(team_best[0], team_best[1])
	if dmg_bonus > 0.0 or team_discount < 1.0 or flag != 0:
		auras.add_buff(player.peer_id, 0.0, 0.0, dmg_bonus, 1.0, team_discount, flag)


func modify_bounty(
	killer: Player, players: Array[Player], enemy: ChaserEnemy, base_bounty: int
) -> int:
	var bonus_mult: float = 1.0
	var team_best: Array = best_team_banker(players)
	if team_best[0] != null:
		bonus_mult += BankerRules.team_bounty_bonus(team_best[0], team_best[1])
	var total: int = roundi(base_bounty * bonus_mult)
	var eid: int = enemy.get_instance_id()
	if _marked.has(eid):
		var mark: Array = _marked[eid]
		_marked.erase(eid)
		var banker: Player = _level.player(int(mark[0]))
		var b_info: Array = banker_of(banker)
		if b_info[0] != null:
			var extra: int = maxi(
				roundi(base_bounty * (b_info[0] as BankerData).mark_bounty_bonus), 1
			)
			if banker == killer:
				total += extra
			else:
				total += roundi(extra * 0.6)
				banker.get_wallet().add(maxi(roundi(extra * 0.4), 1))
			_advance_siphon(banker, b_info[0], b_info[1], 3)
			PetEffects.broadcast(
				PetEffects.Kind.COIN_BURST, PackedVector2Array([enemy.global_position]), 28.0, 0.45
			)
	return total


func on_enemy_killed(killer: Player, enemy: ChaserEnemy, _now: int) -> void:
	var info: Array = banker_of(killer)
	if info[0] != null and int(info[1]) >= BankerRules.DIVIDEND:
		var weight: int = 5 if enemy.enemy_data.is_boss() else 1
		_advance_siphon(killer, info[0], info[1], weight)


func modify_interest(
	player: Player,
	players: Array[Player],
	credits: int,
	settings: MatchSettings,
	base_interest: int
) -> int:
	if settings.interest_step <= 0 or settings.interest_per_step <= 0:
		return base_interest
	var loadout: PlayerLoadout = player.get_loadout()
	var rate: int = settings.interest_per_step + loadout.pet_mods.interest_rate_bonus
	var cap: int = (
		settings.interest_cap
		+ loadout.path_mods.extra_interest_cap
		+ loadout.pet_mods.interest_cap_bonus
	)
	var team_best: Array = best_team_banker(players)
	if team_best[0] != null and team_best[3] != player:
		cap += BankerRules.team_interest_cap(team_best[0], team_best[1], team_best[2])
	var steps: int = credits / settings.interest_step
	var earned: int = mini(steps * rate, cap)
	_on_interest_paid(player, players, earned)
	return earned


func on_wave_cleared(players: Array[Player], settings: MatchSettings, wave: int) -> void:
	var team_best: Array = best_team_banker(players)
	if team_best[0] == null:
		return
	var clear_bonus: float = BankerRules.team_clear_bonus(team_best[0], team_best[1])
	if clear_bonus <= 0.0:
		return
	var base_clear: int = settings.wave_clear_bonus + settings.wave_clear_bonus_per_wave * wave
	var extra: int = maxi(roundi(base_clear * clear_bonus), 1)
	var points := PackedVector2Array()
	for player in players:
		if player.is_alive:
			player.get_wallet().add(extra)
			points.append(player.global_position)
	if not points.is_empty():
		PetEffects.broadcast(PetEffects.Kind.DIVIDEND_RING, points, 44.0, 0.7)


func bonus_wave_cores(player: Player, players: Array[Player], wave: int) -> int:
	var team_best: Array = best_team_banker(players)
	if team_best[0] == null or int(team_best[1]) < BankerRules.MINT:
		return 0
	var data: BankerData = team_best[0]
	if wave > 0 and wave % maxi(data.core_wave_cadence, 1) == 0:
		return 1
	var info: Array = banker_of(player)
	if info[0] != null and wave > 0 and wave % 5 == 0:
		return 1
	return 0


func bonus_boss_cores(_player: Player, players: Array[Player]) -> int:
	var team_best: Array = best_team_banker(players)
	if team_best[0] != null and int(team_best[1]) >= BankerRules.MINT:
		return 1
	return 0


func _on_interest_paid(player: Player, players: Array[Player], earned: int) -> void:
	if earned <= 0:
		return
	var info: Array = banker_of(player)
	if info[0] == null:
		return
	var data: BankerData = info[0]
	var tier: int = info[1]
	var branch: int = info[2]
	PetEffects.broadcast(
		PetEffects.Kind.VAULT_BURST, PackedVector2Array([player.global_position]), 58.0, 0.75
	)
	if tier >= BankerRules.MINT and branch == 1:
		var div: int = maxi(roundi(earned * data.team_interest_dividend_fork_b), 1)
		for ally in players:
			if ally != player and ally.is_alive:
				ally.get_wallet().add(div)
	if tier >= BankerRules.MIDAS:
		var banked: int = int(_interest_bank.get(player.peer_id, 0)) + earned
		var minted: int = banked / maxi(data.interest_per_team_core, 100)
		_interest_bank[player.peer_id] = banked % maxi(data.interest_per_team_core, 100)
		if minted > 0:
			for ally in players:
				ally.get_loadout().path.cores = mini(ally.get_loadout().path.cores + minted, 255)


func _advance_siphon(banker: Player, data: BankerData, tier: int, amount: int) -> void:
	if tier < BankerRules.DIVIDEND:
		return
	var count: int = int(_siphon_kills.get(banker.peer_id, 0)) + amount
	var needed: int = maxi(data.core_siphon_kills, 5)
	if count >= needed:
		_siphon_kills[banker.peer_id] = count - needed
		banker.get_loadout().path.cores = mini(banker.get_loadout().path.cores + 1, 255)
		PetEffects.broadcast(
			PetEffects.Kind.VAULT_BURST, PackedVector2Array([banker.global_position]), 40.0, 0.6
		)
	else:
		_siphon_kills[banker.peer_id] = count


func _tick_mark(player: Player, data: BankerData, tier: int, now: int) -> void:
	if now < int(_mark_ready.get(player.peer_id, 0)):
		return
	var interval: float = (
		BankerRules.mark_interval(data, tier)
		* player.get_loadout().path_mods.pet_cooldown_multiplier
	)
	var targets: Array[ChaserEnemy] = _richest_enemies(BankerRules.mark_count(data, tier))
	if targets.is_empty():
		_mark_ready[player.peer_id] = now + RETRY_TICKS
		return
	_mark_ready[player.peer_id] = now + roundi(interval * NetClock.tick_rate())
	var expire: int = now + roundi(8.0 * NetClock.tick_rate())
	var pts := PackedVector2Array()
	for enemy in targets:
		_marked[enemy.get_instance_id()] = [player.peer_id, expire]
		if tier >= BankerRules.ARSENAL:
			enemy.status.hex(data.mark_damage_bonus_t4, expire, now)
		pts.append(enemy.global_position)
	PetEffects.broadcast(PetEffects.Kind.COIN_BURST, pts, 32.0, 0.65)


func _tick_barrage(player: Player, data: BankerData, now: int) -> void:
	if now < int(_barrage_ready.get(player.peer_id, 0)):
		return
	var enemies: Array[ChaserEnemy] = _all_enemies()
	if enemies.is_empty():
		_barrage_ready[player.peer_id] = now + RETRY_TICKS
		return
	var places: Array[Vector2] = []
	for e in enemies:
		places.append(e.global_position)
	var at: Vector2 = WizardRules.densest(places, data.barrage_radius)
	if at == Vector2.INF:
		return
	var cd: float = data.barrage_interval * player.get_loadout().path_mods.pet_cooldown_multiplier
	_barrage_ready[player.peer_id] = now + roundi(cd * NetClock.tick_rate())
	var credits: int = player.get_wallet().credits
	for e in enemies:
		if e.global_position.distance_to(at) <= data.barrage_radius:
			var dmg: int = BankerRules.barrage_damage(data, credits, e.enemy_data.is_boss())
			e.hitbox().hit(
				dmg,
				player.peer_id,
				Vector2.ZERO,
				data.damage_type,
				Vector2.ZERO,
				HitOrigin.Type.PET
			)
			if e.is_queued_for_deletion():
				player.get_wallet().add(
					roundi(e.enemy_data.bounty * (data.barrage_jackpot_mult - 1.0))
				)
	PetEffects.broadcast(
		PetEffects.Kind.VAULT_BURST, PackedVector2Array([at]), data.barrage_radius, 0.8
	)


func _richest_enemies(count: int) -> Array[ChaserEnemy]:
	var all: Array[ChaserEnemy] = _all_enemies()
	all.sort_custom(
		func(a: ChaserEnemy, b: ChaserEnemy) -> bool:
			return a.enemy_data.bounty > b.enemy_data.bounty
	)
	return all.slice(0, count)


func _all_enemies() -> Array[ChaserEnemy]:
	var found: Array[ChaserEnemy] = []
	for node in _level.get_tree().get_nodes_in_group(Groups.ENEMIES):
		var enemy := node as ChaserEnemy
		if enemy != null and not enemy.is_queued_for_deletion():
			found.append(enemy)
	return found


func _prune_marks(now: int) -> void:
	for eid: int in _marked.keys():
		if now >= int(_marked[eid][1]):
			_marked.erase(eid)
