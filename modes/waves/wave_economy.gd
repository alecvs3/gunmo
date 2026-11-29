class_name WaveEconomy
extends RefCounted
## Host: credits and Path Cores paid in a Waves match — starting kit, enemy bounties,
## wave-clear bonuses, interest on held credits, and early-call bonuses.


## Starting credits and default weapon (new players, and everyone on restart).
static func give_starting_kit(player: Player, settings: MatchSettings) -> void:
	player.get_wallet().set_credits(settings.starting_credits)
	player.get_loadout().reset()


## Wave cleared normally: clear bonus, interest, Path Cores, and each player's break step.
static func pay_wave_bonus(players: Array[Player], wave: int, settings: MatchSettings) -> void:
	_pay_clear_and_interest(players, wave, settings)
	WavePath.pay_wave(players, settings, wave)
	WavePath.start_break(players)


## Next wave called early: the called-away wave's clear bonus and interest, the early-call
## bonus for enemies still alive, and that wave's Path Cores.
static func pay_early_call(
	players: Array[Player],
	prev_wave: int,
	current_wave: int,
	alive_count: int,
	settings: MatchSettings
) -> void:
	_pay_clear_and_interest(players, prev_wave, settings)
	var bonus: int = EarlyCall.bonus(alive_count, settings.break_seconds, settings)
	for player in players:
		if player.is_alive:
			player.get_wallet().add(bonus)
	NetLog.write("wave %d called early: +%d credits each" % [current_wave, bonus])
	WavePath.pay_wave(players, settings, prev_wave)


## Enemy killed: credits the kill and bounty to the killer, and pays boss Cores to the team.
static func on_enemy_killed(
	level: Level, enemy: Node2D, killer_peer_id: int, settings: MatchSettings
) -> void:
	var killer: Player = level.player(killer_peer_id)
	if killer == null:
		return
	killer.get_score().kills += 1
	var chaser := enemy as ChaserEnemy
	if chaser != null:
		killer.get_wallet().add(chaser.enemy_data.bounty)
		if chaser.enemy_data.is_boss():
			WavePath.pay_boss(level.players(), settings)


static func _pay_clear_and_interest(
	players: Array[Player], wave: int, settings: MatchSettings
) -> void:
	var bonus: int = settings.wave_clear_bonus + settings.wave_clear_bonus_per_wave * wave
	for player in players:
		if player.is_alive:
			player.get_wallet().add(bonus)
	_pay_interest(players, wave, settings)


static func _pay_interest(players: Array[Player], wave: int, settings: MatchSettings) -> void:
	var paid: int = 0
	for player in players:
		if player.is_alive:
			var wallet: WalletComponent = player.get_wallet()
			var interest: int = Interest.amount(wallet.credits, settings)
			wallet.add(interest)
			paid += interest
	if paid > 0:
		NetLog.write("wave %d interest: +%d credits in all" % [wave, paid])
