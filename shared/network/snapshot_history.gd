class_name SnapshotHistory
extends RefCounted
## Recent snapshots' state bytes by tick, so a snapshot can be sent or read as a delta against
## an older one (SnapshotCodec.delta). The host keeps what it captured (every entity in each
## form it sends); a client keeps what it received, made whole. Ticks older than `capacity`
## behind the newest are forgotten.

var capacity: int = 32

## Tick -> (key -> state bytes).
var _ticks: Dictionary[int, Dictionary] = {}


## One entity in one form: entries of another kind or form never stand in for each other.
static func key_of(net_id: int, kind: int, public: bool) -> int:
	return net_id << 8 | (kind & 0x7f) << 1 | (1 if public else 0)


static func entry_key(entry: SnapshotCodec.Entry) -> int:
	return key_of(entry.net_id, entry.kind, entry.public)


func store(tick: int, key: int, bytes: PackedByteArray) -> void:
	var states: Dictionary = _ticks.get(tick, {})
	states[key] = bytes
	_ticks[tick] = states


## The bytes stored for `key` at `tick`; empty when there are none.
func lookup(tick: int, key: int) -> PackedByteArray:
	var states: Dictionary = _ticks.get(tick, {})
	return states.get(key, PackedByteArray())


func has_tick(tick: int) -> bool:
	return _ticks.has(tick)


## Forgets every tick `capacity` or more behind `newest`.
func forget_old(newest: int) -> void:
	for tick: int in _ticks.keys():
		if tick <= newest - capacity:
			_ticks.erase(tick)


func tick_count() -> int:
	return _ticks.size()


func clear() -> void:
	_ticks.clear()
