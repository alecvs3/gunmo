class_name PathBoard
extends Control
## Enshrouded-style radial constellation Path canvas:
## Layer 0: Analytic cosmic nebula + astrolabe shader backdrop.
## Layer 1 & 2: Custom-drawn BaseCanvas + additive GlowCanvas (delegated to PathBoardDraw).

signal node_selected(index: int)
signal node_take_triggered(index: int)
signal node_bookmarked(index: int)

const CELL := Vector2(150, 132)
const MARGIN := Vector2(24, 40)
const DRAG_DEADZONE: float = 6.0
const HOLD_TAKE_SECONDS: float = 0.35
const BACKDROP_SHADER: Shader = preload("res://ui/shaders/path_backdrop.gdshader")

var camera := PathCamera.new()
var vfx := PathVfx.new()
var _tree: PathTree
var _progress := PathProgress.new()
var _in_break: bool = false
var _steps_per_break: int = 1
var _selected: int = 0
var _hovered: int = -1
var _bookmarked: int = -1
var _owners: Dictionary = {}
var _search_query: String = ""
var _family_filter: StringName = &""
var _only_reachable: bool = false
var _spots := PackedVector2Array()
var _edges: Array[Vector2i] = []
var _banners: Array[Dictionary] = []
var _preview_route := PackedInt32Array()
var _time_sec: float = 0.0
var _fitted: bool = false
var _last_owned := PackedByteArray()
var _has_seen_owned: bool = false
var _dragging: bool = false
var _drag_moved: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _hold_node: int = -1
var _hold_time: float = 0.0

var _backdrop := ColorRect.new()
var _backdrop_mat := ShaderMaterial.new()
var _base_canvas := Control.new()
var _glow_canvas := Control.new()
var _hover_card := PathHoverCard.new()


static func cell_bounds(tree: PathTree) -> Rect2:
	return PathBoardDraw.cell_bounds(tree)


static func spot(tree: PathTree, index: int) -> Vector2:
	return PathBoardDraw.spot(tree, index)


static func board_size(tree: PathTree) -> Vector2:
	return PathBoardDraw.board_size(tree)


func setup(tree: PathTree) -> void:
	_tree = tree
	clip_contents = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_CLICK
	_spots.resize(_tree.nodes.size())
	for i in _tree.nodes.size():
		_spots[i] = spot(_tree, i)
	_edges = PathBoardEdges.collect_edges(_tree)
	_banners = PathSearch.cluster_banners(_tree, _spots)
	_build_layers()
	resized.connect(_on_resized)


func show_state(
	progress: PathProgress,
	in_break: bool,
	selected: int,
	owners: Dictionary,
	steps_per_break: int = 1
) -> void:
	_progress = progress
	_in_break = in_break
	_selected = selected
	_owners = owners
	_steps_per_break = steps_per_break
	_recompute_preview()
	_queue_redraw_all()


func sync_unlock_vfx(current_mask: PackedByteArray) -> int:
	if not _has_seen_owned:
		_last_owned = current_mask.duplicate()
		_has_seen_owned = true
		return 0
	if current_mask == _last_owned:
		return 0
	var count: int = PathBoardDraw.spawn_newly_unlocked(_tree, _progress, _last_owned, _spots, vfx)
	_last_owned = current_mask.duplicate()
	return count


func quick_step_info(progress: PathProgress, in_break: bool) -> Dictionary:
	return PathBoardDraw.quick_step_info(_tree, progress, _bookmarked, in_break, _steps_per_break)


func set_filters(query: String, family: StringName, only_reachable: bool) -> void:
	_search_query = query
	_family_filter = family
	_only_reachable = only_reachable
	_queue_redraw_all()


func set_bookmarked(index: int) -> void:
	_bookmarked = index
	_recompute_preview()
	_queue_redraw_all()


func fit_view(instant: bool = false) -> void:
	if _spots.is_empty():
		return
	var b := Rect2(_spots[0], Vector2.ZERO)
	for p in _spots:
		b = b.expand(p)
	camera.fit_bounds(b, size, instant)
	_fitted = true
	_queue_redraw_all()


func hit_test(screen_pos: Vector2) -> int:
	if _tree == null:
		return -1
	var best: int = -1
	var best_d2: float = INF
	for i in _spots.size():
		var sc: Vector2 = camera.world_to_screen(_spots[i], size)
		var r: float = PathTokenArt.radius_for(_tree.node(i)) * camera.zoom + 6.0
		var d2: float = sc.distance_squared_to(screen_pos)
		if d2 <= r * r and d2 < best_d2:
			best = i
			best_d2 = d2
	return best


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time_sec += delta
	camera.step(delta, _keyboard_pan())
	if vfx.has_active():
		vfx.step(delta)
	_step_hold_take(delta)
	_sync_shader_uniforms()
	_queue_redraw_all()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)


func _handle_mouse_button(mb: InputEventMouseButton) -> void:
	if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		camera.zoom_at(PathCamera.ZOOM_STEP, mb.position, size)
		accept_event()
		return
	if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		camera.zoom_at(1.0 / PathCamera.ZOOM_STEP, mb.position, size)
		accept_event()
		return
	if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		var hit: int = hit_test(mb.position)
		if hit >= 0:
			node_bookmarked.emit(hit)
			accept_event()
			return
	if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_MIDDLE:
		_handle_drag_or_click(mb)


