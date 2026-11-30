extends GutTest
## Tests for StrikeRules fairness/damage, BoltGeometry determinism, and BossAudio silence.


func test_strike_damage_uses_larger_of_flat_or_share_and_never_oneshots_full_hp() -> void:
	# 100 HP player, no armor: 70% = 70 > flat 45 -> 70
	assert_eq(StrikeRules.damage_for(45, 0.70, 100, 1.0), 70)
	# 50 HP player: 70% = 35 < flat 45 -> 45
	assert_eq(StrikeRules.damage_for(45, 0.70, 50, 1.0), 45)
	# 40 HP player: flat 45 would kill from full -> capped at max_hp - 1 = 39
	assert_eq(StrikeRules.damage_for(45, 0.70, 40, 1.0), 39)
	# Armor reduces the % share by sqrt(armor_mult): 200 HP, 0.64 share, 0.25 armor -> sqrt=0.5 -> 64
	assert_eq(StrikeRules.damage_for(60, 0.64, 200, 0.25), 64)


func test_scripted_escape_survives_20_of_20_at_220px_and_160ms_latency() -> void:
	for radius in [240.0, 270.0, 280.0]:
		assert_gt(
			StrikeRules.escape_margin_px(radius, 220.0, 0.16, 0.20),
			0.0,
			"R=%.0f escapable at 220 px/s with 160 ms latency" % radius
		)
	for trial in 20:
		var angle: float = TAU * float(trial) / 20.0
		var dir := Vector2.from_angle(angle)
		var move_time: float = StrikeRules.WARNING_SECONDS - 0.16 - 0.20
		var final_pos: Vector2 = dir * (220.0 * move_time)
		assert_false(
			StrikeRules.is_inside_judged(final_pos, Vector2.ZERO, 280.0),
			"trial %d escaped R=280" % trial
		)


func test_bolt_geometry_is_seeded_and_produces_branches() -> void:
	var a: Array[PackedVector2Array] = BoltGeometry.generate(Vector2.ZERO, Vector2(0, 240), 77)
	var b: Array[PackedVector2Array] = BoltGeometry.generate(Vector2.ZERO, Vector2(0, 240), 77)
	assert_gt(a.size(), 3, "trunk + multi-depth branches")
	assert_eq(a, b, "deterministic for same seed")


func test_boss_audio_strike_silence_dips_and_restores() -> void:
	var audio := BossAudio.new()
	audio.start_strike_silence()
	assert_true(audio.is_silence_active())
	var music_idx: int = AudioServer.get_bus_index(&"Music")
	var cues_idx: int = AudioServer.get_bus_index(&"BossCues")
	assert_almost_eq(AudioServer.get_bus_volume_db(music_idx), BossAudio.SILENCE_DB, 0.5)
	assert_gt(AudioServer.get_bus_volume_db(cues_idx), -10.0, "BossCues stays open")
	audio.restore_buses()
	assert_false(audio.is_silence_active())
	assert_gt(AudioServer.get_bus_volume_db(music_idx), -10.0, "Music restored")
	audio.free()
