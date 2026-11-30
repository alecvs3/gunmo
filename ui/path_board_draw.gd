class_name PathBoardDraw
extends RefCounted
## Pure drawing helper for PathBoard: renders BaseCanvas (edges, nodes, teammate pips, LOD
## labels, outer banners) and GlowCanvas (additive conduits, node halos, PathVfx).

const CELL := Vector2(150, 132)
const MARGIN := Vector2(24, 40)


static func cell_bounds(tree: PathTree) -> Rect2:
	var bounds := Rect2()
	var first: bool = true
	for path_node in tree.nodes:
		if path_node == null:
			continue
		if first:
			bounds = Rect2(path_node.board_position, Vector2.ZERO)
			first = false
		bounds = bounds.expand(path_node.board_position)
	return bounds


static func spot(tree: PathTree, index: int) -> Vector2:
	var path_node: PathNode = tree.node(index)
	if path_node == null:
		return Vector2.ZERO
	var b: Rect2 = cell_bounds(tree)
	if b.size.x > 25.0 or b.size.y > 25.0:
		return path_node.board_position
	return MARGIN + (path_node.board_position - b.position) * CELL + CELL * 0.5


static func board_size(tree: PathTree) -> Vector2:
	var b: Rect2 = cell_bounds(tree)
	if b.size.x > 25.0 or b.size.y > 25.0:
		return b.size + Vector2(180.0, 180.0)
	return MARGIN * 2.0 + (b.size + Vector2.ONE) * CELL


static func draw_base(canvas: Control, ctx: Dictionary) -> void:
	var tree: PathTree = ctx["tree"]
	if tree == null:
		return
	var camera: PathCamera = ctx["camera"]
	var view_size: Vector2 = ctx["view_size"]
	var progress: PathProgress = ctx["progress"]
	var spots: PackedVector2Array = ctx["spots"]
	var focus_idx: int = ctx["hovered"] if int(ctx["hovered"]) >= 0 else int(ctx["selected"])
	PathBoardEdges.draw_base(
		canvas, tree, ctx["edges"], spots, camera, view_size, progress.owned_mask, focus_idx
	)
	var filtering: bool = _is_filtering(ctx)
	for i in tree.nodes.size():
		_draw_node_base(canvas, i, ctx, filtering)
	for banner in ctx["banners"]:
		var sc: Vector2 = camera.world_to_screen(banner["world_pos"], view_size)
		PathTokenArt.draw_banner_pill(canvas, sc, banner["label"], banner["color"])


static func draw_glow(canvas: Control, ctx: Dictionary) -> void:
	var tree: PathTree = ctx["tree"]
	if tree == null:
		return
	var camera: PathCamera = ctx["camera"]
	var view_size: Vector2 = ctx["view_size"]
	var progress: PathProgress = ctx["progress"]
	var spots: PackedVector2Array = ctx["spots"]
	var time_sec: float = ctx["time_sec"]
	PathBoardEdges.draw_glow(
		canvas,
		tree,
		ctx["edges"],
		spots,
		camera,
		view_size,
		progress.owned_mask,
		ctx["preview_route"],
		time_sec
	)
	var pulse: float = 0.5 + 0.5 * sin(time_sec * 3.5)
	var filtering: bool = _is_filtering(ctx)
	for i in tree.nodes.size():
		_draw_node_glow(canvas, i, ctx, pulse, filtering)
	var hold_node: int = ctx["hold_node"]
	var hold_pos: Vector2 = spots[hold_node] if hold_node >= 0 else Vector2.ZERO
	var hold_r: float = PathTokenArt.radius_for(tree.node(hold_node)) if hold_node >= 0 else 0.0
	(ctx["vfx"] as PathVfx).draw_glow(canvas, camera, view_size, hold_pos, hold_r, ctx["hold_frac"])


