extends GutTest
## The pets in the progression paper run: forks, the Banker's economy, Soul-Forge.

const DATA: String = "res://modes/waves/data/progression/"
const HEALER: int = 0
const WIZARD: int = 1
const SOLDIER: int = 2
const BANKER: int = 3
const LEVIATHAN: int = 4

var model: ProgressionModel
var difficulty: DifficultyModel
var settings: MatchSettings
var waves: Array[WaveReport.Row]


func before_all() -> void:
	model = ProgressionModel.load_default()
	difficulty = DifficultyModel.load_default()
	settings = load("res://modes/data/default_match.tres")
	waves = WaveReport.build(
		settings.wave_schedule, ModifierCatalog.load_default(), difficulty, 1, 2
	)


func test_pet_passives_reach_the_gun_health_and_prices() -> void:
	var plain: SimPlayer = _player(SOLDIER, 0)
	var soldier: SimPlayer = _player(SOLDIER, 5)
	assert_gt(soldier.weapon().damage, plain.weapon().damage)
	assert_gt(soldier.weapon().fire_rate, plain.weapon().fire_rate)
	assert_gt(_player(HEALER, 5).stats().max_health, plain.stats().max_health)
	assert_lt(_player(BANKER, 4).shop_discount(), 1.0)
	assert_lt(_player(BANKER, 4).weapon_discount(), 1.0)


func test_passive_damage_is_counted_once() -> void:
	var soldier: SimPlayer = _player(SOLDIER, 1)
	var drill: float = SoldierRules.damage_bonus(soldier.pet() as SoldierData, 1, false)
	assert_almost_eq(PetPower.own_damage(soldier, model), drill, 0.0001, "only Drill on top")


func test_a_copy_keeps_the_pet_state() -> void:
	var player: SimPlayer = _player(LEVIATHAN, 3)
	player.pet_branch = 1
	player.forge_stacks = 77.0
	player.discount_aura = 0.9
	var other: SimPlayer = player.copy()
	assert_eq(other.pet_branch, 1)
	assert_eq(other.forge_stacks, 77.0)
	assert_eq(other.discount_aura, 0.9)


func test_the_fork_is_only_picked_from_tier_3_and_is_the_stronger_one() -> void:
	var young: SimPlayer = _player(SOLDIER, 2)
	Buyer.pick_fork(young, waves[20], difficulty, model)
	assert_eq(young.pet_branch, 0, "no fork before tier 3")
	for pet: int in [HEALER, WIZARD, SOLDIER, BANKER, LEVIATHAN]:
		var player: SimPlayer = _player(pet, 3)
		player.credits = 1000.0
		Buyer.pick_fork(player, waves[20], difficulty, model)
		var picked: float = Buyer.worth(player, waves[20], difficulty, model)
		player.pet_branch = 1 - player.pet_branch
		var rejected: float = Buyer.worth(player, waves[20], difficulty, model)
		assert_gte(picked + 0.0002, rejected, "pet %d takes its better fork" % pet)


func test_the_leviathan_takes_annihilator_against_packs() -> void:
	var player: SimPlayer = _player(LEVIATHAN, 3)
	Buyer.pick_fork(player, waves[20], difficulty, model)
	assert_eq(player.pet_branch, 1)


func test_soul_forge_stacks_come_from_the_owners_kills() -> void:
	var player: SimPlayer = _player(LEVIATHAN, 3)
	assert_eq(PetPower.own_damage(player, model), 0.0, "a new Leviathan has no stacks")
	_pay([player], waves[11])
	assert_almost_eq(player.forge_stacks, float(waves[11].enemies), 0.01)
	assert_gt(PetPower.own_damage(player, model), 0.0)
	var none: SimPlayer = _player(LEVIATHAN, 0)
	_pay([none], waves[11])
	assert_eq(none.forge_stacks, 0.0, "kills before it is bought do not count")


func test_a_banker_takes_two_path_steps_from_tier_3() -> void:
	for tier: int in [2, 3]:
		var player: SimPlayer = _player(BANKER, tier)
		player.path.cores = 20
		Buyer.take_path_step(player, waves[10], difficulty, model, settings)
		assert_eq(player.path.steps_used, 2 if tier == 3 else 1)


