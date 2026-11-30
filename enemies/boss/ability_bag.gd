class_name AbilityBag
extends RefCounted
## Seeded shuffled bag of boss ability IDs. Draws without replacement, reshuffles when empty,
## and never repeats the same ability back-to-back across a reshuffle (when >= 2 distinct IDs).

var _pool: Array[StringName] = []
var _bag: Array[StringName] = []
var _last: StringName = &""
var _rng := RandomNumberGenerator.new()


func configure(ability_ids: Array[StringName], seed_value: int) -> void:
	_pool = ability_ids.duplicate()
	_bag.clear()
	_last = &""
	_rng.seed = seed_value


func draw() -> StringName:
	if _pool.is_empty():
		return &""
	if _bag.is_empty():
		_refill()
	var picked: StringName = _bag.pop_back()
	_last = picked
	return picked


func _refill() -> void:
	_bag = _pool.duplicate()
	for i in range(_bag.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: StringName = _bag[i]
		_bag[i] = _bag[j]
		_bag[j] = tmp
	if _bag.size() > 1 and _bag[_bag.size() - 1] == _last:
		var swap_idx: int = _bag.size() - 2
		var top: StringName = _bag[_bag.size() - 1]
		_bag[_bag.size() - 1] = _bag[swap_idx]
		_bag[swap_idx] = top
