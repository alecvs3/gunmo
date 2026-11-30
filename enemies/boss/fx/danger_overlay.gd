class_name DangerOverlay
extends CanvasLayer
## Layer 8 danger outline drawer (always above Layer 5 ScreenFx/Blackout, below Layer 20 HUD).
## Uses follow_viewport_enabled so world-space rings stay aligned with FairView camera zoom.

enum ShapeKind { STRIKE, PULL, GENERIC }

const LAYER_INDEX: int = 8
const RING_SEGMENTS: int = 48

var _canvas: Node2D
var _zones: Dictionary[StringName, Dictionary] = {}


func _init() -> void:
	layer = LAYER_INDEX
	follow_viewport_enabled = true


func _ready() -> void:
	_canvas = Node2D.new()
	_canvas.draw.connect(_draw_zones)
	add_child(_canvas)


func set_zone(id: StringName, zone: Dictionary) -> void:
	_zones[id] = zone
	if _canvas != null:
		_canvas.queue_redraw()


func clear_zone(id: StringName) -> void:
	_zones.erase(id)
	if _canvas != null:
		_canvas.queue_redraw()


func clear_all() -> void:
	_zones.clear()
	if _canvas != null:
		_canvas.queue_redraw()


func zone_count() -> int:
	return _zones.size()


## Pure: computes an edge-warning arrow when `world_pos` lies outside `view_rect`.
static func edge_arrow(world_pos: Vector2, view_rect: Rect2, margin: float = 28.0) -> Dictionary:
	if view_rect.has_point(world_pos):
		return {"visible": false, "pos": world_pos, "angle": 0.0}
	var center: Vector2 = view_rect.get_center()
	var dir: Vector2 = center.direction_to(world_pos)
	var half: Vector2 = (view_rect.size * 0.5) - Vector2(margin, margin)
	var sx: float = absf(half.x / dir.x) if absf(dir.x) > 0.0001 else INF
	var sy: float = absf(half.y / dir.y) if absf(dir.y) > 0.0001 else INF
	var edge: Vector2 = center + dir * minf(sx, sy)
	return {"visible": true, "pos": edge, "angle": dir.angle()}


func _draw_zones() -> void:
	var hc: bool = GameSettings.comfort.high_contrast_danger if GameSettings != null else false
	var line_w: float = 6.0 if hc else 3.0
	for zone in _zones.values():
		var kind: int = int(zone.get("kind", ShapeKind.GENERIC))
		var center: Vector2 = zone.get("origin", Vector2.ZERO)
		var radius: float = float(zone.get("radius", 0.0))
		var progress: float = clampf(float(zone.get("progress", 0.0)), 0.0, 1.0)
		if radius <= 0.0:
			continue
		if kind == ShapeKind.STRIKE:
			_draw_strike(center, radius, progress, line_w)
		elif kind == ShapeKind.PULL:
			_draw_pull(center, radius, float(zone.get("pnr_radius", 0.0)), line_w)
		else:
			_canvas.draw_arc(
				center, radius, 0.0, TAU, RING_SEGMENTS, FxPalette.OTHER_DANGER, line_w
			)


func _draw_strike(center: Vector2, radius: float, progress: float, line_w: float) -> void:
	var rim_col: Color = Color.WHITE if progress >= 0.8 else FxPalette.STRIKE_BLUE
	var fill_col := Color(
		FxPalette.STRIKE_DEEP.r,
		FxPalette.STRIKE_DEEP.g,
		FxPalette.STRIKE_DEEP.b,
		0.25 + 0.25 * progress
	)
	_canvas.draw_circle(center, radius * progress, fill_col)
	_canvas.draw_arc(center, radius, 0.0, TAU, RING_SEGMENTS, rim_col, line_w, true)
	_canvas.draw_arc(
		center,
		radius - 8.0,
		-PI * 0.5,
		-PI * 0.5 + TAU * progress,
		RING_SEGMENTS,
		rim_col,
		line_w * 0.65,
		true
	)
	for i in 8:
		var ang: float = TAU * float(i) / 8.0
		var dir := Vector2.from_angle(ang)
		var tip: Vector2 = center + dir * (radius + 14.0)
		_canvas.draw_line(center + dir * (radius + 2.0), tip, rim_col, line_w * 0.65)


func _draw_pull(center: Vector2, radius: float, pnr_radius: float, line_w: float) -> void:
	var dashes: int = 24
	for i in dashes:
		var a0: float = TAU * float(i) / float(dashes)
		var a1: float = a0 + (TAU / float(dashes)) * 0.55
		_canvas.draw_arc(center, radius, a0, a1, 4, FxPalette.PULL_LILAC, line_w, true)
	if pnr_radius > 0.0:
		_canvas.draw_arc(
			center, pnr_radius, 0.0, TAU, RING_SEGMENTS, FxPalette.PULL_LILAC, line_w * 1.1, true
		)
