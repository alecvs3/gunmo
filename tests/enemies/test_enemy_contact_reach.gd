extends GutTest
## EnemyContact.reach_box: the cheap first check of fair contact must never skip a touch the
## exact check would find. It holds if every place the remote human can be judged at (any stamp,
## sampled from their history) lies inside the box, grown by the same reach.

const RADIUS: float = 12.0
const HALF := Vector2(18, 18)


func _history(points: Array[Vector2]) -> PositionHistory:
	var history := PositionHistory.new()
	for i in points.size():
		history.record(100 + i, points[i], true)
	return history


func test_every_sampled_place_lies_inside_the_box() -> void:
	var history := _history([Vector2(0, 0), Vector2(40, -10), Vector2(90, 30), Vector2(60, 80)])
	var box: Rect2 = EnemyContact.reach_box(history, RADIUS, HALF)
	var reach: float = RADIUS + HALF.length()
	for step in 61:
		var tick: float = 95.0 + step * 0.2
		var place: PositionHistory.Place = history.sample(tick)
		var near := Rect2(place.position, Vector2.ZERO).grow(reach)
		assert_true(box.encloses(near), "tick %.1f" % tick)


func test_a_far_box_is_missed_and_a_near_one_hit() -> void:
	var box: Rect2 = EnemyContact.reach_box(_history([Vector2(0, 0), Vector2(20, 0)]), RADIUS, HALF)
	assert_false(box.intersects(Rect2(500, 500, 10, 10), true), "an enemy far away is skipped")
	assert_true(box.intersects(Rect2(30, 10, 10, 10), true), "one within reach is checked")


func test_the_box_follows_old_places_until_they_drop_out() -> void:
	var history := PositionHistory.new()
	history.capacity = 4
	for i in 4:
		history.record(i, Vector2(i * 100, 0), true)
	var box: Rect2 = EnemyContact.reach_box(history, RADIUS, HALF)
	assert_true(box.has_point(Vector2(0, 0)), "the oldest place still counts")
	assert_true(box.has_point(Vector2(300, 0)), "the newest place counts")
