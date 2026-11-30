class_name WeaponModEffect
extends PathEffect
## Weapon geometry, ballistics, damage-type conversion, and conditional hit modifiers.
## Optional `weapon_tags` restricts the effect to weapons carrying a matching tag.

@export var weapon_tags: Array[StringName] = []
## Predicted geometry & ballistics.
@export_range(0, 8) var extra_pellets: int = 0
@export_range(0, 8) var extra_pierce: int = 0
@export_range(0.25, 2.0) var spread_multiplier: float = 1.0
@export_range(0.5, 2.5) var bullet_speed_multiplier: float = 1.0
@export_range(0.5, 2.5) var bullet_lifetime_multiplier: float = 1.0
## Host-only damage & conditional multipliers. -1 = keep weapon default DamageType.
@export_range(-1, 3) var damage_type_override: int = -1
@export_range(0.5, 2.5) var blast_radius_multiplier: float = 1.0
@export_range(0.0, 2.0) var blast_damage_bonus: float = 0.0
@export_range(0.0, 1.0) var crit_chance: float = 0.0
@export_range(0.0, 2.0) var crit_multiplier_bonus: float = 0.0
@export_range(0.0, 2.0) var vs_boss_bonus: float = 0.0
@export_range(0.0, 2.0) var vs_armored_bonus: float = 0.0
@export_range(0.0, 2.0) var vs_slowed_bonus: float = 0.0
@export_range(0.0, 2.0) var vs_hexed_bonus: float = 0.0
@export_range(0.0, 2.0) var close_damage_bonus: float = 0.0
@export_range(0.0, 0.8) var anti_heal_share: float = 0.0


func apply_to(mods: PathModifiers, weapon: WeaponData, _pet: PetData) -> void:
	if not PathModifiers.weapon_matches(weapon_tags, weapon):
		return
	mods.extra_pellets += extra_pellets
	mods.extra_pierce += extra_pierce
	mods.spread_multiplier *= spread_multiplier
	mods.bullet_speed_multiplier *= bullet_speed_multiplier
	mods.bullet_lifetime_multiplier *= bullet_lifetime_multiplier
	if damage_type_override >= 0:
		mods.damage_type_override = damage_type_override
	mods.blast_radius_multiplier *= blast_radius_multiplier
	mods.blast_damage_bonus += blast_damage_bonus
	mods.crit_chance += crit_chance
	mods.crit_multiplier += crit_multiplier_bonus
	mods.vs_boss_bonus += vs_boss_bonus
	mods.vs_armored_bonus += vs_armored_bonus
	mods.vs_slowed_bonus += vs_slowed_bonus
	mods.vs_hexed_bonus += vs_hexed_bonus
	mods.close_damage_bonus += close_damage_bonus
	mods.anti_heal_share = maxf(mods.anti_heal_share, anti_heal_share)
