extends GutTest
## BossEvents wire codec, garbage-input safety, late-joiner snapshot sync, and debug launch args.


func test_boss_event_round_trip_and_fixed_size() -> void:
	var ev := BossEvents.EventData.new()
	ev.kind = BossEvents.Kind.CAST_START
	ev.boss_id = 2
	ev.act_index = 3
	ev.ability_id = BossEvents.AbilityWire.STRIKE
	ev.start_tick = 12345
	ev.duration = 2.0
	ev.radius = 270.0
	ev.origin = Vector2(320.5, -140.25)
	ev.value_a = 7000
	ev.value_b = 18000

	var bytes: PackedByteArray = BossEvents.encode(ev)
	assert_eq(bytes.size(), BossEvents.PACKET_SIZE)
	var out: BossEvents.EventData = BossEvents.decode(bytes)
	assert_not_null(out)
	assert_eq(out.kind, ev.kind)
	assert_eq(out.boss_id, 2)
	assert_eq(out.act_index, 3)
	assert_eq(out.ability_id, BossEvents.AbilityWire.STRIKE)
	assert_eq(out.start_tick, 12345)
	assert_almost_eq(out.duration, 2.0, 0.001)
	assert_almost_eq(out.radius, 270.0, 0.001)
	assert_almost_eq(out.origin.x, 320.5, 0.01)
	assert_eq(out.value_a, 7000)
	assert_eq(out.value_b, 18000)


func test_decode_rejects_short_or_corrupt_packets() -> void:
	assert_null(BossEvents.decode(PackedByteArray()))
	assert_null(BossEvents.decode(PackedByteArray([1, 2, 3])))
	var bad := PackedByteArray()
	bad.resize(BossEvents.PACKET_SIZE)
	bad[0] = 250  # invalid Kind
	assert_null(BossEvents.decode(bad))


func test_late_joiner_snapshot_syncs_boss_stage() -> void:
	var profile := BossProfile.new()
	profile.boss_id = 1
	profile.act_thresholds = PackedFloat32Array([0.75, 0.50, 0.25])
	var director := BossDirector.new()
	var host_stage := BossStage.new()
	director.stage = host_stage
	add_child_autofree(host_stage)
	add_child_autofree(director)

	var chaser: ChaserEnemy = load("res://enemies/chaser.tscn").instantiate()
	chaser.enemy_data = load("res://enemies/data/bosses/brood_mother.tres")
	add_child_autofree(chaser)

	director.start_fight(chaser, profile, 99, 2)
	director.damage_gate.open_shield(2100)
	var snap: BossEvents.EventData = director.build_snapshot_event()

	var late_stage := BossStage.new()
	add_child_autofree(late_stage)
	late_stage.apply_event(BossEvents.decode(BossEvents.encode(snap)))
	assert_true(late_stage.active)
	assert_eq(late_stage.boss_id, 1)
	assert_eq(late_stage.act_index, 2)
	assert_eq(late_stage.shield_hp, 2100)
	assert_eq(late_stage.shield_max_hp, 2100)


func test_launch_args_parse_boss_debug_flags() -> void:
	var opts: LaunchArgs.Options = LaunchArgs.parse(
		PackedStringArray(["--host", "--boss", "Foster", "--act", "2", "--seed", "77", "--god"]),
		7000
	)
	assert_eq(opts.boss_debug, "foster")
	assert_eq(opts.boss_act, 2)
	assert_eq(opts.boss_seed, 77)
	assert_true(opts.has_boss_seed)
	assert_true(opts.god_mode)
