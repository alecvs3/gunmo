extends GutTest
## Automated integrity checks for the default PathTree (path/data/path_tree.tres) and its
## index stability lock (path/data/node_index_lock.json). Runs on every fast/changed check.

const LOCK_PATH: String = "res://path/data/node_index_lock.json"
const MIN_NODE_SPACING: float = 0.5
const VALID_WEAPON_TAGS: Array[StringName] = [
	&"sidearm", &"automatic", &"shotgun", &"rifle", &"blast"
]

var tree: PathTree = PathTree.load_default()


func test_capacity_unique_ids_and_index_lock() -> void:
	assert_not_null(tree)
	assert_gt(tree.nodes.size(), 0)
	assert_lte(tree.nodes.size(), PathTree.MAX_NODES)
	var seen: Dictionary = {}
	for i in tree.nodes.size():
		var path_node: PathNode = tree.nodes[i]
		assert_not_null(path_node, "node %d non-null" % i)
		assert_false(path_node.id.is_empty(), "node %d has stable id" % i)
		assert_false(seen.has(path_node.id), "unique id %s" % path_node.id)
		seen[path_node.id] = i
	var raw: String = FileAccess.get_file_as_string(LOCK_PATH)
	var lock: Dictionary = JSON.parse_string(raw)
	assert_typeof(lock, TYPE_DICTIONARY, "lock file parses")
	for locked_id: String in lock.keys():
		var expected_index: int = int(lock[locked_id])
		assert_eq(
			tree.index_of_id(StringName(locked_id)),
			expected_index,
			"locked node '%s' must stay at index %d" % [locked_id, expected_index]
		)


func test_all_nodes_reachable_and_no_requires_cycles() -> void:
	var reachable: PackedInt32Array = PathGraph.all_reachable_from_origins(tree)
	assert_eq(
		reachable.size(),
		tree.nodes.size(),
		"every node must be reachable from an origin (no orphans)"
	)
	assert_false(PathGraph.has_requires_cycle(tree), "requires must be acyclic")


func test_edge_hygiene_and_bridge_clusters() -> void:
	for i in tree.nodes.size():
		var path_node: PathNode = tree.nodes[i]
		var reqs: PackedInt32Array = tree.requires_indices(i)
		var rivals: Array[int] = tree.rivals(i)
		for needed in reqs:
			assert_ne(needed, i, "no self-require")
			assert_false(needed in rivals, "node cannot both require and exclude %d" % needed)
		for neighbor in tree.neighbor_indices(i):
			assert_ne(neighbor, i, "no self-neighbor")
		if path_node.kind == PathNode.Kind.BRIDGE and not tree.clusters.is_empty():
			var touched: Array[StringName] = []
			for neighbor in tree.neighbor_indices(i):
				var cl: StringName = tree.nodes[neighbor].cluster
				if not cl.is_empty() and cl not in touched:
					touched.append(cl)
			assert_gte(touched.size(), 2, "bridge %s must connect >= 2 clusters" % path_node.id)


func test_positions_do_not_overlap_and_effects_are_valid() -> void:
	for i in tree.nodes.size():
		var a: PathNode = tree.nodes[i]
		assert_false(a.display_name.is_empty(), "node %s display_name" % a.id)
		assert_false(a.description.is_empty(), "node %s description" % a.id)
		if a.kind != PathNode.Kind.ORIGIN:
			assert_false(a.effects.is_empty(), "node %s has effects" % a.id)
		for eff in a.effects:
			_assert_valid_weapon_tags(eff, a.id)
		for j in range(i + 1, tree.nodes.size()):
			var b: PathNode = tree.nodes[j]
			assert_gte(
				a.board_position.distance_to(b.board_position),
				MIN_NODE_SPACING,
				"nodes %s and %s overlap" % [a.id, b.id]
			)


func _assert_valid_weapon_tags(effect: PathEffect, node_id: StringName) -> void:
	var tags: Array[StringName] = []
	if effect is StatEffect:
		tags = (effect as StatEffect).weapon_tags
	elif effect is WeaponModEffect:
		tags = (effect as WeaponModEffect).weapon_tags
	elif effect is CombatProcEffect:
		tags = (effect as CombatProcEffect).weapon_tags
	for tag in tags:
		assert_true(tag in VALID_WEAPON_TAGS, "unknown weapon tag '%s' on %s" % [tag, node_id])
