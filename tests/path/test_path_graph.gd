extends GutTest
## PathGraph: radial undirected adjacency, cross-spoke bridges, refund connectivity,
## deterministic shortest Core-cost routes, reachability, and requires cycle detection.
##
## Mini radial topology:
##   0: origin_a (ORIGIN, cost 1) -- 1: spoke_a (cost 1) -- 2: deep_a (cost 2)
##                                        |
##                                    5: bridge (BRIDGE, cost 2)
##                                        |
##   3: origin_b (ORIGIN, cost 1) -- 4: spoke_b (cost 1) -- 6: cheap_b (cost 1)
##   7: expensive_shortcut (cost 5) connects 0 <-> 2 directly (testing cost vs hops)

var tree: PathTree


func _make_node(
	node_id: StringName, kind: PathNode.Kind, cost: int, node_name: String = ""
) -> PathNode:
	var path_node := PathNode.new()
	path_node.id = node_id
	path_node.display_name = node_name if not node_name.is_empty() else String(node_id)
	path_node.kind = kind
	path_node.core_cost = cost
	return path_node


func before_each() -> void:
	var origin_a: PathNode = _make_node(&"origin_a", PathNode.Kind.ORIGIN, 1)
	var spoke_a: PathNode = _make_node(&"spoke_a", PathNode.Kind.MINOR, 1)
	var deep_a: PathNode = _make_node(&"deep_a", PathNode.Kind.CAPSTONE, 2)
	var origin_b: PathNode = _make_node(&"origin_b", PathNode.Kind.ORIGIN, 1)
	var spoke_b: PathNode = _make_node(&"spoke_b", PathNode.Kind.MINOR, 1)
	var bridge: PathNode = _make_node(&"bridge", PathNode.Kind.BRIDGE, 2)
	var cheap_b: PathNode = _make_node(&"cheap_b", PathNode.Kind.NOTABLE, 1)
	var shortcut: PathNode = _make_node(&"shortcut", PathNode.Kind.MINOR, 5)

	# List each edge on only one side to prove PathTree symmetrizes neighbors.
	spoke_a.neighbors.assign([origin_a, deep_a])
	spoke_b.neighbors.assign([origin_b, cheap_b])
	bridge.neighbors.assign([spoke_a, spoke_b])
	shortcut.neighbors.assign([origin_a, deep_a])

	tree = PathTree.new()
	tree.nodes.assign([origin_a, spoke_a, deep_a, origin_b, spoke_b, bridge, cheap_b, shortcut])


func test_symmetrized_neighbors_and_id_lookup() -> void:
	assert_true(PathGraph.has_graph_layout(tree))
	assert_eq(tree.index_of_id(&"bridge"), 5)
	assert_eq(tree.index_of_id(&"missing"), -1)
	assert_eq(tree.origin_indices(), PackedInt32Array([0, 3]))
	assert_eq(tree.neighbor_indices(0), PackedInt32Array([1, 7]))
	assert_eq(tree.neighbor_indices(5), PackedInt32Array([1, 4]))


func test_origins_and_bidirectional_bridge_reachability() -> void:
	var owned: PackedByteArray = PathMask.empty()
	assert_true(PathGraph.is_reachable(tree, owned, 0))
	assert_true(PathGraph.is_reachable(tree, owned, 3))
	assert_false(PathGraph.is_reachable(tree, owned, 1))
	assert_false(PathGraph.is_reachable(tree, owned, 5))

	# Owning spoke_a lets you enter bridge (5), and owning bridge lets you cross into spoke_b (4).
	owned = PathMask.with_bit(owned, 0)
	owned = PathMask.with_bit(owned, 1)
	assert_true(PathGraph.is_reachable(tree, owned, 5))
	assert_false(PathGraph.is_reachable(tree, owned, 4))
	owned = PathMask.with_bit(owned, 5)
	assert_true(PathGraph.is_reachable(tree, owned, 4), "cross spoke via bridge")


