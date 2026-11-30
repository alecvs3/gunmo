class_name ActMachine
extends RefCounted
## Pure host-side boss act (mode) state machine: locked thresholds, 6 s minimum act duration,
## soft enrage past 1.5x target length, healing exhaustion past 2.0x, and diminishing stuns.

const MIN_ACT_SECONDS: float = 6.0
const SOFT_ENRAGE_START: float = 1.5
const SOFT_ENRAGE_STEP_SECONDS: float = 20.0
const SOFT_ENRAGE_STEP_DROP: float = 0.10
const SOFT_ENRAGE_FLOOR: float = 0.60
const EXHAUSTION_START: float = 2.0
const EXHAUSTION_FADE_SECONDS: float = 60.0
const STUN_RETURNS: Array[float] = [1.0, 0.6, 0.4]

## Descending HP fractions where each new act begins (e.g. [0.75, 0.50, 0.25] for 4 acts).
var thresholds: Array[float] = []
## Planned fight duration (s) for soft enrage and healing exhaustion.
var target_length: float = 90.0
var act_index: int = 0
var act_elapsed: float = 0.0
var fight_elapsed: float = 0.0
## Counts per stun source inside the current act (resets on act advance).
var _stun_counts: Dictionary[StringName, int] = {}


func configure(act_thresholds: Array[float], planned_length: float) -> void:
	thresholds = act_thresholds.duplicate()
	target_length = maxf(planned_length, 10.0)
	act_index = 0
	act_elapsed = 0.0
	fight_elapsed = 0.0
	_stun_counts.clear()


func step(delta: float) -> void:
	if delta <= 0.0:
		return
	act_elapsed += delta
	fight_elapsed += delta


## Minimum HP the boss can be reduced to before the current act is allowed to advance.
## Returns 0 on the final act (boss may die).
func hp_floor(max_hp: int) -> int:
	if act_index >= thresholds.size():
		return 0
	return maxi(ceili(float(max_hp) * thresholds[act_index]), 1)


## Fraction of max HP covered by the current act (used to cap percent-HP hits like Tempest).
func current_act_hp_slice(max_hp: int) -> int:
	var upper: float = 1.0 if act_index == 0 else thresholds[act_index - 1]
	var lower: float = 0.0 if act_index >= thresholds.size() else thresholds[act_index]
	return maxi(roundi(float(max_hp) * maxf(upper - lower, 0.05)), 1)


## Advances at most one act when HP has reached the floor, 6 s have passed, and no major ability
## is currently running. Returns true if the act advanced.
func try_advance(current_hp: int, max_hp: int, ability_running: bool) -> bool:
	if ability_running or act_index >= thresholds.size() or act_elapsed < MIN_ACT_SECONDS:
		return false
	if current_hp > hp_floor(max_hp):
		return false
	act_index += 1
	act_elapsed = 0.0
	_stun_counts.clear()
	return true


## Multiplier on gaps between abilities (1.0 normally; shrinks 10% per 20 s past 1.5x L, floor 0.6).
func gap_multiplier() -> float:
	var over: float = fight_elapsed - target_length * SOFT_ENRAGE_START
	if over <= 0.0:
		return 1.0
	var steps: int = int(floor(over / SOFT_ENRAGE_STEP_SECONDS)) + 1
	return maxf(1.0 - SOFT_ENRAGE_STEP_DROP * float(steps), SOFT_ENRAGE_FLOOR)


## Multiplier on player pet/Path healing (1.0 until 2x L, then fades linearly to 0 over 60 s).
func healing_multiplier() -> float:
	var over: float = fight_elapsed - target_length * EXHAUSTION_START
	if over <= 0.0:
		return 1.0
	return clampf(1.0 - over / EXHAUSTION_FADE_SECONDS, 0.0, 1.0)


func is_exhaustion_active() -> bool:
	return fight_elapsed > target_length * EXHAUSTION_START


## Diminishing stun duration multiplier per source within the current act: 1.0, 0.6, 0.4.
func consume_stun_scale(source: StringName) -> float:
	var count: int = _stun_counts.get(source, 0)
	_stun_counts[source] = count + 1
	return STUN_RETURNS[mini(count, STUN_RETURNS.size() - 1)]
