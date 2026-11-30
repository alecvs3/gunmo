extends SceneTree
## Looks for the strongest planned route (BuildPlan) of each pet by trying one change at a time,
## and saves the best as modes/waves/data/progression/builds/<pet>.tres. Takes a few minutes; run
## it again after a balance change, so "the best route" stays the best:
##   godot --headless --path . -s tools/build_search.gd -- [--pet N] [--seed N]
## A route's score is its duo's average strain over the last 10 waves (lower = stronger) plus a
## penalty for every wave it would likely lose on the way, so a build must survive to its payoff.

const OUT: String = "res://modes/waves/data/progression/builds/"
const MATCH: String = "res://modes/data/default_match.tres"
const AVERAGE: String = "res://modes/waves/data/progression/average.tres"
const ROUNDS: int = 2
const LATE_WAVES: int = 10
const LOST_WAVE_WEIGHT: float = 3.0

var _settings: MatchSettings
var _model: ProgressionModel
var _difficulty: DifficultyModel
var _waves: Array[WaveReport.Row] = []
var _average: PlayerArchetype


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_settings = load(MATCH)
	_model = ProgressionModel.load_default()
	_difficulty = DifficultyModel.load_default()
	_average = load(AVERAGE)
	var match_seed: int = _number(args, "--seed", 1)
	_waves = WaveReport.build(
		_settings.wave_schedule, ModifierCatalog.load_default(), _difficulty, match_seed, 2
	)
	var only: int = _number(args, "--pet", -1)
	var pets: PetCatalog = PetCatalog.load_default()
	for pet in pets.pets.size():
		if only < 0 or pet == only:
			_search(pet, pets.pet(pet).display_name)
	quit(0)


func _search(pet: int, pet_name: String) -> void:
	var best := BuildPlan.new()
	best.display_name = pet_name
	best.pet = pet
	best.pet_wave = 4
	var best_score: float = INF
	for round_number in ROUNDS:
		for list: Array[BuildPlan] in [
			_gun_and_first_goal(best), _more_goals(best), _timings(best)
		]:
			for plan in list:
				var found: float = _score(plan)
				if found < best_score:
					best_score = found
					best = plan
		print("%s round %d: %.1f %s" % [pet_name, round_number + 1, best_score, _describe(best)])
	ResourceSaver.save(best, OUT + pet_name.to_lower() + ".tres")


func _gun_and_first_goal(from: BuildPlan) -> Array[BuildPlan]:
	var found: Array[BuildPlan] = []
	for gun in range(1, ShopCatalog.load_default().weapons.size()):
		for id in _ids([PathNode.Kind.CAPSTONE]):
			var plan: BuildPlan = from.duplicate()
			plan.weapon = gun
			var goals: Array[StringName] = [id]
			for old in from.goals.slice(1):
				if old != id:
					goals.append(old)
			plan.goals = goals
			found.append(plan)
	return found


## The same plan with another goal put in, at the front or the back.
func _more_goals(from: BuildPlan) -> Array[BuildPlan]:
	var found: Array[BuildPlan] = [from]
	for id in _ids([PathNode.Kind.CAPSTONE, PathNode.Kind.BRIDGE, PathNode.Kind.NOTABLE]):
		if from.goals.has(id):
			continue
		for front: bool in [true, false]:
			var plan: BuildPlan = from.duplicate()
			var goals: Array[StringName] = from.goals.duplicate()
			goals.insert(0 if front else goals.size(), id)
			plan.goals = goals
			found.append(plan)
	return found


func _timings(from: BuildPlan) -> Array[BuildPlan]:
	var found: Array[BuildPlan] = []
	for pet_wave: int in [3, 6, 9, 12, 15]:
		for goal: int in [0, 2, 3, 4, 5]:
			for weapon_wave: int in [3, 6, 10]:
				var plan: BuildPlan = from.duplicate()
				plan.pet_wave = pet_wave
				plan.pet_goal = goal
				plan.weapon_wave = weapon_wave
				found.append(plan)
	return found


func _score(plan: BuildPlan) -> float:
	var team: TeamSetup = TeamSetup.planned(_average, plan, 2)
	var rows := ProgressionRun.run(
		team, _waves, _settings.wave_schedule, _settings, _difficulty, _model
	)
	var total: float = 0.0
	for row in rows:
		if row.wave > rows.size() - LATE_WAVES:
			total += row.strain / LATE_WAVES
		var over: float = row.strain - row.target_strain - _model.strain.band
		total += maxf(over, 0.0) * LOST_WAVE_WEIGHT
	return total


func _ids(kinds: Array[PathNode.Kind]) -> Array[StringName]:
	var found: Array[StringName] = []
	for node in PathTree.load_default().nodes:
		if node.kind in kinds:
			found.append(node.id)
	return found


func _describe(plan: BuildPlan) -> String:
	return (
		"gun %d by %d, pet tier %d from %d, %s"
		% [plan.weapon, plan.weapon_wave, plan.pet_goal, plan.pet_wave, plan.goals]
	)


func _number(args: PackedStringArray, flag: String, fallback: int) -> int:
	var at: int = args.find(flag)
	return args[at + 1].to_int() if at >= 0 and at + 1 < args.size() else fallback
