extends GutTest
## Tests for PullRules and PullAbility (interrupt, clearance cap, spit-out, solo mercy).


func test_clearance_caps_strength_and_spit_out_is_240px() -> void:
	assert_almost_eq(PullRules.strength_for_clearance(1.2, 500.0), 1.2, 0.001)
	assert_lt(PullRules.strength_for_clearance(1.2, 220.0), 0.9, "narrow Pit weakens Pull")
	var spit: Vector2 = PullRules.spit_out_position(Vector2.ZERO, Vector2.RIGHT)
	assert_almost_eq(spit.x, 240.0, 0.01)


func test_interrupt_snaps_pull_shut_and_fires_hero_callout() -> void:
	var ff := ForceFields.new()
	var pull := PullAbility.new()
	pull.force_fields = ff
	pull.configure(1.0, 2500, 2, true, false)
	var callouts: Array[String] = []
	pull.on_hero_callout = func(msg: String) -> void: callouts.append(msg)

	pull.start({})
	pull.step({}, 2.1)  # past 2.0 s inhale -> field registered
	assert_false(pull.record_interrupt_damage(1500, "Alex"))
	assert_true(pull.record_interrupt_damage(1100, "Alex"))
	assert_eq(callouts.size(), 1)
	assert_true(callouts[0].contains("Alex"))


func test_solo_mercy_once_on_wave_20_and_listener_vs_understudy_mouth_shut() -> void:
	var listener_pull := PullAbility.new()
	listener_pull.configure(1.0, 2500, 1, true, true)
	listener_pull.start({})
	var first: Dictionary = listener_pull.resolve_contact(Vector2(30, 0), true)
	assert_true(bool(first["mercy_saved"]), "first solo wave-20 contact triggers mercy")
	listener_pull.start({})
	var second: Dictionary = listener_pull.resolve_contact(Vector2(30, 0), true)
	assert_false(bool(second["mercy_saved"]), "mercy is once per fight")
	assert_true(bool(second["mouth_shut"]), "Listener shuts mouth after first victim")

	var understudy_pull := PullAbility.new()
	understudy_pull.configure(1.2, 5500, 2, false, false)
	understudy_pull.start({})
	var u_hit: Dictionary = understudy_pull.resolve_contact(Vector2(30, 0), false)
	assert_false(bool(u_hit["mouth_shut"]), "Understudy mouth stays open")
