class_name EconomyModel
extends RefCounted
## Credits and Cores a paper team earns for one wave, with the match's own rules: each enemy's
## bounty to its killer (split by kill share, TeamPower.kill_shares), the clear bonus and
## Interest to everyone standing, the early-call bonus, and Cores (PathRules). Amounts are
## averages: a player standing 85% of the time gets 85% of the clear bonus.


## Pays `players` for clearing `wave` (bounty `bounty`) with strength `team`. `called_early`:
## the team called the next wave early during this one.
static func pay_wave(
	players: Array[SimPlayer],
	team: TeamPower,
	bounty: int,
	wave: int,
	called_early: bool,
	settings: MatchSettings,
	model: ProgressionModel
) -> void:
	var shares: PackedFloat32Array = team.kill_shares(model.kill_share_power)
	var clear: int = settings.wave_clear_bonus + settings.wave_clear_bonus_per_wave * wave
	var team_banker: Array = _best_banker(players)
	var bounty_mult: float = (
		1.0
		+ (
			BankerRules.team_bounty_bonus(team_banker[0], team_banker[1])
			if team_banker[0] != null
			else 0.0
		)
	)
	var clear_mult: float = (
		1.0
		+ (
			BankerRules.team_clear_bonus(team_banker[0], team_banker[1])
			if team_banker[0] != null
			else 0.0
		)
	)
	for i in players.size():
		var player: SimPlayer = players[i]
		var standing: float = PlayerPower.standing(player, model)
		player.earn(SimPlayer.BOUNTY, bounty * shares[i] * bounty_mult)
		player.earn(SimPlayer.CLEAR, clear * clear_mult * standing)
		if called_early:
			var seconds: float = settings.break_seconds
			var early: int = EarlyCall.bonus(roundi(model.early_call_alive), seconds, settings)
			player.earn(SimPlayer.EARLY, early * standing)
		var interest: int = _sim_interest(player, team_banker, settings)
		player.earn(SimPlayer.INTEREST, interest * standing)


## Cores for clearing `wave` (and its boss, if it has one), including Banker Core Priority.
static func pay_cores(
	players: Array[SimPlayer], wave: int, boss: bool, settings: MatchSettings
) -> void:
	var solo: bool = players.size() == 1
	var team_banker: Array = _best_banker(players)
	var banker_mint: bool = team_banker[0] != null and int(team_banker[1]) >= BankerRules.MINT
	for player in players:
		player.path.cores += PathRules.wave_cores(settings, wave, solo)
		if (
			banker_mint
			and wave > 0
			and wave % (team_banker[0] as BankerData).core_wave_cadence == 0
		):
			player.path.cores += 1
		if boss:
			player.path.cores += PathRules.boss_cores(settings, player.path_tree, player.path)
			if banker_mint:
				player.path.cores += 1


static func _best_banker(players: Array[SimPlayer]) -> Array:
	var best: Array = [null, 0, null]
	for p in players:
		var b := p.pet() as BankerData
		if b != null and p.pet_tier > int(best[1]):
			best = [b, p.pet_tier, p]
	return best


static func _sim_interest(player: SimPlayer, team_banker: Array, settings: MatchSettings) -> int:
	if settings.interest_step <= 0 or settings.interest_per_step <= 0:
		return 0
	var pm: PetModifiers = PetModifiers.compile(player.pet(), player.pet_tier, 0)
	var rate: int = settings.interest_per_step + pm.interest_rate_bonus
	var cap: int = (
		settings.interest_cap + player.path_mods().extra_interest_cap + pm.interest_cap_bonus
	)
	if team_banker[0] != null and team_banker[2] != player:
		cap += BankerRules.team_interest_cap(team_banker[0], team_banker[1], 0)
	return mini((floori(player.credits) / settings.interest_step) * rate, cap)


## Whether a team that calls early calls during `wave` (the next wave must be allowed early).
static func calls_early(team: TeamSetup, wave: int, total: int, settings: MatchSettings) -> bool:
	return (
		team.calls_early
		and EarlyCall.can_call(true, wave, total, true, settings.early_call_last_wave)
	)
