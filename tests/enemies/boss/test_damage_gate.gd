extends GutTest
## Pure rules tests for DamageGate: act clamping, shield routing, Tempest cap, 2.0x cap.


func test_act_floor_clamps_burst_and_discards_excess() -> void:
	var m := ActMachine.new()
	m.configure([0.75, 0.50], 88.0)
	var gate := DamageGate.new()
	gate.act_machine = m
	gate.max_health = 10000
	var hp: Array[int] = [8000]
	gate.current_health_getter = func() -> int: return hp[0]

	var applied: int = gate.filter_damage(5000, 1, DamageType.Type.KINETIC, HitOrigin.Type.GUN)
	assert_eq(applied, 500, "clamped at 7500 floor")
	hp[0] -= applied
	var second: int = gate.filter_damage(500, 1, DamageType.Type.KINETIC, HitOrigin.Type.GUN)
	assert_eq(second, 0, "further hits at floor return 0")


func test_shield_halves_pet_damage_doubles_after_40s_and_breaks_at_60s() -> void:
	var gate := DamageGate.new()
	gate.open_shield(1000)

	var body_dmg: int = gate.filter_damage(200, 1, DamageType.Type.ARCANE, HitOrigin.Type.PET)
	assert_eq(body_dmg, 0, "shield absorbs hit without hurting body")
	assert_eq(gate.shield_hp, 900, "pet deals 0.5x to shield")

	gate.step_shield(41.0)
	gate.filter_damage(100, 1, DamageType.Type.KINETIC, HitOrigin.Type.GUN)
	assert_eq(gate.shield_hp, 700, "gun deals 2x after 40 s")

	assert_true(gate.step_shield(20.0), "forced break at 60 s")
	assert_false(gate.has_shield())
	assert_eq(gate.shield_broken_events, 1)


func test_tempest_percent_cap_and_damage_taken_cap() -> void:
	var m := ActMachine.new()
	m.configure([0.75, 0.50, 0.25], 210.0)
	var gate := DamageGate.new()
	gate.act_machine = m
	gate.max_health = 200000  # Act 0 slice = 50,000 -> 0.5% cap = 250
	gate.current_health_getter = func() -> int: return 200000

	var tempest: int = gate.filter_damage(
		8000, 1, DamageType.Type.ARCANE, HitOrigin.Type.PET_PERCENT
	)
	assert_eq(tempest, 250, "Tempest capped at 0.5% of current act HP")

	gate.vulnerable_multiplier = 1.5
	# Hex (1.35) * Vulnerable (1.5) = 2.025 -> capped at 2.0x total.
	var capped: int = gate.filter_damage(135, 1, DamageType.Type.KINETIC, HitOrigin.Type.GUN, 1.35)
	assert_eq(capped, 200, "combined damage-taken capped at 2.0x")
