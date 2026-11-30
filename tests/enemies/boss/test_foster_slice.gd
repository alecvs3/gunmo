extends GutTest
## Tests for PR 11: The Foster slice (profile, factory, FosterLook hit-feel, DeathRecap, IntroCard).


func test_foster_profile_and_factory_register_strike_and_shield() -> void:
	var profile: BossProfile = FosterFactory.load_profile()
	assert_not_null(profile)
	assert_eq(profile.display_name, "The Foster")
	assert_eq(profile.act_names.size(), 4)
	assert_eq(profile.act_names[0], "Welcome")
	assert_eq(profile.act_names[3], "Empty Nest")

	var director := BossDirector.new()
	add_child_autofree(director)
	FosterFactory.configure_director(director, 2)
	assert_true(director._abilities.has(&"strike"))
	assert_true(director._abilities.has(&"shield"))


func test_foster_look_sacs_empty_by_act_and_recoil_on_hit() -> void:
	assert_eq(FosterLook.filled_sacs_for_act(0), 7)
	assert_eq(FosterLook.filled_sacs_for_act(1), 5)
	assert_eq(FosterLook.filled_sacs_for_act(2), 3)
	assert_eq(FosterLook.filled_sacs_for_act(3), 1)
	var look := FosterLook.new()
	add_child_autofree(look)
	look.pulse_hit(Vector2.RIGHT)
	assert_gt(look._hit_recoil.length(), 0.0)


func test_death_recap_and_foreshadow_and_intro_card_durations() -> void:
	assert_true(DeathRecap.tip_for(BossEvents.AbilityWire.STRIKE).begins_with("Strike."))
	assert_eq(DeathRecap.near_miss_line(2, "Seconds", 0.34), "Seconds · 34% HP left")
	assert_ne(DeathRecap.foreshadow_for_wave(9), "")
	assert_ne(DeathRecap.foreshadow_for_wave(19), "")
	assert_ne(DeathRecap.foreshadow_for_wave(24), "")
	assert_eq(DeathRecap.foreshadow_for_wave(5), "")

	var card := BossIntroCard.new()
	add_child_autofree(card)
	assert_almost_eq(card.show_intro("The Foster", "Keeper of Strays", false), 3.4, 0.01)
	assert_almost_eq(card.show_intro("The Foster", "Keeper of Strays", true), 1.4, 0.01)
