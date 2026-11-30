class_name PetIncome
extends RefCounted
## What pets earn on paper, with the game's own rules (BankerPowers, LeviathanPowers): the
## Banker's Interest, bounties, marks, dividend, Cores and shop discount, and the Leviathan's
## Soul-Forge stacks. `expected()` is the same income as an estimate for the next wave, so
## Buyer can weigh a Banker tier (it pays in credits and Cores, not in power).

## BankerPowers: what a Banker keeps of a mark a teammate kills, the siphon kills a mark counts
## as, and how many more a boss counts as.
const TEAMMATE_MARK_SHARE: float = 0.4
const MARK_SIPHON: float = 3.0
const BOSS_SIPHON_EXTRA: float = 4.0


## The player whose Banker counts for the team (the highest tier), or null.
static func best_banker(players: Array[SimPlayer]) -> SimPlayer:
	var best: SimPlayer = null
	for player in players:
		if player.pet() is BankerData and (best == null or player.pet_tier > best.pet_tier):
			best = player
	return best


## Everyone else shops cheaper next to a tier 4 Banker (call before the break's purchases).
static func set_discounts(players: Array[SimPlayer]) -> void:
	var banker: SimPlayer = best_banker(players)
	for player in players:
		player.discount_aura = 1.0
		if banker != null and banker != player:
			player.discount_aura = BankerRules.team_shop_discount(
				banker.pet() as BankerData, banker.pet_tier
			)


## Interest on `held` credits for `player` (`banker` = the team's best Banker or null).
static func interest(
	player: SimPlayer, banker: SimPlayer, held: float, settings: MatchSettings
) -> int:
	if settings.interest_step <= 0 or settings.interest_per_step <= 0:
		return 0
	var pm: PetModifiers = player.pet_mods()
	var rate: int = settings.interest_per_step + pm.interest_rate_bonus
	var cap: int = (
		settings.interest_cap + player.path_mods().extra_interest_cap + pm.interest_cap_bonus
	)
	if banker != null and banker != player:
		cap += BankerRules.team_interest_cap(
			banker.pet() as BankerData, banker.pet_tier, banker.pet_branch
		)
	return mini(floori(held / settings.interest_step) * rate, cap)


## Enemies of `wave` killed under a Banker's mark.
static func marked_kills(player: SimPlayer, wave: WaveReport.Row, model: ProgressionModel) -> float:
	var data := player.pet() as BankerData
	if data == null:
		return 0.0
	var interval: float = (
		BankerRules.mark_interval(data, player.pet_tier)
		* player.path_mods().pet_cooldown_multiplier
	)
	if interval <= 0.0:
		return 0.0
	var cast: float = model.clear_seconds / interval
	cast *= BankerRules.mark_count(data, player.pet_tier)
	return minf(cast * model.mark_kill_share, wave.enemies)


## Credits a Banker gets from its marks: all of a mark it kills, part of one a teammate does.
static func mark_credits(
	player: SimPlayer, share: float, wave: WaveReport.Row, model: ProgressionModel
) -> float:
	var data := player.pet() as BankerData
	if data == null or wave.enemies <= 0:
		return 0.0
	var each: float = float(wave.bounty) / wave.enemies * data.mark_bounty_bonus
	var kept: float = share + TEAMMATE_MARK_SHARE * (1.0 - share)
	return marked_kills(player, wave, model) * each * kept


## Core Siphon: the Cores a Banker's kills earn in `wave` (parts of one add up).
static func siphon_cores(
	player: SimPlayer, share: float, wave: WaveReport.Row, boss: bool, model: ProgressionModel
) -> float:
	var data := player.pet() as BankerData
	if data == null or player.pet_tier < BankerRules.DIVIDEND:
		return 0.0
	var count: float = (wave.enemies + (BOSS_SIPHON_EXTRA if boss else 0.0)) * share
	count += MARK_SIPHON * marked_kills(player, wave, model)
	return count / maxi(data.core_siphon_kills, 5)


## Cores a Banker adds for `player` when `wave` is cleared (Core Priority, tier 3).
static func priority_cores(player: SimPlayer, banker: SimPlayer, wave: int, boss: bool) -> int:
	if banker == null or banker.pet_tier < BankerRules.MINT:
		return 0
	var cores: int = 1 if boss else 0
	if wave % maxi((banker.pet() as BankerData).core_wave_cadence, 1) == 0:
		cores += 1
	elif player.pet() is BankerData and wave % 5 == 0:
		cores += 1
	return cores


## After `wave` is paid: marks, siphon, dividends and Soul-Forge stacks. `paid` = the Interest
## each player was paid.
static func after_wave(
	players: Array[SimPlayer],
	shares: PackedFloat32Array,
	paid: PackedFloat32Array,
	wave: WaveReport.Row,
	boss: bool,
	model: ProgressionModel
) -> void:
	for i in players.size():
		var player: SimPlayer = players[i]
		if player.pet() is BankerData:
			player.earn(SimPlayer.BOUNTY, mark_credits(player, shares[i], wave, model))
			player.siphon += siphon_cores(player, shares[i], wave, boss, model)
			player.path.cores += floori(player.siphon)
			player.siphon -= floorf(player.siphon)
			_pay_dividends(players, player, paid[i])
		var leviathan := player.pet() as LeviathanData
		if leviathan != null:
			var stacks: float = wave.enemies + (leviathan.forge_boss_stacks - 1 if boss else 0)
			player.forge_stacks += stacks * shares[i]


static func _pay_dividends(players: Array[SimPlayer], banker: SimPlayer, earned: float) -> void:
	var data := banker.pet() as BankerData
	if banker.pet_tier >= BankerRules.MINT and banker.pet_branch == 1:
		for ally in players:
			if ally != banker:
				ally.earn(SimPlayer.INTEREST, earned * data.team_interest_dividend_fork_b)
	if banker.pet_tier >= BankerRules.MIDAS:
		banker.interest_bank += earned
		var step: float = maxf(data.interest_per_team_core, 100.0)
		var minted: int = floori(banker.interest_bank / step)
		banker.interest_bank -= minted * step
		for ally in players:
			ally.path.cores += minted


## What `player` should earn in `wave` that a Banker tier changes, in credits (Cores at the
## model's price), if their income stays like the last wave's. Plain Interest is in it, so only
## the difference between two tiers means anything. 0 for other pets.
static func expected(
	player: SimPlayer, wave: WaveReport.Row, settings: MatchSettings, model: ProgressionModel
) -> float:
	if wave == null or not player.raises_banker():
		return 0.0
	var income: float = player.last_income()
	var total: float = interest(player, null, income, settings)
	var data := player.pet() as BankerData
	if data == null:
		return total
	var tier: int = player.pet_tier
	var share: float = player.kill_share
	var clear: int = settings.wave_clear_bonus + settings.wave_clear_bonus_per_wave * wave.wave
	total += wave.bounty * share * BankerRules.team_bounty_bonus(data, tier)
	total += clear * BankerRules.team_clear_bonus(data, tier)
	total += mark_credits(player, share, wave, model)
	total += income * (1.0 - BankerRules.owner_shop_discount(data, tier))
	var cores: float = siphon_cores(player, share, wave, false, model)
	if tier >= BankerRules.MINT:
		cores += 1.0 / maxi(data.core_wave_cadence, 1)
	return total + cores * model.core_credits
