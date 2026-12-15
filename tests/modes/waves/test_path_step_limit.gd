extends GutTest
## #343: the Banker's Mint tier gives one extra Path step per break, and a match with no step
## limit (Boss Rehearsal, path_steps_per_break = 0) stays unlimited for a Banker owner too.

const PLAYER_SCENE: PackedScene = preload("res://player/player.tscn")
const BANKER_PATH: String = "res://pets/data/banker.tres"


func test_steps_limit_adds_extra_steps_and_keeps_no_limit() -> void:
	assert_eq(PathRules.steps_limit(1, 0), 1)
	assert_eq(PathRules.steps_limit(1, 1), 2, "Banker Mint: one more")
	assert_eq(PathRules.steps_limit(2, 1), 3)
	assert_eq(PathRules.steps_limit(0, 0), 0, "no limit")
	assert_eq(PathRules.steps_limit(0, 1), 0, "extra steps never turn no limit into a limit")
	assert_eq(PathRules.steps_limit(1, -1), 1, "a negative extra is ignored")


func test_banker_owner_takes_two_steps_in_a_one_step_break() -> void:
	var player: Player = _player_with_banker(BankerRules.MINT)
	var settings := MatchSettings.new()
	settings.path_steps_per_break = 1
	assert_eq(_steps_taken(player, settings, 4), 2)


func test_no_banker_takes_one_step_in_a_one_step_break() -> void:
	var player: Player = _player_with_banker(BankerRules.DIVIDEND)
	var settings := MatchSettings.new()
	settings.path_steps_per_break = 1
	assert_eq(_steps_taken(player, settings, 4), 1)


func test_banker_owner_is_unlimited_when_the_match_has_no_limit() -> void:
	var player: Player = _player_with_banker(BankerRules.MINT)
	var settings := MatchSettings.new()
	settings.path_steps_per_break = 0
	assert_eq(_steps_taken(player, settings, 4), 4)


func test_match_state_carries_path_steps() -> void:
	var state := MatchNetState.new()
	assert_eq(state.path_steps, 1, "default: one step per break")
	state.path_steps = 0
	assert_eq(state.copy().path_steps, 0)
	var other := state.copy()
	other.path_steps = 2
	assert_false(other.equals(state))


func _player_with_banker(tier: int) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	var loadout: PlayerLoadout = player.get_loadout()
	var index: int = -1
	for i in loadout.pets.pets.size():
		if loadout.pets.pets[i].resource_path == BANKER_PATH:
			index = i
	assert_true(index >= 0, "the Banker is in the pet catalog")
	loadout.load_pet(index + 1, tier)
	loadout.path.cores = 200
	PathRules.start_break(loadout.path)
	return player


## Asks the host for up to `tries` Path steps (the cheapest available each time) in one break.
func _steps_taken(player: Player, settings: MatchSettings, tries: int) -> int:
	var loadout: PlayerLoadout = player.get_loadout()
	for _try in tries:
		var next: int = _cheapest_reachable(loadout)
		if next < 0:
			break
		WavePath.handle_request(player, WavePath.encode_take(next), true, settings)
	return loadout.path.steps_used


## A node the player could take with no step limit (-1 = none).
func _cheapest_reachable(loadout: PlayerLoadout) -> int:
	var best: int = -1
	var tree: PathTree = loadout.path_tree
	for i in tree.nodes.size():
		if not PathRules.check(tree, loadout.path, i, true, 0).is_empty():
			continue
		if best < 0 or tree.nodes[i].core_cost < tree.nodes[best].core_cost:
			best = i
	return best
