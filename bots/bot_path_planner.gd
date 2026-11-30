class_name BotPathPlanner
extends RefCounted
## Pure radial Path route planner for bots in Waves: picks a high-synergy Capstone/Notable
## matching the bot's weapon tags, pet kind, and profile preferences, then walks the shortest
## Core-cost path (PathGraph.shortest_path) one step at a time, saving Cores when needed.


## Returns the next node index for the bot to take this break, or -1 to save Cores / wait.
static func choose_step(
	tree: PathTree,
	progress: PathProgress,
	weapon: WeaponData,
	pet: PetData,
	preferences: Array[StringName],
	peer_id: int,
	in_break: bool,
	steps_per_break: int = 1
) -> int:
	if tree == null or not in_break:
		return -1
	if steps_per_break > 0 and progress.steps_used >= steps_per_break:
		return -1
	var goal_route: PackedInt32Array = _best_route(
		tree, progress, weapon, pet, preferences, peer_id
	)
	if goal_route.is_empty():
		return -1
	var next_idx: int = goal_route[0]
	if PathRules.check(tree, progress, next_idx, in_break, steps_per_break).is_empty():
		return next_idx
	return -1


static func _best_route(
	tree: PathTree,
	progress: PathProgress,
	weapon: WeaponData,
	pet: PetData,
	preferences: Array[StringName],
	peer_id: int
) -> PackedInt32Array:
	var best_route := PackedInt32Array()
	var best_score: float = -1.0
	var pet_tag: StringName = _pet_tag(pet)
	for i in tree.nodes.size():
		var path_node: PathNode = tree.node(i)
		if path_node == null or progress.owns(i) or PathRules.is_locked_out(tree, progress, i):
			continue
		if (
			path_node.kind
			not in [PathNode.Kind.CAPSTONE, PathNode.Kind.NOTABLE, PathNode.Kind.BRIDGE]
		):
			continue
		var route: PackedInt32Array = PathGraph.shortest_path(tree, progress.owned_mask, i)
		if route.is_empty():
			continue
		var score: float = _score_target(path_node, weapon, pet_tag, preferences, peer_id, i)
		var cost: float = float(_route_cost(tree, route) + 1)
		var value: float = score / cost
		if value > best_score:
			best_score = value
			best_route = route
	return best_route


static func _score_target(
	path_node: PathNode,
	weapon: WeaponData,
	pet_tag: StringName,
	preferences: Array[StringName],
	peer_id: int,
	index: int
) -> float:
	var score: float = 2.0
	if path_node.kind == PathNode.Kind.CAPSTONE:
		score = 3.2
	elif path_node.kind == PathNode.Kind.BRIDGE:
		score = 1.8
	if weapon != null:
		for tag in weapon.tags:
			if tag in path_node.tags:
				score += 2.2
	if not pet_tag.is_empty() and pet_tag in path_node.tags:
		score += 2.6
	for pref in preferences:
		if pref in path_node.tags:
			score += 1.5
	var jitter: float = float(absi(hash([peer_id, index])) % 100) / 1000.0
	return score + jitter


static func _route_cost(tree: PathTree, route: PackedInt32Array) -> int:
	var total: int = 0
	for idx in route:
		total += tree.node(idx).core_cost
	return total


static func _pet_tag(pet: PetData) -> StringName:
	if pet is HealerData:
		return &"healer"
	if pet is WizardData:
		return &"wizard"
	if pet is SoldierData:
		return &"soldier"
	return &""
