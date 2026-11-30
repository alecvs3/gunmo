class_name EconomyEffect
extends PathEffect
## Pays off through credits and Cores: cheaper upgrades/weapons/pets, more boss Cores,
## higher enemy bounties, and larger interest caps.

## Shop upgrade prices are multiplied by this (0.9 = 10% cheaper). Several multiply together.
@export_range(0.1, 1.0) var price_multiplier: float = 1.0
@export_range(0.1, 1.0) var weapon_price_multiplier: float = 1.0
@export_range(0.1, 1.0) var pet_price_multiplier: float = 1.0
## Extra Cores for this player each time a boss dies (on top of MatchSettings.cores_per_boss).
@export_range(0, 10) var boss_cores: int = 0
@export_range(1.0, 3.0) var bounty_multiplier: float = 1.0
@export_range(0, 500) var extra_interest_cap: int = 0


func apply_to(mods: PathModifiers, _weapon: WeaponData, _pet: PetData) -> void:
	mods.shop_price_multiplier *= price_multiplier
	mods.weapon_price_multiplier *= weapon_price_multiplier
	mods.pet_price_multiplier *= pet_price_multiplier
	mods.extra_boss_cores += boss_cores
	mods.bounty_multiplier *= bounty_multiplier
	mods.extra_interest_cap += extra_interest_cap


func shop_price_multiplier() -> float:
	return price_multiplier


func extra_boss_cores() -> int:
	return boss_cores
