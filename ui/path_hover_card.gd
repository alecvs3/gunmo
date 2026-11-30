class_name PathHoverCard
extends PanelContainer
## Compact non-obscuring floating hover card on PathBoard showing node title, tier/archetype,
## description, Core cost, and shortest-path step/Core summary. Hidden by default.

const CARD_WIDTH: float = 236.0
const OFFSET := Vector2(22.0, -16.0)

var _title := HudMenu.label("", 15, Color.WHITE)
var _meta := HudMenu.label("", 11, HudMenu.GOLD)
var _desc := HudMenu.label("", 12, Color(0.92, 0.94, 0.98, 0.92))
var _route := HudMenu.label("", 11, PathPalette.PREVIEW_CYAN)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	custom_minimum_size.x = CARD_WIDTH
	add_theme_stylebox_override("panel", PathPalette.glass_box(PathPalette.GLASS_BORDER, 1, 6))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	for lbl in [_title, _meta, _desc, _route]:
		(lbl as Label).mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lbl)


func show_hover(
	tree: PathTree,
	index: int,
	progress: PathProgress,
	route: PackedInt32Array,
	screen_pos: Vector2,
	bounds_size: Vector2
) -> void:
	var path_node: PathNode = tree.node(index)
	if path_node == null:
		visible = false
		return
	_title.text = path_node.display_name.to_upper()
	_meta.text = (
		"%s · %s" % [PathDetail.where_text(path_node), PathDetail.cores_text(path_node.core_cost)]
	)
	_desc.text = path_node.description
	_route.text = _route_summary(tree, index, progress, route)
	_route.visible = not _route.text.is_empty()
	visible = true
	reset_size()
	position = clamp_card_position(screen_pos, size, bounds_size)


static func clamp_card_position(
	anchor: Vector2, card_size: Vector2, bounds_size: Vector2
) -> Vector2:
	var pos: Vector2 = anchor + OFFSET
	if pos.x + card_size.x > bounds_size.x - 8.0:
		pos.x = anchor.x - card_size.x - OFFSET.x
	if pos.y + card_size.y > bounds_size.y - 8.0:
		pos.y = bounds_size.y - card_size.y - 8.0
	return Vector2(
		clampf(pos.x, 8.0, maxf(bounds_size.x - card_size.x - 8.0, 8.0)),
		clampf(pos.y, 8.0, maxf(bounds_size.y - card_size.y - 8.0, 8.0))
	)


static func _route_summary(
	tree: PathTree, index: int, progress: PathProgress, route: PackedInt32Array
) -> String:
	if progress.owns(index):
		return "Owned"
	if PathRules.is_locked_out(tree, progress, index):
		return PathRules.locked_reason(tree, progress, index)
	if route.is_empty():
		return ""
	var total_cores: int = 0
	for step_idx in route:
		total_cores += tree.node(step_idx).core_cost
	var step_word: String = "1 step" if route.size() == 1 else "%d steps" % route.size()
	return (
		"Route: %s · %s total (Right-click to bookmark)"
		% [step_word, PathDetail.cores_text(total_cores)]
	)
