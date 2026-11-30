class_name PathCamera
extends RefCounted
## Pure 2D pan/zoom camera for the radial Path constellation: smooth exponential damping,
## cursor-anchored zoom, soft bounds clamping, and 3-tier zoom LOD crossfades.

const ZOOM_MIN: float = 0.38
const ZOOM_MAX: float = 1.85
const ZOOM_STEP: float = 1.15
const SMOOTH_SPEED: float = 16.0
const PAN_SPEED: float = 640.0

var position: Vector2 = Vector2.ZERO
var target_position: Vector2 = Vector2.ZERO
var zoom: float = 1.0
var target_zoom: float = 1.0
var bounds: Rect2 = Rect2(Vector2(-300, -300), Vector2(600, 600))


func world_to_screen(world: Vector2, view_size: Vector2) -> Vector2:
	return (world - position) * zoom + view_size * 0.5


func screen_to_world(screen: Vector2, view_size: Vector2) -> Vector2:
	return (screen - view_size * 0.5) / maxf(zoom, 0.05) + position


func set_bounds(content_bounds: Rect2) -> void:
	bounds = content_bounds.grow(140.0)


func fit_bounds(content_bounds: Rect2, view_size: Vector2, instant: bool = false) -> void:
	set_bounds(content_bounds)
	var center: Vector2 = content_bounds.get_center()
	var span: Vector2 = content_bounds.size.max(Vector2(240.0, 240.0)) + Vector2(180.0, 180.0)
	var fit_zoom: float = 1.0
	if view_size.x > 1.0 and view_size.y > 1.0:
		fit_zoom = minf(view_size.x / span.x, view_size.y / span.y)
	target_zoom = clampf(fit_zoom, ZOOM_MIN, 1.15)
	target_position = center
	if instant:
		zoom = target_zoom
		position = target_position


func focus_world(world_point: Vector2, desired_zoom: float = -1.0) -> void:
	target_position = _clamped(world_point)
	if desired_zoom > 0.0:
		target_zoom = clampf(desired_zoom, ZOOM_MIN, ZOOM_MAX)


func pan_by_screen(delta_screen: Vector2) -> void:
	var world_delta: Vector2 = delta_screen / maxf(zoom, 0.05)
	target_position = _clamped(target_position - world_delta)
	position = target_position


func zoom_at(factor: float, cursor_screen: Vector2, view_size: Vector2) -> void:
	var before: Vector2 = (
		(cursor_screen - view_size * 0.5) / maxf(target_zoom, 0.05) + target_position
	)
	target_zoom = clampf(target_zoom * factor, ZOOM_MIN, ZOOM_MAX)
	var after: Vector2 = before - (cursor_screen - view_size * 0.5) / maxf(target_zoom, 0.05)
	target_position = _clamped(after)


## Advances smooth pan/zoom interpolation; returns true when still moving.
func step(delta: float, pan_dir: Vector2 = Vector2.ZERO) -> bool:
	if pan_dir != Vector2.ZERO:
		target_position = _clamped(
			target_position + pan_dir * (PAN_SPEED / maxf(zoom, 0.25)) * delta
		)
	var t: float = 1.0 - exp(-SMOOTH_SPEED * delta)
	position = position.lerp(target_position, t)
	zoom = lerpf(zoom, target_zoom, t)
	if position.distance_squared_to(target_position) < 0.04:
		position = target_position
	if absf(zoom - target_zoom) < 0.0005:
		zoom = target_zoom
	return position != target_position or zoom != target_zoom


## Smooth crossfade alpha for Major/Notable/Capstone node labels.
func notable_label_alpha() -> float:
	return clampf((zoom - 0.52) / 0.22, 0.0, 1.0)


## Smooth crossfade alpha for Minor node labels.
func minor_label_alpha() -> float:
	return clampf((zoom - 0.92) / 0.22, 0.0, 1.0)


func _clamped(point: Vector2) -> Vector2:
	return Vector2(
		clampf(point.x, bounds.position.x, bounds.end.x),
		clampf(point.y, bounds.position.y, bounds.end.y)
	)
