extends GutTest


func test_modifier_stack_formula_is_deterministic_and_clamped() -> void:
	var mods := StatModifiers.new()
	mods.add_flat(&"damage", 10.0)
	mods.add_percent(&"damage", 0.25)
	mods.add_percent(&"damage", 0.25)
	mods.add_multiplier(&"damage", 1.5)
	# (20 + 10) * (1 + 0.5) * 1.5 = 67.5
	assert_almost_eq(mods.evaluate(&"damage", 20.0), 67.5, 1e-4)
	mods.add_flat(&"speed", -999.0)
	assert_almost_eq(mods.evaluate(&"speed", 100.0, 10.0), 10.0, 1e-4, "clamps at min_value")


func test_hierarchical_tags_match_exact_and_parent_prefixes() -> void:
	var mods := StatModifiers.new()
	mods.add_tag(&"Status.CC.Stun")
	assert_true(mods.has_tag(&"Status.CC.Stun"))
	assert_true(mods.has_tag(&"Status.CC"))
	assert_true(mods.has_tag(&"Status"))
	assert_false(mods.has_tag(&"Status.C"), "partial segment must not match")
	assert_false(mods.has_tag(&"Status.DoT"))
	mods.remove_tag(&"Status.CC.Stun")
	assert_false(mods.has_tag(&"Status.CC"))
