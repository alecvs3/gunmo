class_name PetPower
extends RefCounted
## What a pet adds to a paper player (PlayerPower), as averages over a wave: extra damage,
## heals and team effects. Every rule comes from the pet's own rules class (SoldierRules,
## WizardRules, HealerRules) and its data; the averaging knobs are in ProgressionModel.


## The owner's own damage bonus (Soldier Drill, Wizard Rift, Banker Bullion, Leviathan Forge).
## The passive stats are already in SimPlayer.weapon().
static func own_damage(player: SimPlayer, model: ProgressionModel) -> float:
	var extra: float = PetPowerExtra.own_damage(player)
	extra += PetForkPower.rift_bonus(player, model)
	var soldier := player.pet() as SoldierData
	if soldier != null:
		extra += SoldierRules.damage_bonus(soldier, player.pet_tier, false)
	return extra


## Adds the pet's damage and team effects to `power`.
static func add(
	power: PlayerPower,
	player: SimPlayer,
	weapon: WeaponData,
	wave: WaveReport.Row,
	model: ProgressionModel
) -> void:
	var pet: PetData = player.pet()
	if pet is SoldierData:
		_soldier(power, pet as SoldierData, player, weapon, wave, model)
	elif pet is WizardData:
		_wizard(power, pet as WizardData, player, weapon, wave, model)
	elif pet is HealerData:
		power.team_heal = HealerRules.wave_end_share(pet as HealerData, player.pet_tier)
	else:
		PetPowerExtra.add_extra(power, player, weapon, wave, model)


## Share of max health the Healer gives back each wave: Mending, Siphon (up to its cap), and
## Guardian's save. `power.dps` must already be set (Siphon heals from damage dealt).
static func heal_share(player: SimPlayer, power: PlayerPower, model: ProgressionModel) -> float:
	var healer := player.pet() as HealerData
	if healer == null:
		return 0.0
	var mods: PathModifiers = player.path_mods()
	var tier: int = player.pet_tier
	var share: float = HealerRules.mending_share(healer, tier)
	if tier >= HealerRules.SIPHON:
		var cap: float = (
			(healer.siphon_cap_upgraded if tier >= HealerRules.GUARDIAN else healer.siphon_cap)
			+ mods.siphon_cap_bonus
		)
		var dealt: float = power.dps * model.clear_seconds * healer.siphon_share
		share += minf(cap, dealt / maxf(player.stats().max_health, 1.0))
	share += PetForkPower.shield_share(player, healer, power, model)
	if HealerRules.guardian_saves(tier, false):
		share += healer.guardian_share
	return share * mods.pet_heal_multiplier


## How much the pet cuts the owner's chance to go down (Guardian).
static func down_cut(player: SimPlayer, model: ProgressionModel) -> float:
	return (
		model.guardian_cut
		if HealerRules.guardian_saves(player.pet_tier, false) and player.pet() is HealerData
		else 0.0
	)


static func _soldier(
	power: PlayerPower,
	data: SoldierData,
	player: SimPlayer,
	weapon: WeaponData,
	wave: WaveReport.Row,
	model: ProgressionModel
) -> void:
	var mods: PathModifiers = player.path_mods()
	var tier: int = player.pet_tier
	var factor: float = PlayerPower.type_factor(wave, data.damage_type)
	var cover: float = (
		SoldierRules.cover_damage(data, tier, weapon.damage) * mods.pet_damage_multiplier
	)
	var cover_factor: float = PlayerPower.type_factor(wave, PetForkPower.cover_type(player, data))
	power.dps += (
		PlayerPower.dealt(cover, wave)
		/ (data.cover_interval * mods.pet_cooldown_multiplier)
		* model.pet_accuracy
		* cover_factor
	)
	if tier >= SoldierRules.AIRSTRIKE:
		var number: int = wave.wave if wave != null else 1
		var strike: float = (
			SoldierRules.airstrike_damage(data, number, false) * mods.pet_damage_multiplier
		)
		var hit: float = PlayerPower.dealt(strike, wave) * model.airstrike_targets
		var burst: float = hit / model.airstrike_seconds * factor
		power.dps += burst
		power.burst_dps += burst
	if tier >= SoldierRules.RALLY:
		var dur_scale: float = (
			(data.rally_seconds + mods.rally_duration_bonus) / maxf(data.rally_seconds, 0.1)
		)
		dur_scale *= PetForkPower.rally_scale(player)
		power.team_fire_rate = (
			SoldierRules.rally_fire_rate(data, tier) * minf(model.rally_uptime * dur_scale, 1.0)
		)


static func _wizard(
	power: PlayerPower,
	data: WizardData,
	player: SimPlayer,
	weapon: WeaponData,
	wave: WaveReport.Row,
	model: ProgressionModel
) -> void:
	var mods: PathModifiers = player.path_mods()
	var tier: int = player.pet_tier
	var factor: float = PlayerPower.type_factor(wave, data.damage_type)
	var cycle: float = weapon.magazine_size / weapon.fire_rate + weapon.reload_time
	var aim: float = player.archetype.accuracy * player.archetype.uptime
	var hits: float = weapon.magazine_size / cycle * weapon.pellets * aim
	var arc_cd: float = PetForkPower.arc_cooldown(player, data)
	var arcs: float = minf(hits * PetForkPower.arc_chance(player, data), 1.0 / arc_cd)
	var slowed: bool = tier >= WizardRules.CONDUCTION
	var jump: float = (
		WizardRules.arc_damage(data, tier, weapon.damage, false) * mods.pet_damage_multiplier
	)
	if slowed:
		jump *= 1.0 + data.conduction_bonus * model.slowed_share
	var jumps: int = WizardRules.arc_jumps(data, tier, false) + mods.extra_arc_jumps
	power.dps += arcs * jumps * PlayerPower.dealt(jump, wave) * factor
	if tier >= WizardRules.TEMPEST:
		var health: int = roundi(wave.average_health) if wave != null else 100
		var bolt: float = (
			WizardRules.tempest_damage(data, health, false) * mods.pet_damage_multiplier
		)
		var t_int: float = WizardRules.tempest_interval(data, tier) * mods.pet_cooldown_multiplier
		var burst: float = data.tempest_bolts * PlayerPower.dealt(bolt, wave) / maxf(t_int, 0.5)
		power.dps += burst * factor
		power.burst_dps += burst * factor
	_wizard_team(power, data, tier, model, mods.pet_cooldown_multiplier)


static func _wizard_team(
	power: PlayerPower, data: WizardData, tier: int, model: ProgressionModel, cd_mult: float = 1.0
) -> void:
	var rune: float = WizardRules.rune_interval(data, tier) * cd_mult
	if rune > 0.0:
		power.team_slow = data.rune_slow * minf(data.rune_seconds / rune, 1.0) * model.rune_coverage
	var hex: float = WizardRules.hex_interval(data, tier) * cd_mult
	if hex > 0.0:
		power.team_damage = (
			data.hex_bonus * minf(data.hex_seconds / hex, 1.0) * model.hex_focus_share
		)
