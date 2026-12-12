class_name SnapshotCodec
extends RefCounted
## Packs entity states into snapshot packets of at most max_bytes each, and unpacks them.
## Packet: u32 tick, u8 baseline offset (0 = no baseline: every entry is whole), u8 part index,
## u8 part count, u16 count, then per entity: u16 net id, u8 kind (bit 7 set = the state's short
## public form, bit 6 set = a delta), u8 size, state bytes.
## A delta entry holds only the bytes that changed since the same entity's state at the
## baseline tick (tick - offset), which the client confirmed it has (see `delta`).
## Each packet stands alone, so losing one part of a big snapshot only loses those entities.
## An entity whose kind is unknown or whose size doesn't match is skipped, never misread.

const HEADER_BYTES: int = 9
const ENTRY_HEADER_BYTES: int = 4
## Set in the kind byte when the state is in its public form (NetState.encode_public).
const PUBLIC_FLAG: int = 0x80
## Set in the kind byte when the bytes are a delta against the baseline (see `delta`).
const DELTA_FLAG: int = 0x40
## Net ids wrap at this (they fit the u16 header).
const MAX_NET_ID: int = 65535
## The farthest back a baseline can be (it fits the u8 offset).
const MAX_BASELINE_OFFSET: int = 255
const MAX_PARTS: int = 255


class Entry:
	var net_id: int = 0
	var kind: int = 0
	var state: NetState = null
	## The short form, for peers that only watch this entity.
	var public: bool = false
	## `payload` is a delta (see SnapshotCodec.delta) and `state` is null until resolve().
	var delta: bool = false
	## Already-encoded state bytes (the host encodes each state once per form); empty =
	## encode `state` when packing. Decoded entries keep their whole state bytes here.
	var payload := PackedByteArray()

	func _init(
		id: int = 0, entity_kind: int = 0, entity_state: NetState = null, short: bool = false
	) -> void:
		net_id = id
		kind = entity_kind
		state = entity_state
		public = short

	func bytes() -> PackedByteArray:
		if not payload.is_empty():
			return payload
		var buffer := StreamPeerBuffer.new()
		if public:
			state.encode_public(buffer)
		else:
			state.encode(buffer)
		return buffer.data_array


## Always returns at least one packet (an empty snapshot still keeps clients' clocks in sync).
## `baseline_offset` > 0: delta entries are against the states of tick - baseline_offset.
static func encode(
	tick: int, entries: Array[Entry], max_bytes: int, baseline_offset: int = 0
) -> Array[PackedByteArray]:
	var bodies: Array[StreamPeerBuffer] = []
	var counts: PackedInt32Array = []
	var body := StreamPeerBuffer.new()
	var count: int = 0
	for entry in entries:
		var payload: PackedByteArray = entry.bytes()
		var entry_bytes: int = ENTRY_HEADER_BYTES + payload.size()
		if count > 0 and HEADER_BYTES + body.data_array.size() + entry_bytes > max_bytes:
			bodies.append(body)
			counts.append(count)
			body = StreamPeerBuffer.new()
			count = 0
		body.put_u16(entry.net_id)
		body.put_u8(_kind_byte(entry))
		body.put_u8(payload.size())
		body.put_data(payload)
		count += 1
	if count > 0 or bodies.is_empty():
		bodies.append(body)
		counts.append(count)
	var packets: Array[PackedByteArray] = []
	var parts: int = mini(bodies.size(), MAX_PARTS)
	for i in parts:
		packets.append(_finish(tick, baseline_offset, i, parts, counts[i], bodies[i]))
	return packets


## Returns {"tick", "baseline" (tick, or -1 when none), "part", "parts", "entries":
## Array[Entry]}, or {} if the packet is malformed. Delta entries still need resolve().
static func decode(data: PackedByteArray) -> Dictionary:
	if data.size() < HEADER_BYTES:
		return {}
	var buffer: StreamPeerBuffer = NetCodec.buffer_from(data)
	var tick: int = buffer.get_u32()
	var offset: int = buffer.get_u8()
	var part: int = buffer.get_u8()
	var parts: int = buffer.get_u8()
	var count: int = buffer.get_u16()
	if parts == 0 or part >= parts:
		return {}
	var entries: Array[Entry] = []
	for i in count:
		if buffer.get_available_bytes() < ENTRY_HEADER_BYTES:
			break
		var net_id: int = buffer.get_u16()
		var kind_byte: int = buffer.get_u8()
		var size: int = buffer.get_u8()
		if buffer.get_available_bytes() < size:
			break
		var bytes: PackedByteArray = buffer.get_data(size)[1]
		var entry: Entry = _read_entry(net_id, kind_byte, bytes, offset > 0)
		if entry != null:
			entries.append(entry)
	var baseline: int = tick - offset if offset > 0 else -1
	return {"tick": tick, "baseline": baseline, "part": part, "parts": parts, "entries": entries}


