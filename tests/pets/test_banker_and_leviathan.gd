extends GutTest

var banker: BankerData
var leviathan: LeviathanData


func before_each() -> void:
	banker = load("res://pets/data/banker.tres")
	leviathan = load("res://pets/data/leviathan.tres")


func test_banker_interest_and_core_progression() -> void:
	assert_eq(BankerRules.interest_rate_bonus(banker, 0), 0)
	assert_eq(BankerRules.interest_rate_bonus(banker, 1), banker.interest_rate_t1)
	assert_eq(BankerRules.interest_rate_bonus(banker, 3), banker.interest_rate_t3)
	assert_eq(BankerRules.interest_rate_bonus(banker, 5), banker.interest_rate_t5)
	assert_gt(BankerRules.interest_cap_bonus(banker, 5), BankerRules.interest_cap_bonus(banker, 3))
	assert_eq(BankerRules.extra_path_steps(banker, 2), 0)
	assert_eq(BankerRules.extra_path_steps(banker, 3), 1)
	assert_lt(BankerRules.owner_shop_discount(banker, 4), 1.0)
	assert_lt(BankerRules.team_shop_discount(banker, 4), 1.0)


func test_banker_forks_bullion_and_syndicate() -> void:
	assert_eq(BankerRules.bullion_damage_bonus(banker, 2, 0, 1000), 0.0, "needs tier 3")
	assert_almost_eq(BankerRules.bullion_damage_bonus(banker, 3, 0, 500), 0.10, 1e-6)
	assert_almost_eq(
		BankerRules.bullion_damage_bonus(banker, 3, 0, 99999), banker.bullion_damage_cap, 1e-6
	)
	assert_eq(BankerRules.bullion_damage_bonus(banker, 3, 1, 5000), 0.0, "branch B has no bullion")
	assert_eq(BankerRules.team_interest_cap(banker, 2, 0), banker.team_interest_cap)
	assert_eq(BankerRules.team_interest_cap(banker, 3, 1), banker.team_interest_cap_fork_b)


func test_leviathan_forge_stacks_and_ascension() -> void:
	assert_eq(LeviathanRules.pylon_count(1), 1)
	assert_eq(LeviathanRules.pylon_count(2), 2)
	assert_eq(LeviathanRules.pylon_count(3), 4)
	assert_eq(LeviathanRules.pylon_count(5), 6)
	var t1_mult: float = LeviathanRules.forge_pet_multiplier(leviathan, 1, 100)
	var t4_mult: float = LeviathanRules.forge_pet_multiplier(leviathan, 4, 100)
	var t5_mult: float = LeviathanRules.forge_pet_multiplier(leviathan, 5, 100)
	assert_gt(t4_mult, t1_mult)
	assert_gt(t5_mult, t4_mult * 2.0, "tier 5 apex multiplies forge output")
	assert_true(LeviathanRules.should_execute(leviathan, 3, 0, 15, 100, false))
	assert_false(
		LeviathanRules.should_execute(leviathan, 3, 0, 15, 100, true), "never executes boss"
	)


func test_pet_modifiers_compile_deterministically() -> void:
	var b_mods: PetModifiers = PetModifiers.compile(banker, 4, 0)
	assert_eq(b_mods.interest_cap_bonus, banker.interest_cap_t3)
	assert_lt(b_mods.shop_discount, 1.0)
	assert_eq(b_mods.extra_path_steps, 1)
	var l_mods: PetModifiers = PetModifiers.compile(leviathan, 5, 0)
	assert_gt(l_mods.damage_mult, 3.0, "tier 5 leviathan multiplies weapon strength multiple times")
	assert_gt(l_mods.crit_chance, 0.0)
