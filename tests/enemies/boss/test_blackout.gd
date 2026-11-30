extends GutTest
## Tests for BlackoutAbility noise hunting and BlackoutFx Layer 5 ordering / reduced darkness.


func test_blackout_hunts_loudest_shooter_and_decays_noise() -> void:
	var b := BlackoutAbility.new()
	b.start({})
	b.record_shot_noise(1, 1.0)
	b.record_shot_noise(2, 3.0)
	assert_eq(b.loudest_peer_id(), 2)
	b.step({}, 3.0)
	assert_eq(b.loudest_peer_id(), 0, "noise decays to silence")
	assert_false(b.step({}, 10.0), "ends after 12 s")


func test_blackout_fx_respects_reduced_darkness_and_draws_under_danger_overlay() -> void:
	assert_almost_eq(BlackoutFx.sight_radius(false), 200.0, 0.1)
	assert_almost_eq(BlackoutFx.sight_radius(true), 350.0, 0.1)
	var bfx := BlackoutFx.new()
	var danger := DangerOverlay.new()
	add_child_autofree(bfx)
	add_child_autofree(danger)
	assert_lt(bfx.layer, danger.layer, "warnings stay above Blackout")
	bfx.add_muzzle_flash(Vector2(100, 100))
	assert_eq(bfx.active_flash_count(), 1)
	bfx.step_flashes(0.3)
	assert_eq(bfx.active_flash_count(), 0)
