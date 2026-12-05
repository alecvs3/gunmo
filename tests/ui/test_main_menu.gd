extends GutTest

const MENU: PackedScene = preload("res://ui/main_menu.tscn")


func test_bots_start_at_the_mode_s_own_count() -> void:
	var menu: MainMenu = MENU.instantiate()
	add_child_autofree(menu)
	var spin: SpinBox = menu.get_node("%BotsSpin")
	assert_eq(spin.value, 0.0, "Waves starts with no bots")
	assert_eq(menu.chosen_match().bot_fill_to, 0)
	var select: OptionButton = menu.get_node("%ModeSelect")
	select.select(1)
	select.item_selected.emit(1)
	assert_eq(spin.value, 4.0, "Gun Game fills with bots")


func _menu() -> MainMenu:
	var menu: MainMenu = MENU.instantiate()
	add_child_autofree(menu)
	return menu


func _pick_mode(menu: MainMenu, index: int) -> void:
	var select: OptionButton = menu.get_node("%ModeSelect")
	select.select(index)
	select.item_selected.emit(index)


func test_every_mode_offers_every_map_that_suits_it() -> void:
	var menu: MainMenu = _menu()
	var maps: OptionButton = menu.get_node("%MapSelect")
	for index in MainMenu.MODES.size():
		_pick_mode(menu, index)
		var offered: Array[MapData] = MainMenu.maps_for(MainMenu.MODES[index]["maps"])
		assert_gt(offered.size(), 1, "more than one map to pick")
		assert_eq(maps.item_count, offered.size())


func test_starts_on_the_mode_s_own_map_or_the_first_shown() -> void:
	for index in MainMenu.MODES.size():
		var menu: MainMenu = _menu()
		_pick_mode(menu, index)
		var own: MatchSettings = load(MainMenu.MODES[index]["match"])
		var offered: Array[MapData] = MainMenu.maps_for(MainMenu.MODES[index]["maps"])
		var expected: MapData = own.map if offered.has(own.map) else offered[0]
		assert_eq(menu.chosen_match().map, expected, "own map, or the first when it's hidden")


func test_the_picked_map_is_hosted_and_survives_a_mode_change() -> void:
	var menu: MainMenu = _menu()
	var maps: OptionButton = menu.get_node("%MapSelect")
	var own: MatchSettings = load(MainMenu.MODES[0]["match"])
	var own_map: MapData = own.map
	for i in maps.item_count:
		maps.select(i)
		var picked: MapData = maps.get_item_metadata(i)
		assert_eq(menu.chosen_match().map, picked)
		_pick_mode(menu, 1)
		assert_eq(menu.chosen_match().map, picked, "Gun Game keeps the picked map")
		_pick_mode(menu, 0)
	assert_eq(own.map, own_map, "the shared match settings are untouched")


func test_every_offered_map_can_spawn_on_clients() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	var spawner: MultiplayerSpawner = main.get_node("LevelSpawner")
	var spawnable: PackedStringArray = []
	for i in spawner.get_spawnable_scene_count():
		spawnable.append(spawner.get_spawnable_scene(i))
	for map in MainMenu.maps_for("supports_waves") + MainMenu.maps_for("supports_gun_game"):
		assert_has(spawnable, map.scene.resource_path)
	main.free()


func test_hidden_maps_are_not_offered() -> void:
	var arena: MapData = load("res://levels/data/test_arena.tres")
	assert_false(arena.in_menu, "Test Arena is hidden")
	for flag in ["supports_waves", "supports_gun_game"]:
		var offered: Array[MapData] = MainMenu.maps_for(flag)
		assert_false(offered.has(arena), flag + " hides Test Arena")
		for map in offered:
			assert_true(map.in_menu, map.display_name + " is shown")
