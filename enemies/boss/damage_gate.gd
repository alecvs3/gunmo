class_name DamageGate
extends RefCounted
## Pure boss damage filter plugged into HealthComponent.damage_filter.
## Enforces shield absorption (pets 0.5x, 2x after 40 s, forced break at 60 s), Tempest 0.5%
## act-HP cap, 2.0x total damage-taken cap, and act-floor HP clamping so bursts never skip acts.

const MAX_DAMAGE_TAKEN_MULT: float = 2.0
const TEMPEST_ACT_SHARE_CAP: float = 0.005
const PET_SHIELD_FACTOR: float = 0.5
const SHIELD_DOUBLE_SECONDS: float = 40.0
const SHIELD_FORCE_BREAK_SECONDS: float = 60.0

var act_machine: ActMachine
var max_health: int = 1
var current_health_getter: Callable = Callable()
## True while an ability is running or the act's 6 s lock still holds.
var act_locked_getter: Callable = Callable()
## Extra multiplier from boss state (e.g. 1.5 when Vulnerable); combined cap <= 2.0x.
var vulnerable_multiplier: float = 1.0
var shield_hp: int = 0
var shield_max_hp: int = 0
var shield_elapsed: float = 0.0
var shield_broken_events: int = 0


func open_shield(hp: int) -> void:
	shield_max_hp = maxi(hp, 1)
	shield_hp = shield_max_hp
	shield_elapsed = 0.0


func has_shield() -> bool:
	return shield_hp > 0


## Advances shield timer; returns true if the 60 s forced break triggered this tick.
func step_shield(delta: float) -> bool:
	if shield_hp <= 0 or delta <= 0.0:
		return false
	shield_elapsed += delta
	if shield_elapsed >= SHIELD_FORCE_BREAK_SECONDS:
		shield_hp = 0
		shield_broken_events += 1
		return true
	return false


## Matches HealthComponent.damage_filter: returns final HP damage to apply (0 = absorbed/clamped).
func filter_damage(
	scaled: int, _source_id: int, _damage_type: int, origin: int, current_mult: float = 1.0
) -> int:
	if scaled <= 0:
		return 0
	var dmg: int = _apply_vulnerable_and_cap(scaled, current_mult)
	if origin == HitOrigin.Type.PET_PERCENT and act_machine != null:
		var cap: int = maxi(
			roundi(float(act_machine.current_act_hp_slice(max_health)) * TEMPEST_ACT_SHARE_CAP), 1
		)
		dmg = mini(dmg, cap)
	if shield_hp > 0:
		_absorb_by_shield(dmg, origin)
		return 0
	return _clamp_to_act_floor(dmg)


func _apply_vulnerable_and_cap(scaled: int, current_mult: float) -> int:
	var combined: float = current_mult * vulnerable_multiplier
	if combined <= MAX_DAMAGE_TAKEN_MULT:
		return maxi(roundi(float(scaled) * vulnerable_multiplier), 1)
	var allowed_ratio: float = MAX_DAMAGE_TAKEN_MULT / maxf(current_mult, 0.01)
	return maxi(roundi(float(scaled) * allowed_ratio), 1)


func _absorb_by_shield(dmg: int, origin: int) -> void:
	var mult: float = PET_SHIELD_FACTOR if HitOrigin.is_pet(origin) else 1.0
	if shield_elapsed >= SHIELD_DOUBLE_SECONDS:
		mult *= 2.0
	var hit: int = maxi(roundi(float(dmg) * mult), 1)
	shield_hp = maxi(shield_hp - hit, 0)
	if shield_hp == 0:
		shield_broken_events += 1


func _clamp_to_act_floor(dmg: int) -> int:
	if act_machine == null or not current_health_getter.is_valid():
		return dmg
	var floor_hp: int = act_machine.hp_floor(max_health)
	if floor_hp <= 0:
		return dmg
	var cur_hp: int = int(current_health_getter.call())
	var room: int = maxi(cur_hp - floor_hp, 0)
	if room == 0 and (not act_locked_getter.is_valid() or bool(act_locked_getter.call())):
		return 0
	return mini(dmg, room)
