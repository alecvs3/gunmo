class_name BossRehearsal
extends RefCounted
## Boss Rehearsal presets (credits + Cores for wave 10 / 20 / 25) and persistent personal best
## clear times, best Acts reached, and end-of-fight awards.

const DEFAULT_PATH: String = "user://boss_records.cfg"

const PRESETS: Dictionary = {
	1: {"name": "The Foster", "wave": 10, "credits": 2400, "cores": 10},
	2: {"name": "The Listener", "wave": 20, "credits": 6200, "cores": 23},
	3: {"name": "The Understudy", "wave": 25, "credits": 8800, "cores": 31},
}


static func preset_for(boss_id: int) -> Dictionary:
	return PRESETS.get(boss_id, PRESETS[1])


static func record_clear(
	boss_id: int, seconds: float, devours: int = 0, path: String = DEFAULT_PATH
) -> bool:
	var file := ConfigFile.new()
	file.load(path)
	var section: String = "boss_%d" % boss_id
	var prev: float = float(file.get_value(section, "best_time", -1.0))
	var improved: bool = prev < 0.0 or seconds < prev
	if improved:
		file.set_value(section, "best_time", seconds)
	var clears: int = int(file.get_value(section, "clears", 0)) + 1
	file.set_value(section, "clears", clears)
	file.set_value(section, "last_devours", maxi(devours, 0))
	file.save(path)
	return improved


static func record_attempt(
	boss_id: int, act_index: int, hp_share: float, path: String = DEFAULT_PATH
) -> void:
	var file := ConfigFile.new()
	file.load(path)
	var section: String = "boss_%d" % boss_id
	var best_act: int = int(file.get_value(section, "best_act", -1))
	if act_index > best_act:
		file.set_value(section, "best_act", act_index)
	var best_hp: float = float(file.get_value(section, "lowest_hp", 1.0))
	if hp_share < best_hp:
		file.set_value(section, "lowest_hp", clampf(hp_share, 0.0, 1.0))
	file.save(path)


static func best_time(boss_id: int, path: String = DEFAULT_PATH) -> float:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return -1.0
	return float(file.get_value("boss_%d" % boss_id, "best_time", -1.0))


static func best_act(boss_id: int, path: String = DEFAULT_PATH) -> int:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return -1
	return int(file.get_value("boss_%d" % boss_id, "best_act", -1))


static func format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--:--"
	var total: int = roundi(seconds)
	return "%d:%02d" % [total / 60, total % 60]


static func defeat_rehearse_label(boss_id: int) -> String:
	var preset: Dictionary = preset_for(boss_id)
	return "Rehearse %s" % str(preset["name"])
