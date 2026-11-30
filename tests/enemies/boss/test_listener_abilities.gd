extends GutTest
## Tests for PR 16: The Click (cancelled reload / swap, wall stun), Hold Your Fire, RotatingShield.


func test_the_click_counts_cancelled_reload_and_diminishes_wall_stun() -> void:
	var director := BossDirector.new()
	add_child_autofree(director)
	director.act_machine.configure([0.80, 0.58], 140.0)

	var click := TheClickAbility.new()
	click.start({})
	assert_true(
		click.notify_reload(2, Vector2(100, 0), true), "cancelled reload/swap triggers Click"
	)
	assert_eq(click.locked_peer_id, 2)
	click.step({}, 1.1)  # warning -> dashing
	assert_almost_eq(click.on_wall_impact(director), 3.5, 0.01)

	click.start({})
	click.notify_reload(2, Vector2(100, 0), false)
	click.step({}, 1.1)
	assert_almost_eq(click.on_wall_impact(director), 3.5 * 0.6, 0.01, "second wall stun is 60%")


func test_the_click_silent_fallback_targets_loudest_shooter() -> void:
	var click := TheClickAbility.new()
	click.start({})
	click.record_shot(1, Vector2(50, 0))
	click.record_shot(3, Vector2(200, 0))
	click.record_shot(3, Vector2(200, 0))
	click.step({}, 4.1)
	assert_eq(click.locked_peer_id, 3)


func test_hold_your_fire_caps_at_15_bolts_and_rotating_shield_gaps() -> void:
	var hyf := HoldYourFireAbility.new()
	var fired: Array[Dictionary] = []
	hyf.on_spit_barrage = func(b: Dictionary) -> void: fired.append(b)
	hyf.start({})
	assert_true(BotBossOrders.should_hold_fire(hyf.danger_zones()))
	hyf.record_player_hit(1, 50000)
	hyf.record_player_hit(2, 240)
	hyf.step({}, 3.1)
	assert_eq(fired[0][1], HoldYourFireAbility.MAX_BOLTS_PER_PLAYER)
	assert_eq(fired[0][2], 2)

	assert_true(RotatingShieldRules.passes_through_gap(0.1, 0.0))
	assert_true(RotatingShieldRules.passes_through_gap(PI - 0.1, 0.0))
	assert_false(RotatingShieldRules.passes_through_gap(PI * 0.5, 0.0))
