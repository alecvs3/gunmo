extends GutTest


func test_a_slot_thinks_once_every_few_ticks() -> void:
	var turns: int = 0
	for tick in 60:
		if EnemyThink.turn_of(tick, 1):
			turns += 1
	assert_eq(turns, 60 / EnemyThink.EVERY_TICKS, "15 thoughts a second at 60 Hz")


func test_a_crowd_spreads_its_thinking_over_the_ticks() -> void:
	var minds: Array[EnemyThink] = []
	for id in 40:
		var mind := EnemyThink.new()
		mind.configure(id + 1)
		minds.append(mind)
	for tick in EnemyThink.EVERY_TICKS:
		var thinking: int = minds.filter(func(m: EnemyThink) -> bool: return m.is_turn(tick)).size()
		assert_eq(thinking, 40 / EnemyThink.EVERY_TICKS, "tick %d" % tick)


func test_every_enemy_thinks_in_any_run_of_ticks() -> void:
	for id in [0, 1, 7, 123456, -3]:
		var mind := EnemyThink.new()
		mind.configure(id)
		var thought: bool = false
		for tick in range(1000, 1000 + EnemyThink.EVERY_TICKS):
			thought = thought or mind.is_turn(tick)
		assert_true(thought, "id %d" % id)


func test_no_target_is_not_worth_chasing() -> void:
	assert_false(EnemyThink.still_chasing(null))


func test_a_living_player_is_still_chased() -> void:
	var player := Node2D.new()
	add_child_autofree(player)
	player.add_to_group(Groups.LIVING_PLAYERS)
	assert_true(EnemyThink.still_chasing(player))


func test_a_downed_player_is_dropped_at_once() -> void:
	var player := Node2D.new()
	add_child_autofree(player)
	assert_false(EnemyThink.still_chasing(player), "not in the living players' group")
