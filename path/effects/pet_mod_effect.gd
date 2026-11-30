class_name PetModEffect
extends PathEffect
## Modifies pet damage, cooldowns, radii, healing, and tier-specific thresholds.

enum PetKind { ANY, HEALER, WIZARD, SOLDIER, BANKER, LEVIATHAN }

@export var pet_kind: PetKind = PetKind.ANY
@export_range(0.5, 3.0) var damage_multiplier: float = 1.0
@export_range(0.25, 1.5) var cooldown_multiplier: float = 1.0
@export_range(0.5, 2.5) var radius_multiplier: float = 1.0
@export_range(0.5, 2.5) var heal_multiplier: float = 1.0
@export_range(0.2, 1.5) var arc_cooldown_multiplier: float = 1.0
@export_range(0.0, 0.5) var siphon_cap_bonus: float = 0.0
@export_range(0, 6) var extra_arc_jumps: int = 0
@export_range(0.0, 10.0) var rally_duration_bonus: float = 0.0
@export_range(0, 5) var airstrike_kill_reduction: int = 0


func apply_to(mods: PathModifiers, _weapon: WeaponData, pet: PetData) -> void:
	if not _matches(pet):
		return
	mods.pet_damage_multiplier *= damage_multiplier
	mods.pet_cooldown_multiplier *= cooldown_multiplier
	mods.pet_radius_multiplier *= radius_multiplier
	mods.pet_heal_multiplier *= heal_multiplier
	mods.arc_cooldown_multiplier *= arc_cooldown_multiplier
	mods.siphon_cap_bonus += siphon_cap_bonus
	mods.extra_arc_jumps += extra_arc_jumps
	mods.rally_duration_bonus += rally_duration_bonus
	mods.airstrike_kill_reduction += airstrike_kill_reduction


func _matches(pet: PetData) -> bool:
	if pet_kind == PetKind.ANY:
		return true
	if pet == null:
		return false
	var ok: bool = false
	match pet_kind:
		PetKind.HEALER:
			ok = pet is HealerData
		PetKind.WIZARD:
			ok = pet is WizardData
		PetKind.SOLDIER:
			ok = pet is SoldierData
		PetKind.BANKER:
			ok = pet is BankerData
		_:
			ok = pet is LeviathanData
	return ok