func test_can_refund_prevents_orphaning_nodes() -> void:
	var owned: PackedByteArray = PathMask.empty()
	for idx in [0, 1, 5, 4]:
		PathMask.set_bit(owned, idx)
	assert_true(PathGraph.can_refund(tree, owned, 4), "leaf can be refunded")
	assert_false(PathGraph.can_refund(tree, owned, 5), "bridge holds spoke_b")
	assert_false(PathGraph.can_refund(tree, owned, 1), "spoke_a holds bridge and spoke_b")
	assert_false(PathGraph.can_refund(tree, owned, 0), "sole origin cannot be refunded")

	# Once origin_b (3) is also owned, bridge (5) is no longer a cut vertex!
	PathMask.set_bit(owned, 3)
	assert_true(PathGraph.can_refund(tree, owned, 5), "both sides anchored by origins")
	assert_true(PathGraph.can_refund(tree, owned, 0), "remaining nodes stay connected via origin_b")


func test_can_refund_respects_hard_requires_and_last_node() -> void:
	tree.nodes[2].requires.assign([tree.nodes[1]])
	tree.invalidate_cache()
	var owned: PackedByteArray = PathMask.empty()
	for idx in [0, 1, 2, 7]:
		PathMask.set_bit(owned, idx)
	assert_false(
		PathGraph.can_refund(tree, owned, 1), "graph stays connected via 7, but 2 requires 1"
	)
	var solo: PackedByteArray = PathMask.with_bit(PathMask.empty(), 0)
	assert_true(PathGraph.can_refund(tree, solo, 0), "can refund sole remaining node")


func test_shortest_path_prefers_lowest_core_cost_and_avoids_rivals() -> void:
	var owned: PackedByteArray = PathMask.with_bit(PathMask.empty(), 0)
	# Path 0 -> 1 -> 2 costs 1 + 2 = 3 Cores; path 0 -> 7 -> 2 costs 5 + 2 = 7 Cores.
	assert_eq(PathGraph.shortest_path(tree, owned, 2), PackedInt32Array([1, 2]))

	# Lock out spoke_a (1) via a rival on origin_a? Instead add rival between 1 and 3, own 3.
	tree.nodes[1].excludes.assign([tree.nodes[3]])
	tree.invalidate_cache()
	PathMask.set_bit(owned, 3)
	# Now 1 is rival-blocked, so route to 2 must detour via 7 (cost 7) or 4->5 (blocked by 1)!
	assert_eq(PathGraph.shortest_path(tree, owned, 2), PackedInt32Array([7, 2]))
	assert_eq(PathGraph.shortest_path(tree, owned, 1), PackedInt32Array(), "rival-blocked target")
	assert_eq(PathGraph.shortest_path(tree, owned, 0), PackedInt32Array(), "already owned")


func test_shortest_path_crosses_bridge_from_empty_mask() -> void:
	var empty_mask: PackedByteArray = PathMask.empty()
	# To reach cheap_b (6): origin_b (1) -> spoke_b (1) -> cheap_b (1) = 3 Cores.
	assert_eq(PathGraph.shortest_path(tree, empty_mask, 6), PackedInt32Array([3, 4, 6]))


func test_all_reachable_detects_orphan_island() -> void:
	assert_eq(PathGraph.all_reachable_from_origins(tree).size(), tree.nodes.size())
	var island: PathNode = _make_node(&"island", PathNode.Kind.MINOR, 1)
	tree.nodes.append(island)
	var reachable: PackedInt32Array = PathGraph.all_reachable_from_origins(tree)
	assert_eq(reachable.size(), tree.nodes.size() - 1)
	assert_false(reachable.has(tree.nodes.size() - 1))


func test_has_requires_cycle_detects_loops() -> void:
	assert_false(PathGraph.has_requires_cycle(tree))
	tree.nodes[1].requires.assign([tree.nodes[2]])
	tree.nodes[2].requires.assign([tree.nodes[1]])
	tree.invalidate_cache()
	assert_true(PathGraph.has_requires_cycle(tree))
