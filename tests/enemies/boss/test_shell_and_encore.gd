extends GutTest
## Tests for PR 21: Shell Game determinism + Blast anti-cheese, and Encore 4-wedge sequence.


func test_shell_game_shuffle_is_deterministic_and_ignores_blast_cheese() -> void:
	var a: Dictionary = ShellGameAbility.build_shuffle(1234)
	var b: Dictionary = ShellGameAbility.build_shuffle(1234)
	assert_eq(a["swaps"], b["swaps"], "every screen shows the exact same shuffle")
	assert_eq(a["real_dome"], b["real_dome"])

	var director := BossDirector.new()
	add_child_autofree(director)
	var sg := ShellGameAbility.new()
	sg.start({})
	sg.step({}, 3.7)  # past 4 x 0.9 s swaps -> pick open
	assert_true(sg.is_pick_open())
	assert_eq(sg.pick_dome(sg.real_dome, HitOrigin.Type.BLAST, director), &"ignored")
	assert_eq(sg.pick_dome(sg.real_dome, HitOrigin.Type.GUN, director), &"right")
	assert_almost_eq(director.damage_gate.vulnerable_multiplier, 1.5, 0.01)


func test_encore_sequence_is_seeded_and_strikes_in_order() -> void:
	var s1: Array[int] = EncoreAbility.sequence_from_seed(55)
	var s2: Array[int] = EncoreAbility.sequence_from_seed(55)
	assert_eq(s1, s2)
	assert_eq(EncoreAbility.wedge_for_angle(0.2), 0)
	assert_eq(EncoreAbility.wedge_for_angle(PI * 0.75), 1)

	var enc := EncoreAbility.new()
	enc.start({})
	assert_eq(enc.active_strike_wedge(), -1, "preview phase")
	enc.step({}, 3.1)  # past 3.0 s preview -> first strike wedge
	assert_eq(enc.active_strike_wedge(), enc.sequence[0])
