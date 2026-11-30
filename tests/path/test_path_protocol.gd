extends GutTest
## PR 2: WavePath sub-op wire framing, PlayerLoadout multi-source buff stacking, and
## PlayerNetSync.restore() applying Path max_health before clamping replicated health.

const PLAYER_SCENE: PackedScene = preload("res://player/player.tscn")


func test_wave_path_sub_op_round_trip() -> void:
	assert_eq(
		WavePath.decode_request(WavePath.encode_take(127)), {"op": WavePath.OP_TAKE, "index": 127}
	)
	assert_eq(
		WavePath.decode_request(WavePath.encode_refund(42)), {"op": WavePath.OP_REFUND, "index": 42}
	)
	assert_eq(WavePath.decode_request(WavePath.encode_respec_all()), {"op": WavePath.OP_RESPEC_ALL})
	var batch := PackedInt32Array([0, 3, 70, 127])
	var decoded: Dictionary = WavePath.decode_request(WavePath.encode_batch(batch))
	assert_eq(decoded.get("op"), WavePath.OP_TAKE_BATCH)
	assert_eq(decoded.get("indices"), batch)
	# Reject malformed / out-of-range frames.
	assert_eq(WavePath.decode_request(PackedByteArray()), {})
	assert_eq(WavePath.decode_request(PackedByteArray([WavePath.OP_TAKE, 128])), {})
	assert_eq(WavePath.decode_request(PackedByteArray([WavePath.OP_TAKE_BATCH, 0])), {})
	assert_eq(WavePath.decode_request(PackedByteArray([WavePath.OP_RESPEC_ALL, 1])), {})


func test_multi_source_buffs_compose_without_clobbering() -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	var loadout: PlayerLoadout = player.get_loadout()
	var base_speed: float = loadout.effective_player.move_speed
	var base_rate: float = loadout.weapon.weapon_data.fire_rate

	loadout.set_buff_source(&"soldier", 0.15, 0.10, 0.20)
	loadout.set_buff_source(&"path", 0.25, 0.05, 0.10)
	assert_almost_eq(loadout.fire_rate_bonus, 0.40, 1e-6)
	assert_almost_eq(loadout.move_bonus, 0.15, 1e-6)
	assert_almost_eq(loadout.damage_bonus, 0.30, 1e-6)
	assert_almost_eq(loadout.effective_player.move_speed, base_speed * 1.15, 1e-3)
	assert_almost_eq(loadout.weapon.weapon_data.fire_rate, base_rate * 1.40, 1e-3)

	# Clearing soldier buffs must leave path buffs intact.
	loadout.set_buff_source(&"soldier", 0.0, 0.0, 0.0)
	assert_almost_eq(loadout.fire_rate_bonus, 0.25, 1e-6)
	assert_almost_eq(loadout.move_bonus, 0.05, 1e-6)
	assert_almost_eq(loadout.damage_bonus, 0.10, 1e-6)


func test_restore_applies_path_max_health_before_clamping_health() -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	var sync: PlayerNetSync = player.get_node("PlayerNetSync")
	var base_max: int = player.max_health()
	var expected_max: int = roundi(base_max * 1.1)  # Fortitude (index 0) = +10% max HP

	var state: PlayerNetState = sync.capture()
	state.path_owned = PathMask.with_bit(PathMask.empty(), 0)
	state.max_health = expected_max
	state.health = expected_max
	sync.restore(state)

	assert_eq(player.max_health(), expected_max)
	assert_eq(
		player.hud_stats().health,
		expected_max,
		"replicated health must not be clamped to old max_health"
	)
