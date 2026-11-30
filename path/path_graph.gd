class_name PathGraph
extends RefCounted
## Pure deterministic graph algorithms over PathTree: radial neighbor reachability,
## refund connectivity validation, shortest Core-cost route planning, and integrity checks.

const _INF: int = 1 << 30


## True when the tree defines an explicit radial graph (origin nodes or neighbor edges).
static func has_graph_layout(tree: PathTree) -> bool:
	if not tree.origin_indices().is_empty():
		return true
	for i in mini(tree.nodes.size(), PathTree.MAX_NODES):
		if not tree.neighbor_indices(i).is_empty():
			return true
	return false


## True when `index` is an entry point (ORIGIN in graph trees, or root with no requires).
static func is_origin(tree: PathTree, index: int) -> bool:
	if not tree.is_node_index(index):
		return false
	if has_graph_layout(tree):
		return tree.nodes[index].kind == PathNode.Kind.ORIGIN
	return tree.requires_indices(index).is_empty()


## True when `index` can be reached via graph adjacency (always true for legacy requires trees).
static func is_reachable(tree: PathTree, owned: PackedByteArray, index: int) -> bool:
	if not tree.is_node_index(index):
		return false
	if not has_graph_layout(tree) or is_origin(tree, index):
		return true
	for neighbor in tree.neighbor_indices(index):
		if PathMask.has(owned, neighbor):
			return true
	return false


## True when removing `index` from `owned` preserves every remaining `requires` link and keeps
## all remaining owned nodes connected to an owned origin.
static func can_refund(tree: PathTree, owned: PackedByteArray, index: int) -> bool:
	if not tree.is_node_index(index) or not PathMask.has(owned, index):
		return false
	if _has_owned_dependent(tree, owned, index):
		return false
	var remaining: PackedByteArray = PathMask.without_bit(owned, index)
	var target_count: int = PathMask.count(remaining)
	if target_count == 0 or not has_graph_layout(tree):
		return true
	return _connected_owned_count(tree, remaining) == target_count


## Ordered unowned node indices forming the lowest Core-cost legal route from `owned` to
## `target`, or empty if `target` is invalid, already owned, rival-blocked, or unreachable.
static func shortest_path(tree: PathTree, owned: PackedByteArray, target: int) -> PackedInt32Array:
	if not tree.is_node_index(target) or PathMask.has(owned, target):
		return PackedInt32Array()
	if _is_rival_blocked(tree, owned, target):
		return PackedInt32Array()
	if not has_graph_layout(tree):
		return _legacy_requires_path(tree, owned, target)
	return _dijkstra_path(tree, owned, target)


## Sorted indices of all nodes reachable from at least one origin in `tree`.
static func all_reachable_from_origins(tree: PathTree) -> PackedInt32Array:
	var count: int = mini(tree.nodes.size(), PathTree.MAX_NODES)
	var graph_mode: bool = has_graph_layout(tree)
	var visited := PackedByteArray()
	visited.resize(count)
	visited.fill(0)
	var queue: Array[int] = []
	for i in count:
		if tree.is_node_index(i) and is_origin(tree, i):
			visited[i] = 1
			queue.append(i)
	_bfs_expand(tree, visited, queue, graph_mode)
	var found := PackedInt32Array()
	for i in count:
		if visited[i] == 1:
			found.append(i)
	return found


## True when directed `requires` edges contain a cycle.
static func has_requires_cycle(tree: PathTree) -> bool:
	var count: int = mini(tree.nodes.size(), PathTree.MAX_NODES)
	var state := PackedByteArray()
	state.resize(count)
	state.fill(0)
	for i in count:
		if state[i] == 0 and _dfs_cycle(tree, i, state):
			return true
	return false


static func _has_owned_dependent(tree: PathTree, owned: PackedByteArray, index: int) -> bool:
	for other in PathMask.indices(owned):
		if other != index and tree.requires_indices(other).has(index):
			return true
	return false


static func _connected_owned_count(tree: PathTree, remaining: PackedByteArray) -> int:
	var visited: PackedByteArray = PathMask.empty()
	var queue: Array[int] = []
	for origin in tree.origin_indices():
		if PathMask.has(remaining, origin):
			PathMask.set_bit(visited, origin)
			queue.append(origin)
	var head: int = 0
	while head < queue.size():
		var current: int = queue[head]
		head += 1
		for neighbor in tree.neighbor_indices(current):
			if PathMask.has(remaining, neighbor) and not PathMask.has(visited, neighbor):
				PathMask.set_bit(visited, neighbor)
				queue.append(neighbor)
	return PathMask.count(visited)


static func _is_rival_blocked(tree: PathTree, owned: PackedByteArray, index: int) -> bool:
	for rival in tree.rivals(index):
		if PathMask.has(owned, rival):
			return true
	return false