## The whole entry for a delta entry, given the same entity's state bytes at the baseline;
## null when they don't fit together.
static func resolve(entry: Entry, base: PackedByteArray) -> Entry:
	var whole: PackedByteArray = undelta(base, entry.payload)
	if whole.is_empty():
		return null
	return _make_entry(entry.net_id, entry.kind, entry.public, whole)


## The delta from `base` to `current` (state bytes of the same size): a mask of
## ceil(size / 8) bytes (bit i % 8 of byte i / 8 set = byte i changed), then the changed bytes
## in order. Empty when it wouldn't be shorter than `current` itself (send that instead).
static func delta(base: PackedByteArray, current: PackedByteArray) -> PackedByteArray:
	var size: int = current.size()
	var mask_bytes: int = (size + 7) >> 3
	if base.size() != size or mask_bytes >= size:
		return PackedByteArray()
	var out := PackedByteArray()
	out.resize(mask_bytes)
	out.fill(0)
	if base == current:
		return out
	var changed := PackedByteArray()
	for i in size:
		if current[i] != base[i]:
			out[i >> 3] = out[i >> 3] | (1 << (i & 7))
			changed.append(current[i])
	if mask_bytes + changed.size() >= size:
		return PackedByteArray()
	out.append_array(changed)
	return out


## `base` with `changes` (from `delta`) applied, or empty when they don't fit together.
static func undelta(base: PackedByteArray, changes: PackedByteArray) -> PackedByteArray:
	var size: int = base.size()
	var mask_bytes: int = (size + 7) >> 3
	if size == 0 or changes.size() < mask_bytes:
		return PackedByteArray()
	if size & 7 != 0 and changes[mask_bytes - 1] >> (size & 7) != 0:
		return PackedByteArray()
	var out: PackedByteArray = base.duplicate()
	var next: int = mask_bytes
	for i in size:
		if changes[i >> 3] & (1 << (i & 7)) == 0:
			continue
		if next >= changes.size():
			return PackedByteArray()
		out[i] = changes[next]
		next += 1
	return out if next == changes.size() else PackedByteArray()


static func _kind_byte(entry: Entry) -> int:
	return entry.kind | (PUBLIC_FLAG if entry.public else 0) | (DELTA_FLAG if entry.delta else 0)


static func _read_entry(
	net_id: int, kind_byte: int, bytes: PackedByteArray, has_baseline: bool
) -> Entry:
	var public: bool = kind_byte & PUBLIC_FLAG != 0
	var kind: int = kind_byte & ~(PUBLIC_FLAG | DELTA_FLAG)
	if kind_byte & DELTA_FLAG == 0:
		return _make_entry(net_id, kind, public, bytes)
	if not has_baseline or NetKinds.make_state(kind) == null:
		return null
	var entry := Entry.new(net_id, kind, null, public)
	entry.delta = true
	entry.payload = bytes
	return entry


static func _make_entry(net_id: int, kind: int, public: bool, bytes: PackedByteArray) -> Entry:
	var state: NetState = NetKinds.make_state(kind)
	if state == null:
		return null
	var expected: int = state.public_byte_size() if public else state.byte_size()
	if expected != bytes.size():
		return null
	if public:
		state.decode_public(NetCodec.buffer_from(bytes))
	else:
		state.decode(NetCodec.buffer_from(bytes))
	var entry := Entry.new(net_id, kind, state, public)
	entry.payload = bytes
	return entry


static func _finish(
	tick: int, offset: int, part: int, parts: int, count: int, body: StreamPeerBuffer
) -> PackedByteArray:
	var packet := StreamPeerBuffer.new()
	packet.put_u32(tick)
	packet.put_u8(clampi(offset, 0, MAX_BASELINE_OFFSET))
	packet.put_u8(part)
	packet.put_u8(parts)
	packet.put_u16(count)
	packet.put_data(body.data_array)
	return packet.data_array
