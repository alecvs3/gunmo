extends GutTest
## Pure rules tests for AbilityBag and ActMachine.


func test_ability_bag_never_repeats_back_to_back_and_is_seeded() -> void:
	var bag_a := AbilityBag.new()
	var bag_b := AbilityBag.new()
	var pool: Array[StringName] = [&"strike", &"shield", &"supper"]
	bag_a.configure(pool, 42)
	bag_b.configure(pool, 42)
	var prev: StringName = &""
	for _i in 30:
		var a: StringName = bag_a.draw()
		var b: StringName = bag_b.draw()
		assert_eq(a, b, "same seed draws same order")
		assert_ne(a, prev, "never repeats back-to-back")
		prev = a


func test_act_machine_enforces_min_duration_and_locks_forward() -> void:
	var m := ActMachine.new()
	m.configure([0.75, 0.50, 0.25], 88.0)
	assert_eq(m.hp_floor(10000), 7500)
	m.step(3.0)
	assert_false(m.try_advance(7500, 10000, false), "blocked before 6 s minimum")
	m.step(3.1)
	assert_false(m.try_advance(7500, 10000, true), "blocked while ability running")
	assert_true(m.try_advance(7500, 10000, false), "advances once 6 s elapsed and idle")
	assert_eq(m.act_index, 1)
	assert_eq(m.hp_floor(10000), 5000)


func test_soft_enrage_and_healing_exhaustion_and_stun_returns() -> void:
	var m := ActMachine.new()
	m.configure([0.75], 100.0)
	assert_almost_eq(m.gap_multiplier(), 1.0, 0.001)
	assert_almost_eq(m.healing_multiplier(), 1.0, 0.001)

	m.step(155.0)
	assert_almost_eq(m.gap_multiplier(), 0.90, 0.001)
	assert_false(m.is_exhaustion_active())

	m.step(75.0)  # fight_elapsed = 230 -> 30 s into 60 s exhaustion fade
	assert_true(m.is_exhaustion_active())
	assert_almost_eq(m.healing_multiplier(), 0.50, 0.01)

	m.step(200.0)
	assert_almost_eq(m.gap_multiplier(), 0.60, 0.001, "soft enrage floor")
	assert_almost_eq(m.healing_multiplier(), 0.0, 0.001, "healing fades to zero")

	assert_almost_eq(m.consume_stun_scale(&"wall"), 1.0, 0.001)
	assert_almost_eq(m.consume_stun_scale(&"wall"), 0.6, 0.001)
	assert_almost_eq(m.consume_stun_scale(&"wall"), 0.4, 0.001)
	assert_almost_eq(m.consume_stun_scale(&"wall"), 0.4, 0.001)
