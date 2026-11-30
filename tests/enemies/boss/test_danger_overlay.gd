extends GutTest
## Tests for FxPalette contrast/recolor, ArenaDimmer, and Layer 8 DangerOverlay.


func test_floor_dim_respects_reduced_darkness() -> void:
	var normal: Color = FxPalette.floor_dim_color(0.42, false)
	var reduced: Color = FxPalette.floor_dim_color(0.42, true)
	assert_almost_eq(normal.r, 0.42, 0.01)
	assert_gte(reduced.r, FxPalette.REDUCED_DARKNESS_FLOOR)


func test_boss_pet_tint_shifts_blue_and_violet_away_from_strike_and_pull() -> void:
	var arc_base: Color = PetEffects.COLORS[PetEffects.Kind.ARC]
	var arc_boss: Color = FxPalette.boss_pet_tint(PetEffects.Kind.ARC, arc_base)
	assert_gt(arc_boss.r, arc_boss.b, "Arc shifts warm during boss fights")
	var hex_base: Color = PetEffects.COLORS[PetEffects.Kind.HEX]
	var hex_boss: Color = FxPalette.boss_pet_tint(PetEffects.Kind.HEX, hex_base)
	assert_ne(hex_boss, hex_base)


func test_danger_overlay_uses_layer_8_and_follow_viewport() -> void:
	var overlay := DangerOverlay.new()
	add_child_autofree(overlay)
	assert_eq(overlay.layer, DangerOverlay.LAYER_INDEX)
	assert_true(overlay.follow_viewport_enabled)
	overlay.set_zone(
		&"strike",
		{
			"kind": DangerOverlay.ShapeKind.STRIKE,
			"origin": Vector2.ZERO,
			"radius": 240.0,
			"progress": 0.5
		}
	)
	assert_eq(overlay.zone_count(), 1)
	overlay.clear_zone(&"strike")
	assert_eq(overlay.zone_count(), 0)


func test_edge_arrow_clamps_offscreen_danger_inside_view() -> void:
	var view := Rect2(0, 0, 1000, 600)
	var inside: Dictionary = DangerOverlay.edge_arrow(Vector2(500, 300), view)
	assert_false(bool(inside["visible"]))
	var outside: Dictionary = DangerOverlay.edge_arrow(Vector2(1800, 300), view, 28.0)
	assert_true(bool(outside["visible"]))
	var pos: Vector2 = outside["pos"]
	assert_almost_eq(pos.x, 972.0, 0.5)
	assert_almost_eq(pos.y, 300.0, 0.5)