static func _dijkstra_path(tree: PathTree, owned: PackedByteArray, target: int) -> PackedInt32Array:
	var count: int = mini(tree.nodes.size(), PathTree.MAX_NODES)
	var dist := PackedInt32Array()
	var steps := PackedInt32Array()
	var prev := PackedInt32Array()
	var settled := PackedByteArray()
	dist.resize(count)
	steps.resize(count)
	prev.resize(count)
	settled.resize(count)
	dist.fill(_INF)
	steps.fill(_INF)
	prev.fill(-1)
	settled.fill(0)
	_seed_frontier(tree, owned, count, dist, steps)
	while true:
		var u: int = _pick_next(count, dist, steps, settled)
		if u < 0 or u == target:
			break
		settled[u] = 1
		_relax_neighbors(tree, owned, u, dist, steps, prev, settled)
	if dist[target] >= _INF:
		return PackedInt32Array()
	return _reconstruct(prev, target)


static func _seed_frontier(
	tree: PathTree,
	owned: PackedByteArray,
	count: int,
	dist: PackedInt32Array,
	steps: PackedInt32Array
) -> void:
	for i in count:
		if not tree.is_node_index(i) or PathMask.has(owned, i):
			continue
		if _is_rival_blocked(tree, owned, i) or not is_reachable(tree, owned, i):
			continue
		if not _requires_met(tree, owned, PackedInt32Array(), i):
			continue
		dist[i] = tree.nodes[i].core_cost
		steps[i] = 1


static func _pick_next(
	count: int, dist: PackedInt32Array, steps: PackedInt32Array, settled: PackedByteArray
) -> int:
	var best: int = -1
	for i in count:
		if settled[i] == 1 or dist[i] >= _INF:
			continue
		if best < 0 or dist[i] < dist[best] or (dist[i] == dist[best] and steps[i] < steps[best]):
			best = i
	return best


static func _relax_neighbors(
	tree: PathTree,
	owned: PackedByteArray,
	u: int,
	dist: PackedInt32Array,
	steps: PackedInt32Array,
	prev: PackedInt32Array,
	settled: PackedByteArray
) -> void:
	var path_u: PackedInt32Array = _reconstruct(prev, u)
	for v in tree.neighbor_indices(u):
		if settled[v] == 1 or PathMask.has(owned, v) or _is_rival_blocked(tree, owned, v):
			continue
		if _path_conflicts(tree, path_u, v) or not _requires_met(tree, owned, path_u, v):
			continue
		var new_dist: int = dist[u] + tree.nodes[v].core_cost
		var new_steps: int = steps[u] + 1
		var better_cost: bool = new_dist < dist[v]
		var same_cost: bool = new_dist == dist[v]
		var better_steps: bool = same_cost and new_steps < steps[v]
		var better_tie: bool = same_cost and new_steps == steps[v] and u < prev[v]
		if better_cost or better_steps or better_tie:
			dist[v] = new_dist
			steps[v] = new_steps
			prev[v] = u


static func _path_conflicts(tree: PathTree, path_nodes: PackedInt32Array, candidate: int) -> bool:
	for rival in tree.rivals(candidate):
		if path_nodes.has(rival):
			return true
	return false


static func _requires_met(
	tree: PathTree, owned: PackedByteArray, path_nodes: PackedInt32Array, candidate: int
) -> bool:
	for needed in tree.requires_indices(candidate):
		if not PathMask.has(owned, needed) and not path_nodes.has(needed):
			return false
	return true


static func _reconstruct(prev: PackedInt32Array, target: int) -> PackedInt32Array:
	var reversed := PackedInt32Array()
	var current: int = target
	while current >= 0:
		reversed.append(current)
		current = prev[current]
	reversed.reverse()
	return reversed


static func _legacy_requires_path(
	tree: PathTree, owned: PackedByteArray, target: int
) -> PackedInt32Array:
	var order := PackedInt32Array()
	var visiting := PackedInt32Array()
	if not _collect_requires(tree, owned, target, order, visiting):
		return PackedInt32Array()
	return order


static func _collect_requires(
	tree: PathTree,
	owned: PackedByteArray,
	index: int,
	order: PackedInt32Array,
	visiting: PackedInt32Array
) -> bool:
	if PathMask.has(owned, index) or order.has(index):
		return true
	if visiting.has(index) or _is_rival_blocked(tree, owned, index):
		return false
	visiting.append(index)
	for needed in tree.requires_indices(index):
		if not _collect_requires(tree, owned, needed, order, visiting):
			return false
	if _path_conflicts(tree, order, index):
		return false
	order.append(index)
	return true


static func _bfs_expand(
	tree: PathTree, visited: PackedByteArray, queue: Array[int], graph_mode: bool
) -> void:
	var count: int = visited.size()
	var head: int = 0
	while head < queue.size():
		var current: int = queue[head]
		head += 1
		if graph_mode:
			for neighbor in tree.neighbor_indices(current):
				if visited[neighbor] == 0:
					visited[neighbor] = 1
					queue.append(neighbor)
		else:
			for other in count:
				if visited[other] == 0 and tree.requires_indices(other).has(current):
					visited[other] = 1
					queue.append(other)


static func _dfs_cycle(tree: PathTree, index: int, state: PackedByteArray) -> bool:
	state[index] = 1
	for needed in tree.requires_indices(index):
		if state[needed] == 1:
			return true
		if state[needed] == 0 and _dfs_cycle(tree, needed, state):
			return true
	state[index] = 2
	return false
