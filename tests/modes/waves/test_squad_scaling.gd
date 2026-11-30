extends GutTest
## Tests for PR 26: 1P-4P SquadScaling (svals), boss HP probe formula, and 6-act strain targets.


func test_squad_scaling_svals_differentiate_solo_duo_trio_and_squad() -> void:
	assert_almost_eq(SquadScaling.enemy_hp_mult(1), 0.85, 0.001)
	assert_almost_eq(SquadScaling.enemy_hp_mult(2), 1.00, 0.001)
	assert_almost_eq(SquadScaling.enemy_hp_mult(3), 1.20, 0.001)
	assert_almost_eq(SquadScaling.enemy_hp_mult(4), 1.40, 0.001)
	assert_eq(SquadScaling.max_alive_cap(1), 30)
	assert_eq(SquadScaling.max_alive_cap(2), 40)
	assert_eq(SquadScaling.max_alive_cap(3), 48)
	assert_eq(SquadScaling.max_alive_cap(4), 56)
	assert_gt(SquadScaling.spawn_interval_mult(1), SquadScaling.spawn_interval_mult(4))
	assert_gt(SquadScaling.wave_difficulty_scale(4), SquadScaling.wave_difficulty_scale(3))


func test_alive_cap_never_passes_the_schedule_limit() -> void:
	assert_eq(SquadScaling.alive_cap(40, 8), 40, "a stress schedule keeps its 40")
	assert_eq(SquadScaling.alive_cap(72, 8), 72, "a high limit lets the team size decide")
	assert_eq(SquadScaling.alive_cap(72, 4), 56)
	assert_eq(SquadScaling.alive_cap(10, 2), 10)
	assert_eq(SquadScaling.alive_cap(40, 0), 40, "no players: the schedule's limit")


func test_boss_hp_probe_formula_and_6_act_strain_curve() -> void:
	var hp_duo: int = SquadScaling.boss_hp_from_probe(210.0, 3200.0, 2)
	assert_eq(hp_duo, roundi(210.0 * 3200.0 * 0.35))
	assert_lt(SquadScaling.boss_hp_from_probe(210.0, 3200.0, 1), hp_duo)
	assert_gt(SquadScaling.boss_hp_from_probe(210.0, 3200.0, 4), hp_duo)

	assert_almost_eq(SquadScaling.target_strain_for_wave(1), -18.0, 0.1)
	assert_almost_eq(SquadScaling.target_strain_for_wave(10), -10.0, 0.1)
	assert_lt(
		SquadScaling.target_strain_for_wave(11),
		SquadScaling.target_strain_for_wave(10),
		"post-boss breather"
	)
	assert_almost_eq(SquadScaling.target_strain_for_wave(20), 10.0, 0.1)
	assert_almost_eq(SquadScaling.target_strain_for_wave(25), 20.0, 0.1, "Wave 25 hard climax")