static func _draw_node_base(canvas: Control, index: int, ctx: Dictionary, filtering: bool) -> void:
	var tree: PathTree = ctx["tree"]
	var path_node: PathNode = tree.node(index)
	if path_node == null:
		return
	var camera: PathCamera = ctx["camera"]
	var sc: Vector2 = camera.world_to_screen(
		(ctx["spots"] as PackedVector2Array)[index], ctx["view_size"]
	)
	var r: float = PathTokenArt.radius_for(path_node) * camera.zoom
	var progress: PathProgress = ctx["progress"]
	var st: PathRules.Status = PathRules.status(
		tree, progress, index, ctx["in_break"], ctx["steps_per_break"]
	)
	var shown: PathTokenArt.Look = PathTokenArt.look(
		st, PathRules.is_locked_out(tree, progress, index)
	)
	var alpha: float = 1.0 if (not filtering or _matches(index, ctx)) else 0.22
	PathTokenArt.draw(
		canvas,
		sc,
		r,
		path_node,
		shown,
		index == int(ctx["selected"]),
		PathPalette.node_accent(tree, path_node),
		alpha
	)
	var team: Array[String] = (ctx["owners"] as Dictionary).get(index, [] as Array[String])
	PathTokenArt.draw_team_pips(canvas, sc, r, team)
	var lod: float = (
		camera.notable_label_alpha()
		if path_node.kind != PathNode.Kind.MINOR
		else camera.minor_label_alpha()
	)
	if lod * alpha >= 0.08:
		var col := Color(0.95, 0.96, 1.0, lod * alpha * 0.92)
		PathTokenArt.draw_centred(canvas, path_node.display_name, sc.x, sc.y + r + 14.0, 11, col)


static func _draw_node_glow(
	canvas: Control, index: int, ctx: Dictionary, pulse: float, filtering: bool
) -> void:
	var tree: PathTree = ctx["tree"]
	var path_node: PathNode = tree.node(index)
	if path_node == null:
		return
	var progress: PathProgress = ctx["progress"]
	var st: PathRules.Status = PathRules.status(
		tree, progress, index, ctx["in_break"], ctx["steps_per_break"]
	)
	var shown: PathTokenArt.Look = PathTokenArt.look(
		st, PathRules.is_locked_out(tree, progress, index)
	)
	var preview: PackedInt32Array = ctx["preview_route"]
	var hi: bool = (
		index == int(ctx["bookmarked"]) or index in preview or (filtering and _matches(index, ctx))
	)
	if shown != PathTokenArt.Look.OWNED and shown != PathTokenArt.Look.AVAILABLE and not hi:
		return
	var camera: PathCamera = ctx["camera"]
	var sc: Vector2 = camera.world_to_screen(
		(ctx["spots"] as PackedVector2Array)[index], ctx["view_size"]
	)
	PathTokenArt.draw_glow_halo(
		canvas,
		sc,
		PathTokenArt.radius_for(path_node) * camera.zoom,
		shown,
		PathPalette.node_accent(tree, path_node),
		pulse,
		hi
	)


static func _is_filtering(ctx: Dictionary) -> bool:
	return (
		not (ctx["search_query"] as String).strip_edges().is_empty()
		or not (ctx["family_filter"] as StringName).is_empty()
		or bool(ctx["only_reachable"])
	)


static func _matches(index: int, ctx: Dictionary) -> bool:
	return PathSearch.matches(
		ctx["tree"],
		index,
		ctx["search_query"],
		ctx["family_filter"],
		ctx["only_reachable"],
		ctx["progress"],
		ctx["in_break"],
		ctx["steps_per_break"]
	)


static func quick_step_info(
	tree: PathTree, progress: PathProgress, bookmarked: int, in_break: bool, steps_per_break: int
) -> Dictionary:
	if tree == null or bookmarked < 0 or progress.owns(bookmarked):
		return {}
	var route: PackedInt32Array = PathGraph.shortest_path(tree, progress.owned_mask, bookmarked)
	if route.is_empty():
		return {}
	var next_idx: int = route[0]
	var goal_name: String = tree.node(bookmarked).display_name
	var next_node: PathNode = tree.node(next_idx)
	var st: PathRules.Status = PathRules.status(tree, progress, next_idx, in_break, steps_per_break)
	return {
		"next": next_idx,
		"text":
		(
			"Goal %s -> Next: %s (%s)"
			% [goal_name, next_node.display_name, PathDetail.cores_text(next_node.core_cost)]
		),
		"can_take": st == PathRules.Status.AVAILABLE,
	}


static func spawn_newly_unlocked(
	tree: PathTree,
	progress: PathProgress,
	prev_mask: PackedByteArray,
	spots: PackedVector2Array,
	vfx: PathVfx
) -> int:
	var count: int = 0
	for idx in PathMask.indices(progress.owned_mask):
		if PathMask.has(prev_mask, idx) or idx >= spots.size():
			continue
		var from_pts := PackedVector2Array()
		for n in tree.neighbor_indices(idx):
			if progress.owns(n):
				from_pts.append(spots[n])
		for req in tree.requires_indices(idx):
			if progress.owns(req):
				from_pts.append(spots[req])
		var path_node: PathNode = tree.node(idx)
		vfx.spawn_unlock(
			spots[idx],
			PathTokenArt.radius_for(path_node),
			from_pts,
			PathPalette.node_accent(tree, path_node)
		)
		count += 1
	return count
