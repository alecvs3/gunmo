extends GutTest
## Tests for FlashBudget, ScreenFx immunity & total-weight cap, and Layer 5 < Layer 8 ordering.


func test_flash_budget_limits_to_one_major_flash_per_second() -> void:
	var fb := FlashBudget.new()
	assert_almost_eq(fb.request(0.40), 0.40, 0.001, "first flash allowed")
	fb.step(0.2)
	assert_lt(fb.request(0.40), FlashBudget.BRIGHTNESS_THRESHOLD, "second within 1 s throttled")
	fb.step(0.9)
	assert_almost_eq(fb.request(0.40), 0.40, 0.001, "allowed again after 1 s")


func test_screen_fx_enforces_6s_immunity_and_1_5_weight_cap() -> void:
	var fx := ScreenFx.new()
	assert_true(fx.apply(ScreenFx.Kind.STATIC, 1.5))
	fx.step(1.6)
	assert_false(fx.is_active(ScreenFx.Kind.STATIC))
	assert_true(fx.is_immune(ScreenFx.Kind.STATIC))
	assert_false(fx.apply(ScreenFx.Kind.STATIC, 1.5), "blocked during 6 s immunity")
	fx.step(6.1)
	assert_true(fx.apply(ScreenFx.Kind.STATIC, 1.5), "allowed once immunity expires")

	fx.apply(ScreenFx.Kind.DREAD, 3.0)
	fx.apply(ScreenFx.Kind.DIZZY, 1.5)
	var w: Dictionary[int, float] = fx.weights(1.0)
	var sum: float = 0.0
	for v in w.values():
		sum += v
	assert_almost_eq(sum, ScreenFx.MAX_TOTAL_WEIGHT, 0.01, "total weight capped at 1.5")


func test_screen_fx_layer_draws_strictly_below_danger_overlay() -> void:
	var fx_layer := ScreenFxLayer.new()
	var danger := DangerOverlay.new()
	add_child_autofree(fx_layer)
	add_child_autofree(danger)
	assert_lt(fx_layer.layer, danger.layer, "Layer 5 strictly below Layer 8 DangerOverlay")
