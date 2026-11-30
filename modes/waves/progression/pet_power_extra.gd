class_name PetPowerExtra
extends RefCounted
## Paper progression power helpers for Banker and Leviathan (keeps PetPower fan-out <= 15).


static func own_damage(player: SimPlayer) -> float:
	var pet: PetData = player.pet()
	if pet == null:
		return 0.0
	var pm: PetModifiers = PetModifiers.compile(pet, player.pet_tier, 0)
	var extra: float = pm.damage_mult - 1.0
	if pet is BankerData:
		extra += BankerRules.bullion_damage_bonus(
			pet as BankerData, player.pet_tier, 0, floori(player.credits)
		)
	return extra


static func add_extra(
	power: PlayerPower, player: SimPlayer, weapon: WeaponData, wave: WaveReport.Row
) -> void:
	var pet: PetData = player.pet()
	if pet is BankerData:
		add_banker(power, pet as BankerData, player, wave)
	elif pet is LeviathanData:
		add_leviathan(power, pet as LeviathanData, player, weapon, wave)


static func add_banker(
	power: PlayerPower, data: BankerData, player: SimPlayer, wave: WaveReport.Row
) -> void:
	if player.pet_tier < BankerRules.MIDAS:
		return
	var factor: float = PlayerPower.type_factor(wave, data.damage_type)
	var dmg: float = BankerRules.barrage_damage(data, floori(player.credits), false) * 4.0
	var burst: float = dmg / maxf(data.barrage_interval, 1.0) * factor
	power.dps += burst
	power.burst_dps += burst


static func add_leviathan(
	power: PlayerPower,
	data: LeviathanData,
	player: SimPlayer,
	weapon: WeaponData,
	wave: WaveReport.Row
) -> void:
	var tier: int = player.pet_tier
	var w_num: int = wave.wave if wave != null else 1
	var est_stacks: int = w_num * 14
	var pylons: int = LeviathanRules.pylon_count(tier)
	var lance: float = LeviathanRules.lance_damage(data, tier, 0, weapon.damage, est_stacks, false)
	var interval: float = maxf(LeviathanRules.lance_interval(data, tier), 0.2)
	power.dps += lance * pylons / interval
	if tier >= LeviathanRules.TITAN:
		var beam: float = LeviathanRules.beam_damage(data, tier, w_num, est_stacks, false) * 3.0
		var burst: float = beam / maxf(data.beam_interval, 1.0)
		power.dps += burst
		power.burst_dps += burst
