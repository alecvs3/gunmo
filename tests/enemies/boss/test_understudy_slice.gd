extends GutTest
## Tests for PR 22: The Understudy slice (5-act profile, factory, orbiting rattling masks).


func test_understudy_profile_and_factory_register_all_abilities() -> void:
	var profile: BossProfile = UnderstudyFactory.load_profile()
	assert_not_null(profile)
	assert_eq(profile.display_name, "The Understudy")
	assert_eq(profile.act_names.size(), 5)
	assert_eq(profile.act_names[0], "I Prologue")
	assert_eq(profile.act_names[4], "V Encore")

	var director := BossDirector.new()
	add_child_autofree(director)
	UnderstudyFactory.configure_director(director, 2, ForceFields.new())
	for id in [
		&"strike",
		&"supper",
		&"shell_game",
		&"shield",
		&"late_self",
		&"the_click",
		&"pull",
		&"encore"
	]:
		assert_true(director._abilities.has(id), "registered %s" % id)


func test_understudy_look_rattles_on_hit() -> void:
	var look := UnderstudyLook.new()
	add_child_autofree(look)
	look.pulse_hit()
	assert_gt(look._rattle, 0.0)
