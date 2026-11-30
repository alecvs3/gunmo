extends GutTest
## Planned routes in the progression paper run (BuildPlan, PlannedBuyer), and what Path procs add.

const DATA: String = "res://modes/waves/data/progression/"
const BUILDS: Array[String] = ["warden", "arcanist", "vanguard", "banker", "leviathan"]
const SOLDIER: int = 2
const SMG: int = 1
const RIFLE: int = 3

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


func test_a_plan_walks_to_its_goal_and_holds_cores_for_it() -> void:
	var player: SimPlayer = _player(_plan([&"tungsten_executioner"]))
	player.path.cores = 1
	for i in 12:
		Buyer.take_path_step(player, waves[10], difficulty, model, settings)
		var goal: int = player.path_tree.index_of_id(&"tungsten_executioner")
		if player.path.owns(goal):
			break
		player.path.cores += 1
	assert_true(player.path.owns(player.path_tree.index_of_id(&"tungsten_executioner")))
	assert_eq(PathMask.count(player.path.owned_mask), 5, "only the route: nothing off it")


func test_after_the_last_goal_the_path_is_free_again() -> void:
	var player: SimPlayer = _player(_plan([&"fortitude"]))
	player.path.cores = 5
	assert_gte(PlannedBuyer.next_node(player, 1), 0)
	Buyer.take_path_step(player, waves[10], difficulty, model, settings)
	assert_eq(PlannedBuyer.next_node(player, 1), PlannedBuyer.NO_GOAL)
	Buyer.take_path_step(player, waves[10], difficulty, model, settings)
	assert_eq(PathMask.count(player.path.owned_mask), 2)


func test_a_plan_saves_for_its_pet_from_its_wave() -> void:
	var plan: BuildPlan = _plan([])
	plan.pet_wave = 10
	plan.weapon = 0
	var player: SimPlayer = _player(plan)
	player.pet_tier = 4
	player.credits = 600.0
	Buyer.take_break(player, waves[9], difficulty, model, settings)
	assert_eq(player.credits, 600.0, "keeps everything for tier 5")
	var early: SimPlayer = _player(plan)
	early.pet_tier = 4
	early.credits = 600.0
	Buyer.take_break(early, waves[7], difficulty, model, settings)
	assert_lt(early.credits, 600.0, "before its wave it shops like anyone")


func test_a_plan_buys_what_it_saved_for_and_stops_at_its_goal() -> void:
	var plan: BuildPlan = _plan([])
	plan.pet_goal = 2
	var player: SimPlayer = _player(plan)
	player.credits = 5000.0
	PlannedBuyer.save_for(player, 10, Buyer.options(player))
	assert_eq(player.pet_tier, 2)
	assert_almost_eq(player.credits + player.spent, 5000.0, 0.001)


func test_a_plan_only_buys_its_own_gun() -> void:
	var plan: BuildPlan = _plan([])
	plan.weapon = RIFLE
	plan.pet_goal = 0
	var player: SimPlayer = _player(plan)
	player.credits = 3000.0
	Buyer.take_break(player, waves[9], difficulty, model, settings)
	assert_eq(player.weapon_index, RIFLE)
	for option in Buyer.options(player):
		if option.kind == ShopRules.KIND_WEAPON:
			assert_true(PlannedBuyer.refuses(player, option))


func test_a_plan_can_fix_the_fork() -> void:
	var plan: BuildPlan = _plan([])
	plan.branch = 1
	var player: SimPlayer = _player(plan)
	player.pet_tier = 2
	Buyer.pick_fork(player, waves[9], difficulty, model)
	assert_eq(player.pet_branch, 0, "not before tier 3")
	player.pet_tier = 3
	Buyer.pick_fork(player, waves[9], difficulty, model)
	assert_eq(player.pet_branch, 1)


func test_kill_procs_need_kills() -> void:
	var player: SimPlayer = _player(null)
	var mods: PathModifiers = player.path_mods()
	var proc := CombatProcEffect.new()
	proc.magnitude = 0.2
	proc.duration_seconds = 3.0
	proc.cooldown_seconds = 2.0
	mods.procs.append(proc)
	var busy := PathProcPower.of(player, mods, player.weapon(), waves[20], model)
	assert_gt(busy.fire, 0.0)
	assert_lte(busy.fire, 0.3, "at most once every cooldown")
	player.kill_share = 0.0
	var idle := PathProcPower.of(player, mods, player.weapon(), waves[20], model)
	assert_eq(idle.fire, 0.0)


func test_every_proc_action_counts_for_something() -> void:
	var player: SimPlayer = _player(null)
	var found: Dictionary = {}
	for action: int in CombatProcEffect.Action.values():
		var mods: PathModifiers = player.path_mods()
		var proc := CombatProcEffect.new()
		proc.action = action as CombatProcEffect.Action
		proc.magnitude = 0.5
		proc.duration_seconds = 2.0
		proc.cooldown_seconds = 1.0
		mods.procs.append(proc)
		var p := PathProcPower.of(player, mods, player.weapon(), waves[20], model)
		found[action] = p.fire + p.damage + p.move + p.nova_dps + p.heal + p.credits
	for action: int in found:
		assert_gt(found[action], 0.0, "action %d" % action)


func test_every_saved_build_points_at_real_things() -> void:
	var tree: PathTree = PathTree.load_default()
	var catalog: ShopCatalog = ShopCatalog.load_default()
	var pets: PetCatalog = PetCatalog.load_default()
	for each in BUILDS:
		var plan := load(DATA + "builds/" + each + ".tres") as BuildPlan
		assert_not_null(plan, each)
		assert_eq(pets.pet(plan.pet).display_name.to_lower(), each)
		assert_lt(plan.weapon, catalog.weapons.size())
		for id in plan.goals:
			assert_gte(tree.index_of_id(id), 0, "%s: %s" % [each, id])


func test_a_planned_run_follows_the_plan() -> void:
	var plan: BuildPlan = _plan([&"bullet_hose_overdrive"])
	plan.weapon = SMG
	var team: TeamSetup = TeamSetup.planned(load(DATA + "average.tres"), plan, 2)
	var schedule: WaveSchedule = settings.wave_schedule
	var rows := ProgressionRun.run(team, waves, schedule, settings, difficulty, model)
	assert_string_starts_with(rows[-1].loadouts[0], "SMG")
	assert_string_contains(rows[-1].loadouts[0], "Vanguard 5")


func _plan(goals: Array[StringName]) -> BuildPlan:
	var plan := BuildPlan.new()
	plan.display_name = "Test"
	plan.pet = SOLDIER
	plan.goals = goals
	return plan


func _player(plan: BuildPlan) -> SimPlayer:
	var player := SimPlayer.make(load(DATA + "average.tres"), SOLDIER)
	player.plan = plan
	return player
