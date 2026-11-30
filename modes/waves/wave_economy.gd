class_name WaveEconomy
extends RefCounted
## Host: credits and Path Cores paid in a Waves match — starting kit, enemy bounties,
## wave-clear bonuses, interest on held credits, and early-call bonuses.


## Starting credits and default weapon (new players, and everyone on restart).
static func give_starting_kit(player: Player, settings: MatchSettings) -> void:
	player.get_loadout().reset()
	if settings.rehearsal_boss_id > 0:
		var preset: Dictionary = BossRehearsal.preset_for(settings.rehearsal_boss_id)
		player.get_wallet().set_credits(int(preset["credits"]))
		player.get_loadout().path.cores = int(preset["cores"])
		return
	player.get_wallet().set_credits(settings.starting_credits)


## Wave cleared normally: clear bonus, interest, Path Cores, and each player's break step.
static func pay_wave_bonus(
	players: Array[Player], wave: int, settings: MatchSettings, powers: PetPowers = null
) -> void:
	_pay_clear_and_interest(players, wave, settings, powers)
	WavePath.pay_wave(players, settings, wave, powers)
	WavePath.start_break(players)


## Next wave called early: the called-away wave's clear bonus and interest, the early-call
## bonus for enemies still alive, and that wave's Path Cores.
static func pay_early_call(
	players: Array[Player],
	prev_wave: int,
	current_wave: int,
	alive_count: int,
	settings: MatchSettings,
	powers: PetPowers = null
) -> void:
	_pay_clear_and_interest(players, prev_wave, settings, powers)
	var bonus: int = EarlyCall.bonus(alive_count, settings.break_seconds, settings)
	for player in players:
		if player.is_alive:
			player.get_wallet().add(bonus)
	NetLog.write("wave %d called early: +%d credits each" % [current_wave, bonus])
	WavePath.pay_wave(players, settings, prev_wave, powers)


## Pure: each standing player's equal share of a boss's credit bounty.
static func shared_boss_bounty(total_bounty: int, living_count: int) -> int:
	if total_bounty <= 0 or living_count <= 0:
		return 0
	return maxi(ceili(float(total_bounty) / float(living_count)), 1)


## Enemy killed: credits the kill and bounty to the killer, and pays boss Cores and shared boss
## bounty to standing teammates.
static func on_enemy_killed(
	level: Level,
	enemy: Node2D,
	killer_peer_id: int,
	settings: MatchSettings,
	powers: PetPowers = null
) -> void:
	var chaser := enemy as ChaserEnemy
	var killer: Player = level.player(killer_peer_id)
	if killer != null:
		killer.get_score().kills += 1
	if chaser == null:
		return
	if chaser.enemy_data.is_boss():
		_pay_shared_boss_bounty(level.players(), chaser.enemy_data.bounty)
		WavePath.pay_boss(level.players(), settings, powers)
		return
	if killer != null:
		var mult: float = killer.get_loadout().path_mods.bounty_multiplier
		var base_bounty: int = maxi(roundi(chaser.enemy_data.bounty * mult), 0)
		var paid_bounty: int = (
			powers.modify_bounty(killer, chaser, base_bounty) if powers != null else base_bounty
		)
		killer.get_wallet().add(maxi(paid_bounty, 0))


static func _pay_shared_boss_bounty(players: Array[Player], total_bounty: int) -> void:
	var standing: Array[Player] = []
	for player in players:
		if player.is_alive:
			standing.append(player)
	var share: int = shared_boss_bounty(total_bounty, standing.size())
	if share <= 0:
		return
	for player in standing:
		var mult: float = player.get_loadout().path_mods.bounty_multiplier
		player.get_wallet().add(maxi(roundi(share * mult), 0))


static func _pay_clear_and_interest(
	players: Array[Player], wave: int, settings: MatchSettings, powers: PetPowers = null
) -> void:
	var bonus: int = settings.wave_clear_bonus + settings.wave_clear_bonus_per_wave * wave
	for player in players:
		if player.is_alive:
			player.get_wallet().add(bonus)
	_pay_interest(players, wave, settings, powers)


static func _pay_interest(
	players: Array[Player], wave: int, settings: MatchSettings, powers: PetPowers = null
) -> void:
	var paid: int = 0
	for player in players:
		if player.is_alive:
			var wallet: WalletComponent = player.get_wallet()
			var base: int = _player_interest(player, wallet.credits, settings)
			var interest: int = (
				powers.modify_interest(player, wallet.credits, settings, base)
				if powers != null
				else base
			)
			wallet.add(interest)
			paid += interest
	if paid > 0:
		NetLog.write("wave %d interest: +%d credits in all" % [wave, paid])


static func _player_interest(player: Player, credits: int, settings: MatchSettings) -> int:
	var extra_cap: int = player.get_loadout().path_mods.extra_interest_cap
	if extra_cap <= 0 or settings.interest_step <= 0 or settings.interest_per_step <= 0:
		return Interest.amount(credits, settings)
	var steps: int = credits / settings.interest_step
	return mini(steps * settings.interest_per_step, settings.interest_cap + extra_cap)
