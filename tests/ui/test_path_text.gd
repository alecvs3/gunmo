extends GutTest
## The Path window's text, how it draws a node, and where the board puts every node.

var tree: PathTree = PathTree.load_default()


func _named(node_name: String) -> int:
	for i in tree.nodes.size():
		if tree.node(i).display_name == node_name:
			return i
	return -1


func test_cores_text() -> void:
	assert_eq(PathDetail.cores_text(1), "1 Core")
	assert_eq(PathDetail.cores_text(0), "0 Cores")
	assert_eq(PathDetail.cores_text(3), "3 Cores")


func test_detail_text() -> void:
	var quick: PathNode = tree.node(_named("Quick hands"))
	assert_eq(PathDetail.where_text(quick), "Tier II · Skirmisher")
	assert_eq(PathDetail.requires_text(tree.node(_named("Fortitude"))), "Requires: nothing")
	assert_eq(PathDetail.rivals_text(tree, _named("Quick hands")), "Locks out: none")


func test_team_text() -> void:
	assert_eq(PathNodeToken.team_text([] as Array[String]), "")
	assert_eq(PathNodeToken.team_text(["Ana", "Bo"] as Array[String]), "Team: Ana, Bo")
	assert_eq(PathNodeToken.team_colour("Ana"), PathNodeToken.team_colour("Ana"))


func test_step_and_take_text() -> void:
	assert_string_contains(PathPanel.step_text(false, false), "between waves")
	assert_string_contains(PathPanel.step_text(true, true), "took this break's step")
	assert_string_contains(PathPanel.step_text(true, false), "One step this break")
	var quick: PathNode = tree.node(_named("Quick hands"))
	assert_eq(
		PathDetail.take_text(quick, PathRules.Status.AVAILABLE, ""), "Take Quick hands · 1 Core"
	)
	assert_eq(
		PathDetail.take_text(quick, PathRules.Status.OWNED, ""), "Quick hands is on your Path"
	)
	assert_eq(PathDetail.take_text(quick, PathRules.Status.LOCKED, "Needs X."), "Needs X.")


func test_look_shows_locked_out_over_status() -> void:
	var looks: Array[PathTokenArt.Look] = [
		PathTokenArt.look(PathRules.Status.OWNED, false),
		PathTokenArt.look(PathRules.Status.AVAILABLE, false),
		PathTokenArt.look(PathRules.Status.LOCKED, false),
		PathTokenArt.look(PathRules.Status.LOCKED, true),
	]
	assert_eq(Array(looks), PathTokenArt.Look.values())
	assert_eq(PathTokenArt.NAMES.size(), PathTokenArt.Look.size())
	assert_eq(PathTokenArt.COLOURS.size(), PathTokenArt.Look.size())


func test_every_node_has_its_own_board_spot() -> void:
	var seen: Dictionary = {}
	for i in tree.nodes.size():
		var at: Vector2 = tree.node(i).board_position
		assert_false(
			seen.has(at), "%s shares a spot with %s" % [tree.node(i).display_name, seen.get(at)]
		)
		seen[at] = tree.node(i).display_name


func test_outer_rings_sit_farther_from_origin() -> void:
	for i in tree.nodes.size():
		var path_node: PathNode = tree.node(i)
		var dist_i: float = PathBoard.spot(tree, i).length()
		for neighbor in tree.neighbor_indices(i):
			var other: PathNode = tree.node(neighbor)
			if other.ring < path_node.ring:
				assert_gt(
					dist_i,
					PathBoard.spot(tree, neighbor).length(),
					"%s sits farther out than %s" % [path_node.display_name, other.display_name]
				)


func test_board_fits_every_node() -> void:
	var bounds: Rect2 = PathBoard.cell_bounds(tree).grow(40.0)
	for i in tree.nodes.size():
		assert_true(
			bounds.has_point(PathBoard.spot(tree, i)), tree.node(i).display_name + " inside bounds"
		)


func test_path_camera_cursor_anchored_zoom_and_lod() -> void:
	var cam := PathCamera.new()
	var view := Vector2(800, 600)
	cam.fit_bounds(Rect2(Vector2(-300, -300), Vector2(600, 600)), view, true)
	var cursor := Vector2(600, 220)
	var before: Vector2 = cam.screen_to_world(cursor, view)
	cam.zoom_at(1.25, cursor, view)
	cam.position = cam.target_position
	cam.zoom = cam.target_zoom
	var after: Vector2 = cam.screen_to_world(cursor, view)
	assert_almost_eq(before.x, after.x, 1e-2)
	assert_almost_eq(before.y, after.y, 1e-2)
	cam.zoom = 0.45
	assert_eq(cam.notable_label_alpha(), 0.0)
	cam.zoom = 1.2
	assert_eq(cam.minor_label_alpha(), 1.0)


func test_path_search_matches_name_description_and_tags() -> void:
	var reload_hits: PackedInt32Array = PathSearch.matching_indices(tree, "reload")
	assert_true(reload_hits.has(_named("Quick hands")))
	var boss_hits: PackedInt32Array = PathSearch.matching_indices(tree, "boss")
	assert_true(boss_hits.has(_named("Scavenger")))
	assert_eq(PathSearch.matching_indices(tree, "nonexistent_xyz").size(), 0)


func test_hover_card_clamp_and_stats_formatting() -> void:
	var pos: Vector2 = PathHoverCard.clamp_card_position(
		Vector2(780, 580), Vector2(236, 120), Vector2(800, 600)
	)
	assert_lte(pos.x + 236.0, 800.0)
	assert_lte(pos.y + 120.0, 600.0)
	var mods := PathModifiers.new()
	mods.extra_boss_cores = 1
	mods.crit_chance = 0.15
	var text: String = PathStatsDrawer.format_modifiers(mods)
	assert_string_contains(text, "Boss Cores: +1")
	assert_string_contains(text, "Crit Chance: +15%")
