class_name EconomyModel
extends RefCounted
## Credits and Cores a paper team earns for one wave, with the match's own rules: each enemy's
## bounty to its killer (split by kill share, TeamPower.kill_shares), the clear bonus and
## Interest to everyone standing, the early-call bonus, and Cores (PathRules). What pets add is
## PetIncome. Amounts are averages: a player standing 85% of the time gets 85% of the clear bonus.


## Pays `players` for clearing `wave` with strength `team`. `boss`: the wave had a boss.
## `called_early`: the team called the next wave early during this one.
static func pay_wave(
	players: Array[SimPlayer],
	team: TeamPower,
	wave: WaveReport.Row,
	boss: bool,
	called_early: bool,
	settings: MatchSettings,
	model: ProgressionModel
) -> void:
	var shares: PackedFloat32Array = team.kill_shares(model.kill_share_power)
	var clear: float = settings.wave_clear_bonus + settings.wave_clear_bonus_per_wave * wave.wave
	var banker: SimPlayer = PetIncome.best_banker(players)
	var bounty: float = wave.bounty
	if banker != null:
		var data := banker.pet() as BankerData
		bounty *= 1.0 + BankerRules.team_bounty_bonus(data, banker.pet_tier)
		clear *= 1.0 + BankerRules.team_clear_bonus(data, banker.pet_tier)
	var paid := PackedFloat32Array()
	for i in players.size():
		var player: SimPlayer = players[i]
		player.start_wave(shares[i])
		var standing: float = PlayerPower.standing(player, model)
		player.earn(SimPlayer.BOUNTY, bounty * shares[i] * player.path_mods().bounty_multiplier)
		player.earn(SimPlayer.CLEAR, clear * standing)
		player.earn(SimPlayer.BOUNTY, _proc_credits(player, wave, model))
		if called_early:
			var seconds: float = settings.break_seconds
			var early: int = EarlyCall.bonus(roundi(model.early_call_alive), seconds, settings)
			player.earn(SimPlayer.EARLY, early * standing)
		paid.append(PetIncome.interest(player, banker, player.credits, settings) * standing)
		player.earn(SimPlayer.INTEREST, paid[i])
	PetIncome.after_wave(players, shares, paid, wave, boss, model)


## Credits from the Path's kill procs (Grand Strategist).
static func _proc_credits(
	player: SimPlayer, wave: WaveReport.Row, model: ProgressionModel
) -> float:
	var mods: PathModifiers = player.path_mods()
	if mods.procs.is_empty():
		return 0.0
	return PathProcPower.of(player, mods, player.weapon(), wave, model).credits


## Cores for clearing `wave` (and its boss, if it has one), Banker Core Priority included.
static func pay_cores(
	players: Array[SimPlayer], wave: int, boss: bool, settings: MatchSettings
) -> void:
	var solo: bool = players.size() == 1
	var banker: SimPlayer = PetIncome.best_banker(players)
	for player in players:
		player.path.cores += PathRules.wave_cores(settings, wave, solo)
		if boss:
			player.path.cores += PathRules.boss_cores(settings, player.path_tree, player.path)
		player.path.cores += PetIncome.priority_cores(player, banker, wave, boss)


## Whether a team that calls early calls during `wave` (the next wave must be allowed early).
static func calls_early(team: TeamSetup, wave: int, total: int, settings: MatchSettings) -> bool:
	return (
		team.calls_early
		and EarlyCall.can_call(true, wave, total, true, settings.early_call_last_wave)
	)
