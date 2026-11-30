class_name CombatProcEffect
extends PathEffect
## Host-only data-driven combat trigger executed deterministically by WavePathRuntime.

enum Trigger { ON_HIT, ON_KILL, ON_WAVE_START }
enum Action {
	HEAL_SHARE,
	TEMP_BUFF_FIRE_RATE,
	TEMP_BUFF_MOVE,
	TEMP_BUFF_DAMAGE,
	BLAST_NOVA,
	GRANT_CREDITS,
}

@export var trigger: Trigger = Trigger.ON_KILL
@export var action: Action = Action.TEMP_BUFF_FIRE_RATE
@export_range(0.0, 1.0) var chance: float = 1.0
@export_range(0.0, 60.0) var cooldown_seconds: float = 0.0
## Share (0.15 = +15% buff or 15% heal), damage multiplier (BLAST_NOVA), or flat credits.
@export_range(0.0, 500.0) var magnitude: float = 0.0
@export_range(0.0, 500.0) var radius: float = 0.0
@export_range(0.0, 30.0) var duration_seconds: float = 0.0
@export var weapon_tags: Array[StringName] = []
@export var pet_kind: PetModEffect.PetKind = PetModEffect.PetKind.ANY


func apply_to(mods: PathModifiers, weapon: WeaponData, pet: PetData) -> void:
	if not PathModifiers.weapon_matches(weapon_tags, weapon):
		return
	if not _pet_matches(pet):
		return
	mods.procs.append(self)


func _pet_matches(pet: PetData) -> bool:
	if pet_kind == PetModEffect.PetKind.ANY:
		return true
	if pet == null:
		return false
	if pet_kind == PetModEffect.PetKind.HEALER:
		return pet is HealerData
	if pet_kind == PetModEffect.PetKind.WIZARD:
		return pet is WizardData
	return pet is SoldierData
