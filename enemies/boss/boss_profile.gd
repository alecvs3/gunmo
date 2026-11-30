class_name BossProfile
extends Resource
## Data definition for a revamped boss: act thresholds, planned length, ability pools per act,
## and display metadata.

@export var boss_id: int = 1
@export var display_name: String = ""
@export var subtitle: String = ""
@export var accent_color: Color = Color(0.95, 0.65, 0.25)
@export var floor_dim: float = 0.42
@export var target_length: float = 88.0
@export var base_gap: float = 2.5
@export var final_act_gap: float = 1.75
@export var act_thresholds: PackedFloat32Array = PackedFloat32Array([0.75, 0.50, 0.25])
@export var act_names: PackedStringArray = PackedStringArray()
## Comma-separated ability IDs per act (e.g. "strike,shield").
@export var act_ability_lists: PackedStringArray = PackedStringArray()


func thresholds_array() -> Array[float]:
	var out: Array[float] = []
	for t in act_thresholds:
		out.append(t)
	return out


func abilities_for_act(act_index: int) -> Array[StringName]:
	var out: Array[StringName] = []
	if act_ability_lists.is_empty():
		return out
	var idx: int = clampi(act_index, 0, act_ability_lists.size() - 1)
	for raw in act_ability_lists[idx].split(",", false):
		var cleaned: String = raw.strip_edges()
		if not cleaned.is_empty():
			out.append(StringName(cleaned))
	return out
