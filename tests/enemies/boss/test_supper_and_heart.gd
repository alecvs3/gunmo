extends GutTest
## Tests for PR 19: Supper dish buffs / starve stun and Runaway Heart scaling.


func test_supper_buffs_from_tank_and_bomber_and_stuns_on_empty_plate() -> void:
	var director := BossDirector.new()
	add_child_autofree(director)
	var supper := SupperAbility.new()

	supper.apply_dish(&"tank", director)
	assert_almost_eq(supper.damage_taken_factor, 0.70, 0.01)
	assert_false(supper.strikes_drop_bombs)

	supper.apply_dish(&"bomber", director)
	assert_almost_eq(supper.damage_taken_factor, 1.0, 0.01)
	assert_true(supper.strikes_drop_bombs)

	supper.apply_dish(&"", director)
	assert_almost_eq(director.damage_gate.vulnerable_multiplier, 1.5, 0.01, "empty plate starves")


func test_runaway_heart_scales_heart_count_and_makes_body_invulnerable() -> void:
	assert_eq(RunawayHeartAbility.hearts_for_players(2), 1)
	assert_eq(RunawayHeartAbility.hearts_for_players(4), 2)
	assert_eq(RunawayHeartAbility.hearts_for_players(8), 3)

	var heart := RunawayHeartAbility.new()
	heart.player_count = 4
	heart.start({})
	assert_true(heart.body_invulnerable)
	assert_eq(heart.heart_positions.size(), 2)
	assert_false(heart.step({}, 15.0))
	assert_false(heart.body_invulnerable)
