class_name PathVfx
extends RefCounted
## Lightweight procedural additive VFX pool drawn onto PathBoard's GlowCanvas:
## unlock shockwave rings, radial spark motes, conduit energy surges, and hold-to-take ring.

const SHOCKWAVE_SECONDS: float = 0.55
const SURGE_SECONDS: float = 0.35
const SPARK_COUNT: int = 12

## Each wave: {"pos": Vector2, "age": float, "max_r": float, "color": Color}
var _waves: Array[Dictionary] = []
## Each surge: {"from": Vector2, "to": Vector2, "age": float, "color": Color}
var _surges: Array[Dictionary] = []
## Each spark: {"pos": Vector2, "vel": Vector2, "age": float, "life": float, "color": Color}
var _sparks: Array[Dictionary] = []


func spawn_unlock(
	world_pos: Vector2, base_radius: float, from_points: PackedVector2Array, color: Color
) -> void:
	_waves.append({"pos": world_pos, "age": 0.0, "max_r": base_radius * 3.4, "color": color})
	for origin in from_points:
		_surges.append({"from": origin, "to": world_pos, "age": 0.0, "color": color})
	for i in SPARK_COUNT:
		var angle: float = TAU * float(i) / float(SPARK_COUNT) + 0.17
		var speed: float = 70.0 + float((i * 37) % 60)
		(
			_sparks
			. append(
				{
					"pos": world_pos,
					"vel": Vector2.from_angle(angle) * speed,
					"age": 0.0,
					"life": 0.45 + float(i % 3) * 0.08,
					"color": color,
				}
			)
		)


func has_active() -> bool:
	return not _waves.is_empty() or not _surges.is_empty() or not _sparks.is_empty()


func step(delta: float) -> void:
	var next_waves: Array[Dictionary] = []
	for w in _waves:
		w["age"] = float(w["age"]) + delta
		if float(w["age"]) < SHOCKWAVE_SECONDS:
			next_waves.append(w)
	_waves = next_waves

	var next_surges: Array[Dictionary] = []
	for s in _surges:
		s["age"] = float(s["age"]) + delta
		if float(s["age"]) < SURGE_SECONDS:
			next_surges.append(s)
	_surges = next_surges

	var next_sparks: Array[Dictionary] = []
	for sp in _sparks:
		var age: float = float(sp["age"]) + delta
		if age < float(sp["life"]):
			sp["age"] = age
			sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
			sp["vel"] = (sp["vel"] as Vector2) * exp(-3.5 * delta)
			next_sparks.append(sp)
	_sparks = next_sparks


func draw_glow(
	canvas: Control,
	camera: PathCamera,
	view_size: Vector2,
	hold_pos: Vector2,
	hold_r: float,
	hold_frac: float
) -> void:
	var glow_tex: Texture2D = PathPalette.glow_texture()
	for w in _waves:
		var t: float = clampf(float(w["age"]) / SHOCKWAVE_SECONDS, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 3.0)
		var sc: Vector2 = camera.world_to_screen(w["pos"], view_size)
		var rad: float = lerpf(8.0, float(w["max_r"]), eased) * camera.zoom
		var col := Color(w["color"] as Color, (1.0 - t) * 0.85)
		canvas.draw_arc(sc, rad, 0.0, TAU, 48, col, maxf(2.5 * (1.0 - t), 1.0), true)
	for s in _surges:
		var t: float = clampf(float(s["age"]) / SURGE_SECONDS, 0.0, 1.0)
		var a: Vector2 = camera.world_to_screen(s["from"], view_size)
		var b: Vector2 = camera.world_to_screen(s["to"], view_size)
		var head: Vector2 = a.lerp(b, t)
		var tail: Vector2 = a.lerp(b, maxf(t - 0.25, 0.0))
		canvas.draw_line(tail, head, Color(PathPalette.GOLD_HOT, 0.95), 4.0 * camera.zoom, true)
		var sz := Vector2.ONE * 22.0 * camera.zoom
		canvas.draw_texture_rect(glow_tex, Rect2(head - sz * 0.5, sz), false, PathPalette.GOLD_BODY)
	for sp in _sparks:
		var t: float = clampf(float(sp["age"]) / float(sp["life"]), 0.0, 1.0)
		var sc: Vector2 = camera.world_to_screen(sp["pos"], view_size)
		var sz := Vector2.ONE * lerpf(12.0, 3.0, t) * camera.zoom
		canvas.draw_texture_rect(
			glow_tex, Rect2(sc - sz * 0.5, sz), false, Color(sp["color"] as Color, 1.0 - t)
		)
	if hold_frac > 0.0:
		var sc: Vector2 = camera.world_to_screen(hold_pos, view_size)
		var rad: float = (hold_r + 7.0) * camera.zoom
		canvas.draw_arc(
			sc, rad, -PI * 0.5, -PI * 0.5 + TAU * hold_frac, 40, PathPalette.GOLD_HOT, 4.0, true
		)
