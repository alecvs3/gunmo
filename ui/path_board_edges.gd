class_name PathBoardEdges
extends RefCounted
## Batched conduit edge renderer for the radial Path constellation:
## Pass 1 (BaseCanvas): locked, frontier, and rival exclusion links (clipped to node bezels).
## Pass 2 (GlowCanvas, BLEND_MODE_ADD): 3-pass glowing golden active conduits, animated energy
## motes, and cyan-gold shortest-path preview / bookmarked route beams.

const BEZIER_STEPS: int = 12


## Collects unique undirected/directed visual edges as Array of [from_idx, to_idx].
static func collect_edges(tree: PathTree) -> Array[Vector2i]:
	var edges: Array[Vector2i] = []
	var seen: Dictionary = {}
	for i in tree.nodes.size():
		if tree.node(i) == null:
			continue
		for n in tree.neighbor_indices(i):
			var lo: int = mini(i, n)
			var hi: int = maxi(i, n)
			var key := Vector2i(lo, hi)
			if not seen.has(key):
				seen[key] = true
				edges.append(key)
		for req in tree.requires_indices(i):
			var lo: int = mini(i, req)
			var hi: int = maxi(i, req)
			var key := Vector2i(lo, hi)
			if not seen.has(key):
				seen[key] = true
				edges.append(key)
	return edges


static func draw_base(
	canvas: Control,
	tree: PathTree,
	edges: Array[Vector2i],
	spots: PackedVector2Array,
	camera: PathCamera,
	view_size: Vector2,
	owned_mask: PackedByteArray,
	focus_idx: int
) -> void:
	var base_w: float = clampf(2.4 * camera.zoom, 1.3, 3.4)
	for edge in edges:
		var a: int = edge.x
		var b: int = edge.y
		var a_owned: bool = PathMask.has(owned_mask, a)
		var b_owned: bool = PathMask.has(owned_mask, b)
		if a_owned and b_owned:
			continue
		var col: Color = (
			PathPalette.FRONTIER_EDGE if (a_owned or b_owned) else PathPalette.LOCKED_EDGE
		)
		var pts: PackedVector2Array = _edge_points(tree, a, b, spots, camera, view_size)
		canvas.draw_polyline(pts, col, base_w, true)
	_draw_rivals(canvas, tree, spots, camera, view_size, focus_idx, base_w)


static func draw_glow(
	canvas: Control,
	tree: PathTree,
	edges: Array[Vector2i],
	spots: PackedVector2Array,
	camera: PathCamera,
	view_size: Vector2,
	owned_mask: PackedByteArray,
	preview_route: PackedInt32Array,
	time_sec: float
) -> void:
	var base_w: float = clampf(2.6 * camera.zoom, 1.5, 4.0)
	var glow_tex: Texture2D = PathPalette.glow_texture()
	for edge in edges:
		var a: int = edge.x
		var b: int = edge.y
		if PathMask.has(owned_mask, a) and PathMask.has(owned_mask, b):
			var pts: PackedVector2Array = _edge_points(tree, a, b, spots, camera, view_size)
			_draw_gold_conduit(canvas, pts, base_w, glow_tex, time_sec, float(a * 7 + b) * 0.23)
	_draw_preview_route(canvas, tree, spots, camera, view_size, owned_mask, preview_route, base_w)


static func _draw_gold_conduit(
	canvas: Control,
	pts: PackedVector2Array,
	width: float,
	glow_tex: Texture2D,
	time_sec: float,
	seed_phase: float
) -> void:
	canvas.draw_polyline(pts, Color(PathPalette.GOLD_AURA, 0.18), width * 4.2, true)
	canvas.draw_polyline(pts, Color(PathPalette.GOLD_BODY, 0.52), width * 2.0, true)
	canvas.draw_polyline(pts, Color(PathPalette.GOLD_HOT, 0.92), width * 0.85, true)
	var t: float = fposmod(time_sec * 0.35 + seed_phase, 1.0)
	var mote: Vector2 = _sample_polyline(pts, t)
	var sz := Vector2.ONE * (width * 4.8)
	canvas.draw_texture_rect(
		glow_tex, Rect2(mote - sz * 0.5, sz), false, Color(PathPalette.GOLD_HOT, 0.85)
	)


