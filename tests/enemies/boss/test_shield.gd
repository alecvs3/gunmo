extends GutTest
## Tests for ShieldRules and ShieldAbility (no deadlock, 12-add reward cap, scaling).


func test_shield_hp_scales_with_players_and_second_shield_is_60_percent() -> void:
	assert_eq(ShieldRules.shield_hp_for(2100, 2, false), 2100)
	assert_eq(ShieldRules.shield_hp_for(2100, 2, true), 1260)
	assert_gt(ShieldRules.shield_hp_for(2100, 4, false), 3800)


func test_called_caps_and_reward_limit_prevent_farming() -> void:
	assert_eq(ShieldRules.max_called_alive(2), 14)
	assert_eq(ShieldRules.max_called_alive(12), ShieldRules.MAX_CALLED_CAP)
	assert_true(ShieldRules.grants_reward(0))
	assert_true(ShieldRules.grants_reward(11))
	assert_false(ShieldRules.grants_reward(12), "13th called add gives no reward or stack")
	assert_lt(ShieldRules.swarm_interval(16.0), ShieldRules.swarm_interval(0.0))


func test_shield_ability_grants_vulnerable_on_break() -> void:
	var director := BossDirector.new()
	add_child_autofree(director)
	var shield := ShieldAbility.new()
	shield.configure(1000, 2)
	var rewarded_count: Array[int] = [0]
	var unrewarded_count: Array[int] = [0]
	shield.add_spawner = func(_at: Vector2, rewarded: bool) -> void:
		if rewarded:
			rewarded_count[0] += 1
		else:
			unrewarded_count[0] += 1

	var ctx: Dictionary = {"director": director}
	shield.start(ctx)
	assert_true(director.damage_gate.has_shield())
	# Force-break shield via DamageGate and verify ShieldAbility ends and sets Vulnerable.
	director.damage_gate.step_shield(61.0)
	assert_false(shield.step(ctx, 0.1))
	assert_almost_eq(director.damage_gate.vulnerable_multiplier, 1.5, 0.01)
