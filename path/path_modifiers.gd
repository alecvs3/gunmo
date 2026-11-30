class_name PathModifiers
extends RefCounted
## Compiled snapshot of all owned Path effects for one player's current weapon and pet.
## Built once per PlayerLoadout._apply() (never per tick/shot) so player, weapon, pet, and
## wave systems read flat numbers with minimal fan-out.

const CLOSE_RANGE_PX: float = 220.0

## Predicted: added to UpgradeData.Stat multipliers (index = UpgradeData.Stat).
var stat_bonuses: PackedFloat32Array = PackedFloat32Array()
## Predicted weapon geometry / ballistics.
var extra_pellets: int = 0
var extra_pierce: int = 0
var spread_multiplier: float = 1.0
var bullet_speed_multiplier: float = 1.0
var bullet_lifetime_multiplier: float = 1.0
var knockback_taken_multiplier: float = 1.0

## Host-only weapon / hit modifiers.
## -1 = keep weapon's DamageType.Type, otherwise override with DamageType.Type value.
var damage_type_override: int = -1
var blast_radius_multiplier: float = 1.0
var blast_damage_bonus: float = 0.0
var crit_chance: float = 0.0
var crit_multiplier: float = 1.5
var vs_boss_bonus: float = 0.0
var vs_armored_bonus: float = 0.0
var vs_slowed_bonus: float = 0.0
var vs_hexed_bonus: float = 0.0
var close_damage_bonus: float = 0.0
var anti_heal_share: float = 0.0

## Host-only defense & revive modifiers.
var damage_taken_multiplier: float = 1.0
var dodge_bonus: float = 0.0
var regen_per_second: float = 0.0
var revive_speed_bonus: float = 0.0
var revive_health_bonus: float = 0.0
var bleedout_bonus: float = 0.0

## Host-only economy modifiers.
var shop_price_multiplier: float = 1.0
var weapon_price_multiplier: float = 1.0
var pet_price_multiplier: float = 1.0
var extra_boss_cores: int = 0
var bounty_multiplier: float = 1.0
var extra_interest_cap: int = 0

## Host-only pet modifiers.
var pet_damage_multiplier: float = 1.0
var pet_cooldown_multiplier: float = 1.0
var pet_radius_multiplier: float = 1.0
var pet_heal_multiplier: float = 1.0
var arc_cooldown_multiplier: float = 1.0
var siphon_cap_bonus: float = 0.0
var extra_arc_jumps: int = 0
var rally_duration_bonus: float = 0.0
var airstrike_kill_reduction: int = 0

## Host-only active combat procs matching the current weapon & pet.
var procs: Array[PathEffect] = []


func _init() -> void:
	stat_bonuses.resize(UpgradeData.Stat.size())
	stat_bonuses.fill(0.0)


static func compile(
	tree: PathTree, owned: PackedByteArray, weapon: WeaponData = null, pet: PetData = null
) -> PathModifiers:
	var mods := PathModifiers.new()
	if tree == null:
		return mods
	for effect in tree.owned_effects_mask(owned):
		effect.apply_to(mods, weapon, pet)
	mods._clamp_safe_bounds()
	return mods


func has_hit_modifiers() -> bool:
	return (
		crit_chance > 0.0
		or vs_boss_bonus > 0.0
		or vs_armored_bonus > 0.0
		or vs_slowed_bonus > 0.0
		or vs_hexed_bonus > 0.0
		or close_damage_bonus > 0.0
	)


static func weapon_matches(required_tags: Array[StringName], weapon: WeaponData) -> bool:
	if required_tags.is_empty():
		return true
	if weapon == null:
		return false
	for tag in required_tags:
		if weapon.tags.has(tag):
			return true
	return false


func _clamp_safe_bounds() -> void:
	spread_multiplier = maxf(spread_multiplier, 0.1)
	bullet_speed_multiplier = maxf(bullet_speed_multiplier, 0.25)
	bullet_lifetime_multiplier = maxf(bullet_lifetime_multiplier, 0.25)
	knockback_taken_multiplier = clampf(knockback_taken_multiplier, 0.1, 2.0)
	blast_radius_multiplier = maxf(blast_radius_multiplier, 0.25)
	crit_chance = clampf(crit_chance, 0.0, 1.0)
	crit_multiplier = maxf(crit_multiplier, 1.0)
	anti_heal_share = clampf(anti_heal_share, 0.0, 0.8)
	damage_taken_multiplier = clampf(damage_taken_multiplier, 0.25, 2.0)
	dodge_bonus = clampf(dodge_bonus, 0.0, 0.5)
	shop_price_multiplier = clampf(shop_price_multiplier, 0.25, 2.0)
	weapon_price_multiplier = clampf(weapon_price_multiplier, 0.25, 2.0)
	pet_price_multiplier = clampf(pet_price_multiplier, 0.25, 2.0)
	bounty_multiplier = maxf(bounty_multiplier, 0.5)
	pet_damage_multiplier = maxf(pet_damage_multiplier, 0.25)
	pet_cooldown_multiplier = clampf(pet_cooldown_multiplier, 0.25, 2.0)
	pet_radius_multiplier = maxf(pet_radius_multiplier, 0.25)
	pet_heal_multiplier = maxf(pet_heal_multiplier, 0.25)
	arc_cooldown_multiplier = clampf(arc_cooldown_multiplier, 0.15, 2.0)
