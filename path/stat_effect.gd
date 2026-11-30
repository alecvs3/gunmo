class_name StatEffect
extends PathEffect
## Improves one player stat by a share, through the same multipliers shop upgrades use
## (PlayerStats). Optional `weapon_tags` restricts the bonus to matching weapons.

@export var stat: UpgradeData.Stat = UpgradeData.Stat.MAX_HEALTH
## 0.1 = +10%.
@export_range(0.0, 2.0) var amount: float = 0.0
## Empty = applies to all weapons; otherwise requires at least one matching tag on WeaponData.
@export var weapon_tags: Array[StringName] = []


func apply_to(mods: PathModifiers, weapon: WeaponData, _pet: PetData) -> void:
	if PathModifiers.weapon_matches(weapon_tags, weapon):
		mods.stat_bonuses[stat] += amount


func stat_bonus(which: UpgradeData.Stat) -> float:
	if not weapon_tags.is_empty():
		return 0.0
	return amount if which == stat else 0.0
