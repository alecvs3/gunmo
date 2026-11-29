class_name StatModifiers
extends RefCounted
## Lightweight, deterministic stat modifier stack and hierarchical gameplay tag set.
## Keeps buff/debuff/upgrade math in one predictable formula instead of ad-hoc multipliers:
##   effective = (base + flat_add) * (1.0 + pct_add) * mult
## Tags use dot-delimited names (e.g. `&"Status.CC.Stun"` matches `has_tag(&"Status.CC")`).

var _flat: Dictionary = {}
var _pct: Dictionary = {}
var _mult: Dictionary = {}
var _tags: Dictionary = {}


func clear() -> void:
	_flat.clear()
	_pct.clear()
	_mult.clear()
	_tags.clear()


func add_flat(stat: StringName, amount: float) -> void:
	_flat[stat] = float(_flat.get(stat, 0.0)) + amount


func add_percent(stat: StringName, fraction: float) -> void:
	_pct[stat] = float(_pct.get(stat, 0.0)) + fraction


func add_multiplier(stat: StringName, factor: float) -> void:
	_mult[stat] = float(_mult.get(stat, 1.0)) * factor


func evaluate(stat: StringName, base: float, min_value: float = 0.0) -> float:
	var flat: float = float(_flat.get(stat, 0.0))
	var pct: float = float(_pct.get(stat, 0.0))
	var mult: float = float(_mult.get(stat, 1.0))
	return maxf((base + flat) * (1.0 + pct) * mult, min_value)


func add_tag(tag: StringName) -> void:
	_tags[tag] = true


func remove_tag(tag: StringName) -> void:
	_tags.erase(tag)


## Matches exact tag (`&"Status.CC.Stun"`) or any hierarchical prefix (`&"Status.CC"`).
func has_tag(query: StringName) -> bool:
	if _tags.has(query):
		return true
	var prefix: String = String(query) + "."
	for existing: StringName in _tags.keys():
		if String(existing).begins_with(prefix):
			return true
	return false
