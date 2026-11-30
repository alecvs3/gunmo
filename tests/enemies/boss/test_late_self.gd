extends GutTest
## Tests for PR 20: PathRecorder (3.5 s delay) and LateSelfAbility (4-ghost cap, touch cooldown).


func test_path_recorder_returns_position_from_3_5_seconds_ago() -> void:
	var rec := PathRecorder.new()
	rec.record(1, 0.0, Vector2(0, 0))
	rec.record(1, 1.0, Vector2(100, 0))
	rec.record(1, 2.0, Vector2(200, 0))
	assert_null(rec.position_delayed(1, 2.5), "not enough history yet")
	assert_eq(rec.position_delayed(1, 4.5), Vector2(100, 0))


func test_late_self_caps_at_4_ghosts_and_applies_hit_cooldown() -> void:
	var ls := LateSelfAbility.new()
	for p in [1, 2, 3, 4, 5]:
		ls.recorder.record(p, 0.0, Vector2(float(p) * 100.0, 0.0))
	ls.start({})
	ls.update_ghosts([1, 2, 3, 4, 5], 4.0)
	assert_eq(ls.ghost_positions.size(), LateSelfAbility.MAX_GHOSTS)
	assert_true(ls.check_touch(1, Vector2(100, 0)))
	assert_false(ls.check_touch(1, Vector2(100, 0)), "cooldown prevents multi-hit")
	ls.step({}, 1.6)
	assert_true(ls.check_touch(1, Vector2(100, 0)), "can hit again after cooldown")
