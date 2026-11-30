extends GutTest
## Tests for PR 25: BossMusic 5-stem layering & Blackout isolation, ActTransitionFx & FlashBudget.


func test_boss_music_bpm_and_stem_layering_with_blackout_isolation() -> void:
	assert_eq(BossMusic.bpm_for(1), 96)
	assert_eq(BossMusic.bpm_for(2), 104)
	assert_eq(BossMusic.bpm_for(3), 112)

	var act0: PackedFloat32Array = BossMusic.stem_weights(0, false)
	assert_almost_eq(act0[0], 1.0, 0.01)
	assert_almost_eq(act0[1], 0.0, 0.01)

	var act4: PackedFloat32Array = BossMusic.stem_weights(4, false)
	for i in BossMusic.STEM_COUNT:
		assert_almost_eq(act4[i], 1.0, 0.01, "all 5 stems active in Act 5")

	var blackout: PackedFloat32Array = BossMusic.stem_weights(4, true)
	assert_almost_eq(blackout[0], 1.0, 0.01, "solo string stays up in Blackout")
	assert_almost_eq(blackout[1], 0.0, 0.01)


func test_act_transition_shockwave_zoom_punch_and_flash_budget() -> void:
	assert_almost_eq(ActTransitionFx.zoom_punch_factor(0.5, false), 1.0, 0.001)
	assert_almost_eq(ActTransitionFx.zoom_punch_factor(0.5, true), 1.03, 0.001)

	var fb := FlashBudget.new()
	var fx := ActTransitionFx.new()
	add_child_autofree(fx)
	var first_luma: float = fx.play_act_transition(FxPalette.VULNERABLE_GOLD, fb)
	assert_almost_eq(first_luma, 0.20, 0.01)
	var second_luma: float = fx.play_death(3, FxPalette.VULNERABLE_GOLD, fb)
	assert_lt(second_luma, FlashBudget.BRIGHTNESS_THRESHOLD, "WCAG flash budget respected")
