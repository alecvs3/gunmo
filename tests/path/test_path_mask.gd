extends GutTest
## PathMask: 128-bit packed bitmask operations, copy-on-write safety, and u64 bit-63 round-trip.


func test_empty_and_out_of_range_bits() -> void:
	var mask: PackedByteArray = PathMask.empty()
	assert_eq(mask.size(), PathMask.BYTE_COUNT)
	assert_eq(PathMask.count(mask), 0)
	assert_eq(PathMask.indices(mask), PackedInt32Array())
	for bad in [-1, PathMask.MAX_BITS, 255]:
		assert_false(PathMask.has(mask, bad))
		PathMask.set_bit(mask, bad)
	assert_eq(PathMask.count(mask), 0)


func test_set_clear_across_full_128_bit_range() -> void:
	var mask: PackedByteArray = PathMask.empty()
	var targets: Array[int] = [0, 7, 8, 62, 63, 64, 95, 126, 127]
	for index in targets:
		PathMask.set_bit(mask, index)
	assert_eq(PathMask.count(mask), targets.size())
	assert_eq(PathMask.indices(mask), PackedInt32Array(targets))
	for index in targets:
		assert_true(PathMask.has(mask, index), "bit %d set" % index)
	PathMask.clear_bit(mask, 64)
	PathMask.clear_bit(mask, 127)
	assert_false(PathMask.has(mask, 64))
	assert_false(PathMask.has(mask, 127))
	assert_true(PathMask.has(mask, 63))
	assert_eq(PathMask.count(mask), targets.size() - 2)


func test_with_and_without_bit_do_not_mutate_source() -> void:
	var original: PackedByteArray = PathMask.empty()
	var added: PackedByteArray = PathMask.with_bit(original, 70)
	assert_false(PathMask.has(original, 70), "original untouched")
	assert_true(PathMask.has(added, 70))
	var removed: PackedByteArray = PathMask.without_bit(added, 70)
	assert_true(PathMask.has(added, 70), "added untouched")
	assert_false(PathMask.has(removed, 70))


func test_normalized_pads_short_arrays() -> void:
	var tiny := PackedByteArray([0b101])
	var norm: PackedByteArray = PathMask.normalized(tiny)
	assert_eq(norm.size(), PathMask.BYTE_COUNT)
	assert_eq(PathMask.indices(norm), PackedInt32Array([0, 2]))


func test_u64_bridge_preserves_bit_63() -> void:
	var bits: int = (1 << 0) | (1 << 31) | (1 << 62) | (1 << 63)
	var mask: PackedByteArray = PathMask.from_u64(bits)
	assert_true(PathMask.has(mask, 0))
	assert_true(PathMask.has(mask, 31))
	assert_true(PathMask.has(mask, 62))
	assert_true(PathMask.has(mask, 63))
	assert_false(PathMask.has(mask, 64))
	assert_eq(PathMask.to_u64(mask), bits)


func test_pieces_cover_the_mask_and_write_back_in_place() -> void:
	var mask: PackedByteArray = PathMask.empty()
	for i in PathMask.BYTE_COUNT:
		mask[i] = i + 1
	var rebuilt: PackedByteArray = PathMask.empty()
	for index in PathMask.PIECES:
		var bytes: PackedByteArray = PathMask.piece(mask, index)
		assert_eq(bytes.size(), PathMask.PIECE_BYTES)
		PathMask.write_piece(rebuilt, index, bytes)
	assert_eq(rebuilt, mask)
	assert_eq(PathMask.piece(mask, PathMask.PIECES + 1), PathMask.piece(mask, 1), "wraps")


func test_public_snapshots_rebuild_the_whole_mask_in_one_round() -> void:
	var state := PlayerNetState.new()
	for bit in [0, 9, 40, 77, 127]:
		PathMask.set_bit(state.path_owned, bit)
	var shown: PackedByteArray = PathMask.empty()
	for tick in range(5, 5 + PathMask.PIECES):
		state.path_piece = tick % PathMask.PIECES
		var buffer := StreamPeerBuffer.new()
		state.encode_public(buffer)
		assert_eq(buffer.data_array.size(), PlayerNetState.PUBLIC_SIZE)
		var back := PlayerNetState.new()
		back.decode_public(NetCodec.buffer_from(buffer.data_array))
		PathMask.write_piece(
			shown, back.path_piece, PathMask.piece(back.path_owned, back.path_piece)
		)
	assert_eq(shown, state.path_owned, "every piece arrived once")
