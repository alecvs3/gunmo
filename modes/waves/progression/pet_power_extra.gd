class_name PetPowerExtra
extends RefCounted
## What the Banker and the Leviathan add to a paper player (keeps PetPower fan-out <= 15).


static func own_damage(player: SimPlayer) -> float:
	var pet: PetData = player.pet()
	if pet is BankerData:
		return BankerRules.bullion_damage_bonus(
			pet as BankerData, player.pet_tier, player.pet_branch, floori(player.credits)
		)
	if pet is LeviathanData:
		var stacks: int = floori(player.forge_stacks)
		return LeviathanRules.owner_forge_bonus(pet as LeviathanData, player.pet_tier, stacks)
	return 0.0


static func add_extra(
	power: PlayerPower,
	player: SimPlayer,
	weapon: WeaponData,
	wave: WaveReport.Row,
	model: ProgressionModel
) -> void:
	var pet: PetData = player.pet()
	if pet is BankerData:
		add_banker(power, pet as BankerData, player, wave)
	elif pet is LeviathanData:
		add_leviathan(power, pet as LeviathanData, player, weapon, wave, model)


static func add_banker(
	power: PlayerPower, data: BankerData, player: SimPlayer, wave: WaveReport.Row
) -> void:
	if player.pet_tier < BankerRules.MIDAS:
		return
	var factor: float = PlayerPower.type_factor(wave, data.damage_type)
	var dmg: float = BankerRules.barrage_damage(data, floori(player.credits), false)
	dmg = PlayerPower.dealt(dmg, wave) * 4.0
	var burst: float = dmg / maxf(data.barrage_interval, 1.0) * factor
	power.dps += burst
	power.burst_dps += burst


static func add_leviathan(
	power: PlayerPower,
	data: LeviathanData,
	player: SimPlayer,
	weapon: WeaponData,
	wave: WaveReport.Row,
	model: ProgressionModel
) -> void:
	var tier: int = player.pet_tier
	var mods: PathModifiers = player.path_mods()
	var w_num: int = wave.wave if wave != null else 1
	var stacks: int = floori(player.forge_stacks)
	var lance: float = LeviathanRules.lance_damage(
		data, tier, player.pet_branch, weapon.damage, stacks, false
	)
	lance *= mods.pet_damage_multiplier
	var hit: float = PlayerPower.dealt(lance, wave)
	if PetForkPower.on_fork(player, 0):
		hit = PlayerPower.dealt(lance / (1.0 - data.execute_threshold_fork_a), wave)
	elif PetForkPower.on_fork(player, 1):
		var blast: float = PlayerPower.dealt(lance * data.annihilator_blast_share, wave)
		hit += blast * model.blast_targets
	var scale: float = _adaptive_factor(data, tier, wave)
	var interval: float = LeviathanRules.lance_interval(data, tier) * mods.pet_cooldown_multiplier
	power.dps += hit * LeviathanRules.pylon_count(tier) / maxf(interval, 0.2) * scale
	if tier >= LeviathanRules.TITAN:
		var beam: float = LeviathanRules.beam_damage(data, tier, w_num, stacks, false)
		beam = PlayerPower.dealt(beam * mods.pet_damage_multiplier, wave) * 3.0
		var beam_interval: float = data.beam_interval * mods.pet_cooldown_multiplier
		var burst: float = beam / maxf(beam_interval, 1.0) * scale
		power.dps += burst
		power.burst_dps += burst


## Adaptive Chassis (tier 2): the best damage type against `wave`.
static func _adaptive_factor(data: LeviathanData, tier: int, wave: WaveReport.Row) -> float:
	if tier < LeviathanRules.ADAPTIVE:
		return PlayerPower.type_factor(wave, data.damage_type)
	var best: float = 0.0
	for type: int in DamageType.Type.values():
		best = maxf(best, PlayerPower.type_factor(wave, type))
	return best
