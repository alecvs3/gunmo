class_name PathSearch
extends RefCounted
## Pure search, filtering, and outer archetype banner placement for the radial Path board.


## Returns true if node `index` matches the text query and optional family/reachable filters.
static func matches(
	tree: PathTree,
	index: int,
	query: String,
	family_filter: StringName = &"",
	only_reachable: bool = false,
	progress: PathProgress = null,
	in_break: bool = false,
	steps_per_break: int = 1
) -> bool:
	var path_node: PathNode = tree.node(index)
	if path_node == null:
		return false
	if not family_filter.is_empty() and path_node.family != family_filter:
		return false
	if only_reachable and progress != null:
		if (
			PathRules.status(tree, progress, index, in_break, steps_per_break)
			!= PathRules.Status.AVAILABLE
		):
			return false
	var q: String = query.strip_edges().to_lower()
	if q.is_empty():
		return true
	return _haystack(path_node).contains(q)


## Returns all node indices matching the query & filters.
static func matching_indices(
	tree: PathTree,
	query: String,
	family_filter: StringName = &"",
	only_reachable: bool = false,
	progress: PathProgress = null,
	in_break: bool = false,
	steps_per_break: int = 1
) -> PackedInt32Array:
	var found := PackedInt32Array()
	if tree == null:
		return found
	for i in tree.nodes.size():
		if matches(
			tree, i, query, family_filter, only_reachable, progress, in_break, steps_per_break
		):
			found.append(i)
	return found


## Computes outer archetype banner positions in world space for radial clusters or legacy branches.
static func cluster_banners(tree: PathTree, world_spots: PackedVector2Array) -> Array[Dictionary]:
	var banners: Array[Dictionary] = []
	if tree == null or world_spots.is_empty():
		return banners
	if not tree.clusters.is_empty():
		for cl in tree.clusters:
			if cl == null:
				continue
			var anchor: Vector2 = _cluster_anchor(tree, cl.id, world_spots)
			if anchor != Vector2.INF:
				(
					banners
					. append(
						{
							"id": cl.id,
							"label": cl.display_name.to_upper(),
							"world_pos": anchor,
							"color": cl.color,
						}
					)
				)
		return banners
	for branch in tree.branches():
		var top_anchor: Vector2 = _branch_anchor(tree, branch, world_spots)
		if top_anchor != Vector2.INF:
			(
				banners
				. append(
					{
						"id": StringName(branch),
						"label": branch.to_upper(),
						"world_pos": top_anchor,
						"color": PathPalette.GOLD_BODY,
					}
				)
			)
	return banners


static func _haystack(path_node: PathNode) -> String:
	var parts: PackedStringArray = PackedStringArray(
		[
			path_node.display_name,
			path_node.description,
			path_node.branch,
			String(path_node.family),
			String(path_node.cluster),
		]
	)
	for tag in path_node.tags:
		parts.append(String(tag))
	return " ".join(parts).to_lower()


static func _cluster_anchor(
	tree: PathTree, cluster_id: StringName, world_spots: PackedVector2Array
) -> Vector2:
	var sum := Vector2.ZERO
	var count: int = 0
	var max_dist: float = 0.0
	for i in mini(tree.nodes.size(), world_spots.size()):
		var n: PathNode = tree.node(i)
		if n == null or n.cluster != cluster_id:
			continue
		sum += world_spots[i]
		count += 1
		max_dist = maxf(max_dist, world_spots[i].length())
	if count == 0:
		return Vector2.INF
	var dir: Vector2 = (sum / float(count)).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.UP
	return dir * (max_dist + 88.0)


static func _branch_anchor(
	tree: PathTree, branch: String, world_spots: PackedVector2Array
) -> Vector2:
	var left: float = INF
	var right: float = -INF
	var top: float = INF
	for i in mini(tree.nodes.size(), world_spots.size()):
		var n: PathNode = tree.node(i)
		if n != null and n.branch == branch:
			left = minf(left, world_spots[i].x)
			right = maxf(right, world_spots[i].x)
			top = minf(top, world_spots[i].y)
	if left == INF:
		return Vector2.INF
	return Vector2((left + right) * 0.5, top - 78.0)
