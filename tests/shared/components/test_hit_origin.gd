extends GutTest
## HitOrigin propagation through HitboxComponent -> HealthComponent and damage_filter semantics.


func test_is_pet_matches_pet_and_pet_percent_only() -> void:
	assert_true(HitOrigin.is_pet(HitOrigin.Type.PET))
	assert_true(HitOrigin.is_pet(HitOrigin.Type.PET_PERCENT))
	assert_false(HitOrigin.is_pet(HitOrigin.Type.GUN))
	assert_false(HitOrigin.is_pet(HitOrigin.Type.BLAST))
	assert_false(HitOrigin.is_pet(HitOrigin.Type.PATH_PROC))
	assert_false(HitOrigin.is_pet(HitOrigin.Type.UNKNOWN))


func test_damage_filter_receives_origin_and_scales_damage() -> void:
	var health := HealthComponent.new()
	health.max_health = 100
	add_child_autofree(health)

	var seen_origin: Array[int] = []
	health.damage_filter = func(scaled: int, _src: int, _dt: int, origin: int) -> int:
		seen_origin.append(origin)
		return int(roundi(scaled * 0.5)) if HitOrigin.is_pet(origin) else scaled

	var hitbox := HitboxComponent.new()
	hitbox.health = health
	add_child_autofree(hitbox)

	hitbox.hit(20, 1, Vector2.ZERO, DamageType.Type.ARCANE, Vector2.ZERO, HitOrigin.Type.PET)
	assert_eq(seen_origin, [HitOrigin.Type.PET] as Array[int])
	assert_eq(health.current_health, 90, "pet hit halved by damage_filter")

	hitbox.hit(20, 1, Vector2.ZERO, DamageType.Type.KINETIC, Vector2.ZERO, HitOrigin.Type.GUN)
	assert_eq(health.current_health, 70, "gun hit unreduced")


func test_damage_filter_zero_suppresses_damaged_signal() -> void:
	var health := HealthComponent.new()
	health.max_health = 100
	add_child_autofree(health)
	watch_signals(health)

	health.damage_filter = func(_scaled: int, _src: int, _dt: int, _origin: int) -> int: return 0
	health.take_damage(50, 1, DamageType.Type.KINETIC, HitOrigin.Type.GUN)

	assert_eq(health.current_health, 100)
	assert_signal_not_emitted(health, "damaged", "absorbed hit must not fire ON_HIT procs")
