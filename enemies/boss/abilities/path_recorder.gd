class_name PathRecorder
extends RefCounted
## Pure delayed position history per player for The Understudy's Late Self ghosts.
## Records (time, position) samples and returns where each player stood 3.5 s ago.

const DELAY_SECONDS: float = 3.5
const MAX_SAMPLES: int = 300

var _history: Dictionary[int, Array] = {}


func clear() -> void:
	_history.clear()


func record(peer_id: int, time_s: float, pos: Vector2) -> void:
	if not _history.has(peer_id):
		_history[peer_id] = []
	var list: Array = _history[peer_id]
	list.append([time_s, pos])
	if list.size() > MAX_SAMPLES:
		list.remove_at(0)


## Position of `peer_id` at `now_s - DELAY_SECONDS`, or null if not enough history yet.
func position_delayed(peer_id: int, now_s: float) -> Variant:
	if not _history.has(peer_id):
		return null
	var list: Array = _history[peer_id]
	var target_t: float = now_s - DELAY_SECONDS
	if list.is_empty() or float(list[0][0]) > target_t:
		return null
	var best: Vector2 = list[0][1]
	for entry in list:
		if float(entry[0]) <= target_t:
			best = entry[1]
		else:
			break
	return best