func test_banker_marks_and_team_bonus_raise_income() -> void:
	var plain: SimPlayer = _player(SOLDIER, 0)
	var banker: SimPlayer = _player(BANKER, 2)
	_pay([plain], waves[9])
	_pay([banker], waves[9])
	assert_gt(banker.earned[SimPlayer.BOUNTY], plain.earned[SimPlayer.BOUNTY] * 1.2)
	assert_almost_eq(
		banker.earned[SimPlayer.CLEAR], plain.earned[SimPlayer.CLEAR] * 1.2, 0.01, "Dividend"
	)


func test_core_siphon_keeps_the_remainder() -> void:
	var banker: SimPlayer = _player(BANKER, 2)
	var total: float = 0.0
	for i in 6:
		total += PetIncome.siphon_cores(banker, 1.0, waves[i], false, model)
		_pay([banker], waves[i])
	assert_almost_eq(banker.path.cores + banker.siphon, total, 0.001)
	assert_eq(PetIncome.siphon_cores(_player(BANKER, 1), 1.0, waves[9], false, model), 0.0)


func test_core_priority_matches_the_game() -> void:
	var banker: SimPlayer = _player(BANKER, 3)
	var ally: SimPlayer = _player(SOLDIER, 3)
	assert_eq(PetIncome.priority_cores(ally, banker, 3, false), 1)
	assert_eq(PetIncome.priority_cores(ally, banker, 5, false), 0)
	assert_eq(PetIncome.priority_cores(banker, banker, 5, false), 1, "the owner's fifth wave")
	assert_eq(PetIncome.priority_cores(ally, banker, 10, true), 1, "a boss")
	assert_eq(PetIncome.priority_cores(ally, _player(BANKER, 2), 3, true), 0)


func test_a_bankers_teammates_shop_cheaper() -> void:
	var banker: SimPlayer = _player(BANKER, 4)
	var ally: SimPlayer = _player(SOLDIER, 0)
	PetIncome.set_discounts([banker, ally] as Array[SimPlayer])
	assert_almost_eq(ally.shop_discount(), 0.9, 0.0001)
	assert_almost_eq(banker.shop_discount(), 0.8, 0.0001, "never both discounts")


func test_venture_syndicate_pays_teammates_and_midas_banks_interest() -> void:
	var banker: SimPlayer = _player(BANKER, 5)
	banker.pet_branch = 1
	banker.credits = 4000.0
	var ally: SimPlayer = _player(SOLDIER, 0)
	_pay([banker, ally], waves[9])
	assert_gt(ally.earned[SimPlayer.INTEREST], 200.0, "25% of the Banker's Interest")
	var paid: float = banker.earned[SimPlayer.INTEREST]
	assert_almost_eq(banker.interest_bank + ally.path.cores * 1000.0, paid, 0.01)


func test_the_buyer_takes_a_banker_early_but_not_on_the_last_wave() -> void:
	var early: SimPlayer = _earner()
	Buyer.take_break(early, waves[9], difficulty, model, settings)
	assert_gte(early.pet_tier, 2, "tiers 1 and 2 pay back with 16 waves left")
	var late: SimPlayer = _earner()
	Buyer.take_break(late, waves[waves.size() - 1], difficulty, model, settings)
	assert_eq(late.pet_tier, 0, "one wave can't pay it back")


func test_overkill_is_not_damage() -> void:
	assert_eq(PlayerPower.dealt(5000.0, waves[9]), waves[9].average_health)
	assert_eq(PlayerPower.dealt(5.0, waves[9]), 5.0)
	assert_eq(PlayerPower.dealt(5000.0, null), 5000.0)


func test_other_pets_have_no_economy_return() -> void:
	var before: SimPlayer = _player(SOLDIER, 1)
	var after: SimPlayer = _player(SOLDIER, 2)
	assert_eq(Buyer.economy_return(before, after, 100, waves[9], model, settings), 0.0)


func _player(pet: int, tier: int) -> SimPlayer:
	var player := SimPlayer.make(load(DATA + "average.tres"), pet)
	player.pet_tier = tier
	return player


## A Banker player in mid-match: some credits, and a usual wave's income behind them.
func _earner() -> SimPlayer:
	var player: SimPlayer = _player(BANKER, 0)
	player.start_wave(0.5)
	player.earn(SimPlayer.BOUNTY, 250.0)
	player.earn(SimPlayer.CLEAR, 150.0)
	player.credits = 1500.0
	return player


func _pay(players: Array[SimPlayer], wave: WaveReport.Row) -> void:
	var powers: Array[PlayerPower] = []
	for player in players:
		powers.append(PlayerPower.of(player, wave, model))
	EconomyModel.pay_wave(players, TeamPower.of(powers), wave, false, false, settings, model)
