class_name DeltaSnapshots
extends RefCounted
## Delta snapshots (#331): each client gets only the bytes that changed since the newest
## snapshot it confirmed having whole (its ack, sent with its input commands). Lost packets
## cost nothing extra: the next snapshot is still against a baseline the client has. Without a
## usable ack (a new client, a long loss, a bad ack) a client gets whole states.
## The Replicator owns a Sender on the host and a Receiver on clients.


## Host: remembers what it captured and turns each client's entries into deltas.
class Sender:
	var history := SnapshotHistory.new()
	## Peer id -> the newest snapshot tick that peer has whole (-1: send it whole states).
	## Comes from the client, so baseline_offset() checks it before use.
	var acks: Dictionary[int, int] = {}
	var enabled: bool = true
	## Deltas made this tick, by (entity form, offset): peers with the same ack share them.
	var _cache: Dictionary[int, PackedByteArray] = {}
	var _cache_tick: int = -1

	## Keeps this tick's state bytes (entries that were never encoded are skipped).
	func remember(tick: int, entries: Array[SnapshotCodec.Entry]) -> void:
		for entry in entries:
			if not entry.payload.is_empty():
				history.store(tick, SnapshotHistory.entry_key(entry), entry.payload)
		history.forget_old(tick)

	## How far back `peer_id`'s baseline is for a snapshot of `tick`; 0 = send whole states.
	func baseline_offset(peer_id: int, tick: int) -> int:
		var ack: int = acks.get(peer_id, -1)
		var offset: int = tick - ack
		var limit: int = mini(history.capacity, SnapshotCodec.MAX_BASELINE_OFFSET)
		if not enabled or ack < 0 or offset < 1 or offset >= limit or not history.has_tick(ack):
			return 0
		return offset

	## `entries` as deltas against tick - offset where that is shorter; offset 0 = unchanged.
	func as_deltas(
		entries: Array[SnapshotCodec.Entry], tick: int, offset: int
	) -> Array[SnapshotCodec.Entry]:
		if offset <= 0:
			return entries
		if tick != _cache_tick:
			_cache.clear()
			_cache_tick = tick
		var out: Array[SnapshotCodec.Entry] = []
		for entry in entries:
			out.append(_delta_entry(entry, tick - offset, offset))
		return out

	## Drops the acks of peers that left.
	func forget_peers_except(peers: PackedInt32Array) -> void:
		for peer_id: int in acks.keys():
			if not peer_id in peers:
				acks.erase(peer_id)

	func clear() -> void:
		history.clear()
		acks.clear()
		_cache.clear()
		_cache_tick = -1

	func _delta_entry(
		entry: SnapshotCodec.Entry, base_tick: int, offset: int
	) -> SnapshotCodec.Entry:
		var key: int = SnapshotHistory.entry_key(entry)
		var cache_key: int = key << 8 | offset
		var changes: PackedByteArray
		if _cache.has(cache_key):
			changes = _cache[cache_key]
		else:
			changes = SnapshotCodec.delta(history.lookup(base_tick, key), entry.bytes())
			_cache[cache_key] = changes
		if changes.is_empty():
			return entry
		var out := SnapshotCodec.Entry.new(entry.net_id, entry.kind, null, entry.public)
		out.delta = true
		out.payload = changes
		return out


## Client: makes delta entries whole and works out the ack.
class Receiver:
	var history := SnapshotHistory.new()
	## The newest snapshot tick that arrived whole (every part, every entry readable); -1 = none
	## yet, or a baseline was missing (the host then sends whole states).
	var ack: int = -1
	## Snapshot parts that came as deltas / whole (for the stress test and F3).
	var delta_parts: int = 0
	var whole_parts: int = 0
	## Tick -> {part index: true} for snapshots still missing parts.
	var _parts: Dictionary[int, Dictionary] = {}

	## The entries of a decoded snapshot part (SnapshotCodec.decode), all whole. A delta whose
	## baseline we don't have is dropped and resets the ack.
	func receive(snapshot: Dictionary) -> Array[SnapshotCodec.Entry]:
		var tick: int = snapshot["tick"]
		var baseline: int = snapshot["baseline"]
		var out: Array[SnapshotCodec.Entry] = []
		var complete: bool = true
		for entry: SnapshotCodec.Entry in snapshot["entries"]:
			var key: int = SnapshotHistory.entry_key(entry)
			var whole: SnapshotCodec.Entry = entry
			if entry.delta:
				whole = SnapshotCodec.resolve(entry, history.lookup(baseline, key))
			if whole == null:
				complete = false
				continue
			history.store(tick, key, whole.payload)
			out.append(whole)
		if baseline >= 0:
			delta_parts += 1
		else:
			whole_parts += 1
		if complete:
			_mark_part(tick, snapshot["part"], snapshot["parts"])
		else:
			ack = -1
		history.forget_old(tick)
		return out

	func clear() -> void:
		history.clear()
		_parts.clear()
		ack = -1
		delta_parts = 0
		whole_parts = 0

	func _mark_part(tick: int, part: int, parts: int) -> void:
		var got: Dictionary = _parts.get(tick, {})
		got[part] = true
		_parts[tick] = got
		if got.size() >= parts:
			ack = maxi(ack, tick)
			_parts.erase(tick)
		for old: int in _parts.keys():
			if old <= tick - history.capacity:
				_parts.erase(old)
