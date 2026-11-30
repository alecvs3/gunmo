class_name PetEffects
extends Node2D
## Every peer: draws what pets do as announced by the host (heals, arcs, runes, hexes, airstrikes,
## Banker coin bursts / vault shockwaves / dividend rings, Leviathan void lances / supernovas,
## and Warden sanctuary domes). Caps active entries for co-op visual clarity.

enum Kind {
	HEAL,
	ARC,
	RUNE,
	HEX,
	STRIKE_WARNING,
	STRIKE,
	TEMPEST_WARNING,
	RALLY,
	TRACER,
	COIN_BURST,
	DIVIDEND_RING,
	VAULT_BURST,
	VOID_LANCE,
	SUPERNOVA,
	SANCTUARY,
}

const TOPIC: int = 4
const MAX_POINTS: int = 16
const MAX_ACTIVE: int = 48
const COLORS: Dictionary = {
	Kind.HEAL: Color(0.45, 1.0, 0.6),
	Kind.ARC: Color(0.55, 0.78, 1.0),
	Kind.RUNE: Color(0.6, 0.85, 1.0),
	Kind.HEX: Color(0.82, 0.42, 1.0),
	Kind.STRIKE_WARNING: Color(1.0, 0.45, 0.2),
	Kind.STRIKE: Color(1.0, 0.85, 0.4),
	Kind.TEMPEST_WARNING: Color(0.55, 0.78, 1.0),
	Kind.RALLY: Color(1.0, 0.7, 0.35),
	Kind.TRACER: Color(1.0, 0.9, 0.55),
	Kind.COIN_BURST: Color(1.0, 0.86, 0.28),
	Kind.DIVIDEND_RING: Color(1.0, 0.82, 0.32),
	Kind.VAULT_BURST: Color(1.0, 0.9, 0.38),
	Kind.VOID_LANCE: Color(0.98, 0.28, 0.48),
	Kind.SUPERNOVA: Color(1.0, 0.35, 0.32),
	Kind.SANCTUARY: Color(0.38, 1.0, 0.72),
}


class Shown:
	var kind: int
	var points: PackedVector2Array
	var radius: float
	var seconds: float
	var age: float = 0.0


var _shown: Array[Shown] = []
var _rng := RandomNumberGenerator.new()


static func broadcast(
	kind: int, points: PackedVector2Array, radius: float = 0.0, seconds: float = 0.5
) -> void:
	EventBus.pet_effect_shown.emit(kind, points, radius, seconds)
	var buffer := StreamPeerBuffer.new()
	buffer.put_u8(kind)
	buffer.put_float(radius)
	buffer.put_float(seconds)
	var count: int = mini(points.size(), MAX_POINTS)
	buffer.put_u8(count)
	for i in count:
		NetCodec.put_vector2(buffer, points[i])
	for peer_id in NetworkManager.multiplayer.get_peers():
		NetworkManager.channel.send_event(peer_id, TOPIC, buffer.data_array)


static func decode(data: PackedByteArray) -> Array:
	if data.size() < 10:
		return []
	var buffer: StreamPeerBuffer = NetCodec.buffer_from(data)
	var kind: int = buffer.get_u8()
	var radius: float = buffer.get_float()
	var seconds: float = buffer.get_float()
	var count: int = buffer.get_u8()
	if kind >= Kind.size() or count > MAX_POINTS or data.size() != 10 + count * 8:
		return []
	var points := PackedVector2Array()
	for i in count:
		points.append(NetCodec.get_vector2(buffer))
	if not is_finite(radius) or not is_finite(seconds):
		return []
	return [kind, points, clampf(radius, 0.0, 2000.0), clampf(seconds, 0.05, 5.0)]


func _ready() -> void:
	z_index = 6
	EventBus.pet_effect_shown.connect(_add)
	if not multiplayer.is_server():
		NetworkManager.channel.event_received.connect(_on_event_received)


func _on_event_received(topic: int, data: PackedByteArray) -> void:
	if topic != TOPIC:
		return
	var effect: Array = decode(data)
	if not effect.is_empty():
		EventBus.pet_effect_shown.emit(effect[0], effect[1], effect[2], effect[3])


func _add(kind: int, points: PackedVector2Array, radius: float, seconds: float) -> void:
	var shown := Shown.new()
	shown.kind = kind
	shown.points = points
	shown.radius = radius
	shown.seconds = seconds
	_shown.append(shown)
	if _shown.size() > MAX_ACTIVE:
		_shown.remove_at(0)


func _process(delta: float) -> void:
	for shown in _shown:
		shown.age += delta
	_shown = _shown.filter(func(shown: Shown) -> bool: return shown.age < shown.seconds)
	queue_redraw()


