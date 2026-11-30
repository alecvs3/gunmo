class_name PathEffect
extends Resource
## What owning a Path node does. Each kind of effect is a small subclass that overrides
## apply_to() (and legacy scalar hooks where relevant); the base changes nothing.


## Applies this effect into `mods` for the player's current weapon and pet.
func apply_to(_mods: PathModifiers, _weapon: WeaponData, _pet: PetData) -> void:
	pass


## Added to `stat`'s multiplier (0.1 = +10%). See StatEffect.
func stat_bonus(_stat: UpgradeData.Stat) -> float:
	return 0.0


## Shop upgrade prices are multiplied by this (0.9 = 10% cheaper).
func shop_price_multiplier() -> float:
	return 1.0


## Extra Cores for this player when a boss dies.
func extra_boss_cores() -> int:
	return 0
