extends GutTest
## Tests for PR 18: The Listener slice (profile, Halo Strike safe center, factory, ListenerLook).


func test_listener_profile_and_factory_register_all_7_abilities() -> void:
	var profile: BossProfile = ListenerFactory.load_profile()
	assert_not_null(profile)
	assert_eq(profile.display_name, "The Listener")
	assert_eq(profile.act_names.size(), 5)
	assert_eq(profile.act_names[4], "It Can Hear You")

	var director := BossDirector.new()
	add_child_autofree(director)
	ListenerFactory.configure_director(director, 2, ForceFields.new())
	for id in [
		&"strike", &"halo_strike", &"shield", &"pull", &"the_click", &"hold_your_fire", &"blackout"
	]:
		assert_true(director._abilities.has(id), "registered %s" % id)


func test_halo_strike_is_safe_inside_135px_and_deadly_outside() -> void:
	assert_false(HaloStrikeAbility.is_in_deadly_ring(Vector2(100, 0), Vector2.ZERO))
	assert_true(HaloStrikeAbility.is_in_deadly_ring(Vector2(200, 0), Vector2.ZERO))
	assert_false(HaloStrikeAbility.is_in_deadly_ring(Vector2(600, 0), Vector2.ZERO))


func test_listener_look_vibrates_on_hit() -> void:
	var look := ListenerLook.new()
	add_child_autofree(look)
	look.pulse_hit()
	assert_gt(look._hit_vibe, 0.0)
