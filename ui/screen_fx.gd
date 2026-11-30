class_name ScreenFx
extends RefCounted
## Pure client-side screen-effect state machine: manages active doses, 6 s repeat immunity per
## effect kind, 1.5 total-weight cap, and comfort scaling. Never changes controls, aim, or speed.

enum Kind {
	BLACKOUT,
	DREAD,
	DIZZY,
	STATIC,
	SHOCK,
	PULL_SMEAR,
	DEVOURED,
	DEAFENED,
	MARKED,
	FULL,
}

const IMMUNITY_SECONDS: float = 6.0
const MAX_TOTAL_WEIGHT: float = 1.5

var flash_budget := FlashBudget.new()

var _active: Dictionary[int, float] = {}
var _immunity: Dictionary[int, float] = {}


## Applies `kind` for `duration` seconds unless currently immune. Refreshes only if longer.
func apply(kind: int, duration: float) -> bool:
	if duration <= 0.0:
		return false
	if _immunity.get(kind, 0.0) > 0.0 and not _active.has(kind):
		return false
	var current: float = _active.get(kind, 0.0)
	if duration > current:
		_active[kind] = duration
		return true
	return false


func step(delta: float) -> void:
	if delta <= 0.0:
		return
	flash_budget.step(delta)
	for k in _active.keys():
		var left: float = _active[k] - delta
		if left <= 0.0:
			_active.erase(k)
			_immunity[k] = IMMUNITY_SECONDS
		else:
			_active[k] = left
	for k in _immunity.keys():
		var left: float = _immunity[k] - delta
		if left <= 0.0:
			_immunity.erase(k)
		else:
			_immunity[k] = left


func remaining(kind: int) -> float:
	return _active.get(kind, 0.0)


func is_active(kind: int) -> bool:
	return _active.has(kind)


func is_immune(kind: int) -> bool:
	return _immunity.get(kind, 0.0) > 0.0


## Active effect weights capped at MAX_TOTAL_WEIGHT and scaled by comfort.screen_effects.
func weights(effect_strength: float = 1.0) -> Dictionary[int, float]:
	var scale: float = clampf(effect_strength, 0.0, 1.0)
	var out: Dictionary[int, float] = {}
	var sum: float = 0.0
	for k in _active:
		var w: float = scale
		out[k] = w
		sum += w
	if sum > MAX_TOTAL_WEIGHT and sum > 0.001:
		var factor: float = MAX_TOTAL_WEIGHT / sum
		for k in out:
			out[k] *= factor
	return out