func _handle_drag_or_click(mb: InputEventMouseButton) -> void:
	if mb.pressed:
		_dragging = true
		_drag_moved = false
		_press_pos = mb.position
		var hit: int = hit_test(mb.position)
		if (
			mb.button_index == MOUSE_BUTTON_LEFT
			and hit >= 0
			and (
				PathRules.status(_tree, _progress, hit, _in_break, _steps_per_break)
				== PathRules.Status.AVAILABLE
			)
		):
			_hold_node = hit
			_hold_time = 0.0
		accept_event()
		return
	var was_click: bool = _dragging and not _drag_moved
	_dragging = false
	_hold_node = -1
	_hold_time = 0.0
	if was_click and mb.button_index == MOUSE_BUTTON_LEFT:
		var hit: int = hit_test(mb.position)
		if hit >= 0:
			node_selected.emit(hit)
		else:
			_try_banner_click(mb.position)
		accept_event()


func _handle_mouse_motion(mm: InputEventMouseMotion) -> void:
	if _dragging:
		if not _drag_moved and mm.position.distance_to(_press_pos) > DRAG_DEADZONE:
			_drag_moved = true
			_hold_node = -1
		if _drag_moved:
			camera.pan_by_screen(mm.relative)
			_hover_card.visible = false
			accept_event()
			return
	var hit: int = hit_test(mm.position)
	if hit != _hovered:
		_hovered = hit
		_recompute_preview()
	if _hovered >= 0:
		_hover_card.show_hover(_tree, _hovered, _progress, _preview_route, mm.position, size)
	else:
		_hover_card.visible = false


func _step_hold_take(delta: float) -> void:
	if _hold_node < 0:
		return
	_hold_time += delta
	if _hold_time >= HOLD_TAKE_SECONDS:
		var target: int = _hold_node
		_hold_node = -1
		_hold_time = 0.0
		_dragging = false
		node_selected.emit(target)
		node_take_triggered.emit(target)


func _try_banner_click(screen_pos: Vector2) -> void:
	for banner in _banners:
		if camera.world_to_screen(banner["world_pos"], size).distance_to(screen_pos) < 54.0:
			camera.focus_world((banner["world_pos"] as Vector2) * 0.55, 0.95)
			return


func _keyboard_pan() -> Vector2:
	var focus: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if focus is LineEdit:
		return Vector2.ZERO
	var x: float = (
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
		- float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	)
	var y: float = (
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
		- float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	)
	return Vector2(x, y).normalized()


func _build_layers() -> void:
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_mat.shader = BACKDROP_SHADER
	_backdrop.material = _backdrop_mat
	add_child(_backdrop)
	_base_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_base_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base_canvas.draw.connect(_on_draw_base)
	add_child(_base_canvas)
	_glow_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_canvas.material = add_mat
	_glow_canvas.draw.connect(_on_draw_glow)
	add_child(_glow_canvas)
	add_child(_hover_card)


func _on_resized() -> void:
	if not _fitted and size.x > 10.0 and size.y > 10.0:
		fit_view(true)
	_sync_shader_uniforms()


func _recompute_preview() -> void:
	var target: int = _hovered if _hovered >= 0 else _bookmarked
	if _tree == null or target < 0 or _progress.owns(target):
		_preview_route = PackedInt32Array()
		return
	_preview_route = PathGraph.shortest_path(_tree, _progress.owned_mask, target)


func _sync_shader_uniforms() -> void:
	_backdrop_mat.set_shader_parameter("cam_offset", camera.position)
	_backdrop_mat.set_shader_parameter("cam_zoom", camera.zoom)
	_backdrop_mat.set_shader_parameter("view_size", size.max(Vector2.ONE))
	_backdrop_mat.set_shader_parameter("time_sec", _time_sec)


func _queue_redraw_all() -> void:
	_base_canvas.queue_redraw()
	_glow_canvas.queue_redraw()


func _draw_context() -> Dictionary:
	return {
		"tree": _tree,
		"camera": camera,
		"view_size": size,
		"progress": _progress,
		"spots": _spots,
		"edges": _edges,
		"banners": _banners,
		"selected": _selected,
		"hovered": _hovered,
		"bookmarked": _bookmarked,
		"owners": _owners,
		"in_break": _in_break,
		"steps_per_break": _steps_per_break,
		"search_query": _search_query,
		"family_filter": _family_filter,
		"only_reachable": _only_reachable,
		"preview_route": _preview_route,
		"time_sec": _time_sec,
		"vfx": vfx,
		"hold_node": _hold_node,
		"hold_frac": clampf(_hold_time / HOLD_TAKE_SECONDS, 0.0, 1.0) if _hold_node >= 0 else 0.0,
	}


func _on_draw_base() -> void:
	PathBoardDraw.draw_base(_base_canvas, _draw_context())


func _on_draw_glow() -> void:
	PathBoardDraw.draw_glow(_glow_canvas, _draw_context())
