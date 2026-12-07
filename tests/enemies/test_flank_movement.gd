extends GutTest
## The Flanker's movement (FlankMovement): where it walks, given where it and its target are.


func _flank() -> FlankMovement:
	var flank := FlankMovement.new()
	flank.ring_radius = 200.0
	flank.behind_degrees = 45.0
	flank.strike_distance = 100.0
	flank.swing_degrees = 60.0
	flank.front_degrees = 20.0
	return flank


func test_flank_circles_from_the_front_and_splits_by_id() -> void:
	var flank := _flank()
	# The target at the origin aims right (+x), straight at the flanker.
	var own := Vector2(500, 0)
	var even: Vector2 = flank.goal_towards(own, Vector2.ZERO, 0.0, 4)
	var odd: Vector2 = flank.goal_towards(own, Vector2.ZERO, 0.0, 7)
	assert_almost_eq(even, Vector2.from_angle(deg_to_rad(60.0)) * 200.0, Vector2.ONE * 0.01)
	assert_almost_eq(odd, Vector2.from_angle(deg_to_rad(-60.0)) * 200.0, Vector2.ONE * 0.01)


func test_flank_goes_the_shorter_way_round() -> void:
	var flank := _flank()
	# Target aims right; the flanker stands above it (+y is down, so -y is up) at 90 degrees
	# from the aim: its back (180) is closer going the way angles shrink (-90 -> -180).
	var goal: Vector2 = flank.goal_towards(Vector2(0, -300), Vector2.ZERO, 0.0, 4)
	assert_almost_eq(goal, Vector2.from_angle(deg_to_rad(-150.0)) * 200.0, Vector2.ONE * 0.01)
	# The id only matters straight in front.
	assert_eq(flank.goal_towards(Vector2(0, -300), Vector2.ZERO, 0.0, 7), goal)


func test_flank_runs_in_from_behind_or_up_close() -> void:
	var flank := _flank()
	var target := Vector2(50, 50)
	var behind: Vector2 = target + Vector2.from_angle(deg_to_rad(150.0)) * 400.0
	assert_eq(flank.goal_towards(behind, target, 0.0, 1), target, "behind: run in")
	var close: Vector2 = target + Vector2(80, 0)
	assert_eq(flank.goal_towards(close, target, 0.0, 1), target, "in front but close: run in")


func test_flank_never_steps_past_the_back() -> void:
	var flank := _flank()
	# 60 degrees from the back: a full 60-degree step lands right on it, not past.
	var own: Vector2 = Vector2.from_angle(deg_to_rad(120.0)) * 300.0
	var goal: Vector2 = flank.goal_towards(own, Vector2.ZERO, 0.0, 1)
	assert_almost_eq(goal, Vector2(-200, 0), Vector2.ONE * 0.01)


func test_flank_side_rule() -> void:
	var band: float = deg_to_rad(20.0)
	assert_eq(FlankMovement.flank_side(1.0, 3, band), 1.0)
	assert_eq(FlankMovement.flank_side(-1.0, 2, band), -1.0)
	assert_eq(FlankMovement.flank_side(PI - 0.1, 3, band), -1.0, "in front: odd id")
	assert_eq(FlankMovement.flank_side(-PI + 0.1, 2, band), 1.0, "in front: even id")


func test_flank_plain_goal_assumes_it_is_seen() -> void:
	# Without the aim it treats the target as facing it, so it still circles.
	var goal: Vector2 = _flank().goal(Vector2(500, 0), Vector2.ZERO)
	assert_almost_eq(goal.length(), 200.0, 0.01)
	assert_ne(goal, Vector2.ZERO)


func test_other_movements_ignore_aim_and_id() -> void:
	var chase := ChaseMovement.new()
	assert_eq(chase.goal_towards(Vector2.ZERO, Vector2(9, 9), 1.0, 3), Vector2(9, 9))
	assert_eq(EnemyMotion.aim_of(autofree(Node2D.new())), 0.0, "a target that doesn't aim")