static func _draw_preview_route(
	canvas: Control,
	tree: PathTree,
	spots: PackedVector2Array,
	camera: PathCamera,
	view_size: Vector2,
	owned_mask: PackedByteArray,
	route: PackedInt32Array,
	width: float
) -> void:
	if route.is_empty():
		return
	var anchor: int = _owned_anchor_for(tree, owned_mask, route[0])
	if anchor >= 0:
		var first_pts: PackedVector2Array = _edge_points(
			tree, anchor, route[0], spots, camera, view_size
		)
		canvas.draw_polyline(first_pts, Color(PathPalette.PREVIEW_CYAN, 0.28), width * 3.0, true)
		canvas.draw_polyline(first_pts, Color(PathPalette.PREVIEW_CYAN, 0.90), width * 1.15, true)
	for i in range(route.size() - 1):
		var pts: PackedVector2Array = _edge_points(
			tree, route[i], route[i + 1], spots, camera, view_size
		)
		canvas.draw_polyline(pts, Color(PathPalette.PREVIEW_CYAN, 0.28), width * 3.0, true)
		canvas.draw_polyline(pts, Color(PathPalette.PREVIEW_CYAN, 0.90), width * 1.15, true)


static func _owned_anchor_for(tree: PathTree, owned_mask: PackedByteArray, first_step: int) -> int:
	for n in tree.neighbor_indices(first_step):
		if PathMask.has(owned_mask, n):
			return n
	for req in tree.requires_indices(first_step):
		if PathMask.has(owned_mask, req):
			return req
	return -1


static func _draw_rivals(
	canvas: Control,
	tree: PathTree,
	spots: PackedVector2Array,
	camera: PathCamera,
	view_size: Vector2,
	focus_idx: int,
	width: float
) -> void:
	for i in tree.nodes.size():
		for rival in tree.rivals(i):
			if rival <= i:
				continue
			var focused: bool = focus_idx == i or focus_idx == rival
			var alpha: float = 0.85 if focused else 0.18
			var a: Vector2 = camera.world_to_screen(spots[i], view_size)
			var b: Vector2 = camera.world_to_screen(spots[rival], view_size)
			canvas.draw_dashed_line(a, b, Color(PathPalette.EXCLUDED_RED, alpha), width, 7.0)
			if focused:
				var mid: Vector2 = (a + b) * 0.5
				var r := Vector2(6.0, 6.0)
				var f := Vector2(6.0, -6.0)
				canvas.draw_line(mid - r, mid + r, PathPalette.EXCLUDED_RED, width, true)
				canvas.draw_line(mid - f, mid + f, PathPalette.EXCLUDED_RED, width, true)


static func _edge_points(
	tree: PathTree,
	a: int,
	b: int,
	spots: PackedVector2Array,
	camera: PathCamera,
	view_size: Vector2
) -> PackedVector2Array:
	var wa: Vector2 = spots[a]
	var wb: Vector2 = spots[b]
	var na: PathNode = tree.node(a)
	var nb: PathNode = tree.node(b)
	var ra: float = PathTokenArt.radius_for(na)
	var rb: float = PathTokenArt.radius_for(nb)
	var curved: bool = (
		na != null
		and nb != null
		and (na.kind == PathNode.Kind.BRIDGE or nb.kind == PathNode.Kind.BRIDGE)
		and wa.length() > 40.0
		and wb.length() > 40.0
	)
	if not curved:
		var dir: Vector2 = (wb - wa).normalized()
		var p0: Vector2 = camera.world_to_screen(wa + dir * ra, view_size)
		var p1: Vector2 = camera.world_to_screen(wb - dir * rb, view_size)
		return PackedVector2Array([p0, p1])
	var avg_r: float = (wa.length() + wb.length()) * 0.5
	var mid_dir: Vector2 = ((wa + wb) * 0.5).normalized()
	var ctrl: Vector2 = mid_dir * (avg_r * 1.07)
	var pts := PackedVector2Array()
	pts.resize(BEZIER_STEPS + 1)
	for step in BEZIER_STEPS + 1:
		var t: float = float(step) / float(BEZIER_STEPS)
		var omt: float = 1.0 - t
		var wp: Vector2 = omt * omt * wa + 2.0 * omt * t * ctrl + t * t * wb
		pts[step] = camera.world_to_screen(wp, view_size)
	return pts


static func _sample_polyline(pts: PackedVector2Array, t: float) -> Vector2:
	if pts.size() < 2:
		return pts[0] if pts.size() == 1 else Vector2.ZERO
	var scaled: float = clampf(t, 0.0, 1.0) * float(pts.size() - 1)
	var idx: int = mini(int(floor(scaled)), pts.size() - 2)
	return pts[idx].lerp(pts[idx + 1], scaled - float(idx))
