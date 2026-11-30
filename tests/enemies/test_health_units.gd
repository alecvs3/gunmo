extends GutTest
## HealthUnits packing/unpacking over EnemyNetState's u16 health and per-player boss scaling.


func test_small_hp_uses_unit_size_one() -> void:
	assert_eq(HealthUnits.unit_size(500), 1)
	assert_eq(HealthUnits.to_units(321, 500), 321)
	assert_eq(HealthUnits.from_units(321, 500), 321)


func test_150k_and_920k_hp_survive_u16_network_round_trip() -> void:
	for max_hp in [150000, 236000, 920400]:
		var full_units: int = HealthUnits.to_units(max_hp, max_hp)
		var state := EnemyNetState.new()
		state.health = full_units
		var buf := StreamPeerBuffer.new()
		state.encode(buf)
		buf.seek(0)
		var decoded := EnemyNetState.new()
		decoded.decode(buf)
		var unpacked: int = HealthUnits.from_units(decoded.health, max_hp)
		assert_eq(unpacked, max_hp, "full %d HP survives wire" % max_hp)

		var low_units: int = HealthUnits.to_units(1, max_hp)
		assert_eq(low_units, 1, "1 HP never packs as 0 (dead)")
		assert_eq(HealthUnits.to_units(0, max_hp), 0)


func test_boss_scale_for_players() -> void:
	assert_almost_eq(HealthUnits.boss_scale_for(1), 0.55, 0.001)
	assert_almost_eq(HealthUnits.boss_scale_for(2), 1.0, 0.001)
	assert_almost_eq(HealthUnits.boss_scale_for(3), 1.45, 0.001)
	assert_almost_eq(HealthUnits.boss_scale_for(4), 1.95, 0.001)
	assert_gt(HealthUnits.boss_scale_for(8), 3.5)
	assert_gt(HealthUnits.boss_scale_for(10), HealthUnits.boss_scale_for(8))
