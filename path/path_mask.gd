class_name PathMask
extends RefCounted
## Fixed-size 128-bit owned-node bitmask backed by a 16-byte PackedByteArray.
## Pure helpers avoid signed bit-63 issues and Dictionary mutation pitfalls.

const BYTE_COUNT: int = 16
const MAX_BITS: int = BYTE_COUNT * 8
## Other players' snapshots carry the mask a piece at a time (it only changes in breaks):
## PIECES pieces of PIECE_BYTES bytes, one per tick in turn.
const PIECES: int = 16
const PIECE_BYTES: int = BYTE_COUNT / PIECES


static func empty() -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(BYTE_COUNT)
	mask.fill(0)
	return mask


static func normalized(mask: PackedByteArray) -> PackedByteArray:
	var copy: PackedByteArray = mask.duplicate()
	var old_size: int = copy.size()
	if old_size == BYTE_COUNT:
		return copy
	copy.resize(BYTE_COUNT)
	for i in range(old_size, BYTE_COUNT):
		copy[i] = 0
	return copy


static func has(mask: PackedByteArray, index: int) -> bool:
	if index < 0 or index >= MAX_BITS:
		return false
	var byte_index: int = index >> 3
	if byte_index >= mask.size():
		return false
	return (mask[byte_index] & (1 << (index & 7))) != 0


static func set_bit(mask: PackedByteArray, index: int) -> void:
	if index < 0 or index >= MAX_BITS:
		return
	var byte_index: int = index >> 3
	if byte_index >= mask.size():
		var old_size: int = mask.size()
		mask.resize(BYTE_COUNT)
		for i in range(old_size, BYTE_COUNT):
			mask[i] = 0
	mask[byte_index] |= 1 << (index & 7)


static func clear_bit(mask: PackedByteArray, index: int) -> void:
	if index < 0 or index >= MAX_BITS:
		return
	var byte_index: int = index >> 3
	if byte_index >= mask.size():
		return
	mask[byte_index] &= ~(1 << (index & 7))


static func with_bit(mask: PackedByteArray, index: int) -> PackedByteArray:
	var copy: PackedByteArray = normalized(mask)
	set_bit(copy, index)
	return copy


static func without_bit(mask: PackedByteArray, index: int) -> PackedByteArray:
	var copy: PackedByteArray = normalized(mask)
	clear_bit(copy, index)
	return copy


static func count(mask: PackedByteArray) -> int:
	var total: int = 0
	var limit: int = mini(mask.size(), BYTE_COUNT)
	for byte_index in limit:
		var value: int = mask[byte_index]
		while value != 0:
			value &= value - 1
			total += 1
	return total


static func indices(mask: PackedByteArray) -> PackedInt32Array:
	var found := PackedInt32Array()
	var limit: int = mini(mask.size(), BYTE_COUNT)
	for byte_index in limit:
		var value: int = mask[byte_index]
		if value == 0:
			continue
		for bit in 8:
			if (value & (1 << bit)) != 0:
				found.append((byte_index << 3) + bit)
	return found


static func from_u64(bits: int) -> PackedByteArray:
	var mask: PackedByteArray = empty()
	for byte_index in 8:
		mask[byte_index] = (bits >> (byte_index * 8)) & 0xFF
	return mask


static func to_u64(mask: PackedByteArray) -> int:
	var bits: int = 0
	var limit: int = mini(mask.size(), 8)
	for byte_index in limit:
		bits |= int(mask[byte_index]) << (byte_index * 8)
	return bits


## Bytes of piece `index` (wrapped into 0..PIECES-1), PIECE_BYTES long.
static func piece(mask: PackedByteArray, index: int) -> PackedByteArray:
	var start: int = posmod(index, PIECES) * PIECE_BYTES
	return normalized(mask).slice(start, start + PIECE_BYTES)


## Writes `bytes` (PIECE_BYTES, extra ignored, missing = 0) over piece `index` of `mask`.
static func write_piece(mask: PackedByteArray, index: int, bytes: PackedByteArray) -> void:
	if mask.size() != BYTE_COUNT:
		mask.resize(BYTE_COUNT)
	var start: int = posmod(index, PIECES) * PIECE_BYTES
	for i in PIECE_BYTES:
		mask[start + i] = bytes[i] if i < bytes.size() else 0
