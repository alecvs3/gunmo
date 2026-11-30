extends GutTest
## Pure tests for BotBossOrders (generic boss danger-zone reactions).


func test_bot_leaves_strike_ring_and_stops_once_outside_margin() -> void:
	var zones: Array[Dictionary] = [
		{
			"kind": DangerOverlay.ShapeKind.STRIKE,
			"origin": Vector2.ZERO,
			"radius": 240.0,
			"order": BotBossOrders.ORDER_LEAVE,
		}
	]
	var dir: Vector2 = BotBossOrders.escape_vector(Vector2(100, 0), zones)
	assert_almost_eq(dir.x, 1.0, 0.01, "steers directly away from Strike origin")
	assert_almost_eq(dir.y, 0.0, 0.01)

	var safe: Vector2 = BotBossOrders.escape_vector(Vector2(300, 0), zones)
	assert_eq(safe, Vector2.ZERO, "outside radius + margin needs no escape")


func test_hold_fire_focus_and_keep_distance_orders() -> void:
	var zones: Array[Dictionary] = [
		{"origin": Vector2(50, 50), "order": BotBossOrders.ORDER_HOLD_FIRE},
		{"origin": Vector2(400, 200), "order": BotBossOrders.ORDER_FOCUS},
		{
			"origin": Vector2.ZERO,
			"min_distance": 180.0,
			"max_distance": 420.0,
			"order": BotBossOrders.ORDER_KEEP_DISTANCE,
		},
	]
	assert_true(BotBossOrders.should_hold_fire(zones))
	assert_eq(BotBossOrders.focus_target(zones), Vector2(400, 200))
	assert_almost_eq(BotBossOrders.spacing_vector(Vector2(100, 0), zones).x, 1.0, 0.01)
	assert_almost_eq(BotBossOrders.spacing_vector(Vector2(500, 0), zones).x, -1.0, 0.01)
	assert_eq(BotBossOrders.spacing_vector(Vector2(300, 0), zones), Vector2.ZERO)
