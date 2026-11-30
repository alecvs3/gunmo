class_name DefenseEffect
extends PathEffect
## Survivability, mitigation, knockback resistance, regen, and co-op revive bonuses.

## Incoming damage multiplier (0.85 = 15% damage reduction). Several multiply together.
@export_range(0.4, 1.0) var damage_taken_multiplier: float = 1.0
## Incoming knockback multiplier (0.5 = 50% knockback resistance). Predicted.
@export_range(0.2, 1.0) var knockback_taken_multiplier: float = 1.0
@export_range(0.0, 0.4) var dodge_bonus: float = 0.0
@export_range(0.0, 20.0) var regen_per_second: float = 0.0
## Added to reviver speed (0.5 = +50% faster revive).
@export_range(0.0, 2.0) var revive_speed_bonus: float = 0.0
## Added to revived teammate health share (0.2 = +20% max HP on revive).
@export_range(0.0, 0.7) var revive_health_bonus: float = 0.0
## Extra seconds before bleeding out when downed.
@export_range(0.0, 30.0) var bleedout_bonus: float = 0.0


func apply_to(mods: PathModifiers, _weapon: WeaponData, _pet: PetData) -> void:
	mods.damage_taken_multiplier *= damage_taken_multiplier
	mods.knockback_taken_multiplier *= knockback_taken_multiplier
	mods.dodge_bonus += dodge_bonus
	mods.regen_per_second += regen_per_second
	mods.revive_speed_bonus += revive_speed_bonus
	mods.revive_health_bonus += revive_health_bonus
	mods.bleedout_bonus += bleedout_bonus
