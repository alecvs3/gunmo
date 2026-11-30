extends GutTest
## Tests for PR 23: Live Wire safe band (160..440 px) and taut enemy cutting.


func test_live_wire_band_states_and_taut_enemy_cutting() -> void:
	assert_eq(
		LiveWireAbility.band_state(Vector2.ZERO, Vector2(100, 0)), LiveWireAbility.BandState.SLACK
	)
	assert_eq(
		LiveWireAbility.band_state(Vector2.ZERO, Vector2(300, 0)), LiveWireAbility.BandState.SAFE
	)
	assert_eq(
		LiveWireAbility.band_state(Vector2.ZERO, Vector2(500, 0)),
		LiveWireAbility.BandState.STRETCHED
	)

	assert_true(LiveWireAbility.cuts_enemy(Vector2.ZERO, Vector2(300, 0), Vector2(150, 8)))
	assert_false(LiveWireAbility.cuts_enemy(Vector2.ZERO, Vector2(300, 0), Vector2(150, 50)))
	assert_false(
		LiveWireAbility.cuts_enemy(Vector2.ZERO, Vector2(100, 0), Vector2(50, 0)),
		"slack wire doesn't cut"
	)
