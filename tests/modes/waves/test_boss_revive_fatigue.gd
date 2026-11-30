extends GutTest
## Tests for PR 24: BossModifierCaps and BossReviveFatigue (4.5 s cap, 1.5 s grace, Exhaustion).


func test_boss_modifier_caps_limit_hp_speed_armor_and_disable_regen() -> void:
	var mod := WaveModifier.new()
	mod.health_multiplier = 1.8
	mod.speed_multiplier = 1.45
	mod.damage_taken_multiplier = 0.55
	mod.regen_per_second = 0.02

	var clamped: WaveModifier = BossModifierCaps.clamp_for_boss(mod)
	assert_almost_eq(clamped.health_multiplier, 1.15, 0.001)
	assert_almost_eq(clamped.speed_multiplier, 1.15, 0.001)
	assert_almost_eq(clamped.damage_taken_multiplier, 0.85, 0.001)
	assert_almost_eq(clamped.regen_per_second, 0.0, 0.001)


func test_revive_fatigue_bleed_out_hold_cap_foster_hp_and_exhaustion_cue() -> void:
	assert_almost_eq(BossReviveFatigue.bleed_out_seconds(0), 20.0, 0.01)
	assert_almost_eq(BossReviveFatigue.bleed_out_seconds(1), 16.0, 0.01)
	assert_almost_eq(BossReviveFatigue.bleed_out_seconds(2), 12.0, 0.01)
	assert_almost_eq(BossReviveFatigue.bleed_out_seconds(5), 8.0, 0.01, "floor 8 s")

	assert_almost_eq(BossReviveFatigue.revive_hold_seconds(0), 3.0, 0.01)
	assert_almost_eq(BossReviveFatigue.revive_hold_seconds(3), 3.0, 0.01)
	assert_almost_eq(BossReviveFatigue.revive_hold_seconds(4), 4.0, 0.01)
	assert_almost_eq(BossReviveFatigue.revive_hold_seconds(10), 4.5, 0.01, "capped at 4.5 s")
	assert_almost_eq(BossReviveFatigue.revive_hp_share(1), 0.50, 0.01)
	assert_almost_eq(BossReviveFatigue.revive_hp_share(3), 0.30, 0.01)

	var m := ActMachine.new()
	m.configure([0.75], 100.0)
	assert_eq(BossReviveFatigue.exhaustion_caption(m), "")
	m.step(205.0)
	assert_ne(BossReviveFatigue.exhaustion_caption(m), "")