func _draw() -> void:
	var boss_active: bool = not get_tree().get_nodes_in_group(Groups.BOSSES).is_empty()
	for shown in _shown:
		var progress: float = clampf(shown.age / shown.seconds, 0.0, 1.0)
		var fade: float = 1.0 - progress
		var base_color: Color = COLORS.get(shown.kind, Color.WHITE)
		if boss_active:
			base_color = FxPalette.boss_pet_tint(shown.kind, base_color)
		var color := Color(base_color, fade)
		match shown.kind:
			Kind.HEAL:
				_draw_heal(shown, color)
			Kind.ARC:
				_draw_arc_chain(shown, color)
			Kind.STRIKE_WARNING, Kind.STRIKE, Kind.TRACER:
				_draw_strike(shown, color, progress)
			Kind.VOID_LANCE:
				_draw_void_lance(shown, color)
			Kind.COIN_BURST:
				_draw_coin_burst(shown, color, progress)
			Kind.VAULT_BURST, Kind.SUPERNOVA:
				_draw_shockwave(shown, color, progress)
			_:
				_draw_ring(shown, color, progress)


func _draw_heal(shown: Shown, color: Color) -> void:
	var at: Vector2 = shown.points[0] + Vector2(0.0, -30.0 * shown.age / shown.seconds)
	draw_arc(shown.points[0], 26.0 + 14.0 * shown.age, 0.0, TAU, 32, color, 3.0)
	draw_rect(Rect2(at - Vector2(9.0, 3.0), Vector2(18.0, 6.0)), color)
	draw_rect(Rect2(at - Vector2(3.0, 9.0), Vector2(6.0, 18.0)), color)


func _draw_arc_chain(shown: Shown, color: Color) -> void:
	for i in shown.points.size() - 1:
		var from: Vector2 = shown.points[i]
		var to: Vector2 = shown.points[i + 1]
		var line := PackedVector2Array([from])
		var side: Vector2 = (to - from).orthogonal().normalized()
		for step in range(1, 6):
			var jitter: float = _rng.randf_range(-10.0, 10.0)
			line.append(from.lerp(to, step / 6.0) + side * jitter)
		line.append(to)
		draw_polyline(line, Color(color, color.a * 0.35), 8.0)
		draw_polyline(line, color, 3.5)
		draw_polyline(line, Color(1.0, 1.0, 1.0, color.a), 1.4)


func _draw_strike(shown: Shown, color: Color, progress: float) -> void:
	var width: float = maxf(shown.radius, 2.0)
	if shown.kind == Kind.STRIKE_WARNING:
		var pulse: float = 0.25 + 0.25 * sin(shown.age * 20.0)
		draw_line(shown.points[0], shown.points[1], Color(color, pulse), width)
		draw_line(shown.points[0], shown.points[1], Color(color, 0.65), width * progress)
	else:
		draw_line(shown.points[0], shown.points[1], color, width * 1.4)
		draw_line(shown.points[0], shown.points[1], Color(1.0, 1.0, 1.0, color.a), width * 0.45)


func _draw_void_lance(shown: Shown, color: Color) -> void:
	if shown.points.size() < 2:
		return
	var w: float = maxf(shown.radius, 3.0)
	draw_line(shown.points[0], shown.points[1], Color(color, color.a * 0.35), w * 2.8)
	draw_line(shown.points[0], shown.points[1], color, w * 1.2)
	draw_line(shown.points[0], shown.points[1], Color(1.0, 0.92, 0.96, color.a), w * 0.45)


func _draw_coin_burst(shown: Shown, color: Color, progress: float) -> void:
	for at in shown.points:
		var r: float = maxf(shown.radius, 22.0) * (0.4 + 0.9 * progress)
		draw_arc(at, r, 0.0, TAU, 24, color, 2.0)
		for i in 8:
			var a: float = i * TAU / 8.0 + progress * 2.0
			var p: Vector2 = at + Vector2.from_angle(a) * r
			draw_circle(p, 3.2 * (1.0 - progress * 0.5), color)


func _draw_shockwave(shown: Shown, color: Color, progress: float) -> void:
	for at in shown.points:
		var max_r: float = maxf(shown.radius, 48.0)
		var r: float = max_r * ease(progress, 0.4)
		draw_circle(at, r, Color(color, color.a * 0.14))
		draw_arc(at, r, 0.0, TAU, 44, color, 4.0 * (1.0 - progress * 0.5))
		draw_arc(at, r * 0.72, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, color.a * 0.6), 2.0)


func _draw_ring(shown: Shown, color: Color, progress: float) -> void:
	for at in shown.points:
		var r: float = maxf(shown.radius, 20.0)
		draw_circle(at, r, Color(color, color.a * 0.12))
		draw_arc(at, r, 0.0, TAU, 40, color, 2.2)
		if shown.kind == Kind.TEMPEST_WARNING:
			draw_circle(at, r * progress, Color(color, 0.25))
