class_name PetModifiers
extends RefCounted
## Deterministic passive stat and economy modifiers compiled from a player's pet, tier, and Tier 3
## specialization branch. Built inside PlayerLoadout._apply() on every peer using StatModifiers so
## host and predicting owner compute identical passive multipliers with zero extra snapshot bytes.

var stats := StatModifiers.new()
var damage_mult: float = 1.0
var fire_rate_mult: float = 1.0
var reload_mult: float = 1.0
var magazine_mult: float = 1.0
var max_health_mult: float = 1.0
var move_speed_mult: float = 1.0
var damage_taken_mult: float = 1.0
var crit_chance: float = 0.0
var crit_mult: float = 1.5
var extra_pierce: int = 0
var bounty_mult: float = 1.0
var interest_rate_bonus: int = 0
var interest_cap_bonus: int = 0
var shop_discount: float = 1.0
var extra_path_steps: int = 0


static func compile(pet: PetData, tier: int, branch: int = 0) -> PetModifiers:
	var mods := PetModifiers.new()
	if pet == null or tier <= 0:
		return mods
	match pet.kind:
		PetData.Kind.HEALER:
			_apply_warden(mods, tier)
		PetData.Kind.WIZARD:
			_apply_arcanist(mods, tier, branch)
		PetData.Kind.SOLDIER:
			_apply_vanguard(mods, tier, branch)
		PetData.Kind.BANKER:
			_apply_banker(mods, pet as BankerData, tier)
		PetData.Kind.LEVIATHAN:
			_apply_leviathan(mods, pet as LeviathanData, tier, branch)
	mods._bake()
	return mods


static func _apply_warden(mods: PetModifiers, tier: int) -> void:
	mods.stats.add_percent(&"max_health", 0.08 * tier)
	if tier >= 3:
		mods.stats.add_multiplier(&"damage_taken", 0.90)
	if tier >= 5:
		mods.stats.add_multiplier(&"damage_taken", 0.88)


static func _apply_arcanist(mods: PetModifiers, tier: int, branch: int) -> void:
	mods.stats.add_percent(&"damage", 0.06 * tier)
	mods.stats.add_percent(&"reload", 0.06 * tier)
	if tier >= 3:
		mods.extra_pierce += 1
		mods.crit_chance += 0.10 if branch == 1 else 0.05
	if tier >= 5:
		mods.stats.add_multiplier(&"damage", 1.25)
		mods.crit_chance += 0.10


static func _apply_vanguard(mods: PetModifiers, tier: int, branch: int) -> void:
	mods.stats.add_percent(&"damage", 0.12 + 0.08 * (tier - 1))
	mods.stats.add_percent(&"fire_rate", 0.06 * tier)
	mods.stats.add_percent(&"reload", 0.08 * tier)
	if tier >= 3 and branch == 0:
		mods.extra_pierce += 1
	if tier >= 5:
		mods.stats.add_multiplier(&"damage", 1.20)
		mods.stats.add_multiplier(&"fire_rate", 1.15)


static func _apply_banker(mods: PetModifiers, data: BankerData, tier: int) -> void:
	if data == null:
		return
	mods.interest_rate_bonus = BankerRules.interest_rate_bonus(data, tier)
	mods.interest_cap_bonus = BankerRules.interest_cap_bonus(data, tier)
	mods.shop_discount = BankerRules.owner_shop_discount(data, tier)
	mods.extra_path_steps = BankerRules.extra_path_steps(data, tier)
	mods.bounty_mult = 1.0 + BankerRules.owner_bounty_bonus(data, tier)


static func _apply_leviathan(
	mods: PetModifiers, data: LeviathanData, tier: int, branch: int
) -> void:
	if data == null:
		return
	mods.stats.add_percent(&"damage", 0.15 * tier)
	mods.stats.add_percent(&"max_health", 0.10 * tier)
	if tier >= 3:
		mods.extra_pierce += 1
		mods.crit_chance += 0.15 if branch == 0 else 0.08
		mods.crit_mult = 2.0 if branch == 0 else 1.75
	if tier >= 5:
		mods.stats.add_multiplier(&"damage", data.apex_weapon_multiplier)
		mods.stats.add_multiplier(&"fire_rate", 1.20)


func _bake() -> void:
	damage_mult = stats.evaluate(&"damage", 1.0, 0.1)
	fire_rate_mult = stats.evaluate(&"fire_rate", 1.0, 0.1)
	reload_mult = stats.evaluate(&"reload", 1.0, 0.1)
	magazine_mult = stats.evaluate(&"magazine", 1.0, 0.1)
	max_health_mult = stats.evaluate(&"max_health", 1.0, 0.1)
	move_speed_mult = stats.evaluate(&"move_speed", 1.0, 0.1)
	damage_taken_mult = stats.evaluate(&"damage_taken", 1.0, 0.25)
