class_name PetLook
extends RefCounted
## Procedural 5-tier evolving pet graphics shared by PetFollower (world) and PetPortrait (UI).
## Every tier visibly transforms the pet: T1 base silhouette, T2 2.5D orbiting satellites,
## T3 structural evolution wings/gear, T4 counter-rotating sigil ring, T5 Apex constellation.

const OUTLINE := Color(0.05, 0.05, 0.08, 0.92)
const PIP := Color(1.0, 0.85, 0.35, 1.0)
const PIP_EMPTY := Color(1.0, 1.0, 1.0, 0.18)
const GOLD := Color(1.0, 0.84, 0.25, 1.0)
const GOLD_BRIGHT := Color(1.0, 0.96, 0.65, 1.0)


static func effective_radius(r: float, tier: int) -> float:
	if tier >= 5:
		return r * 1.22
	if tier >= 3:
		return r * 1.12
	return r


static func draw(
	canvas: CanvasItem,
	pet: PetData,
	tier: int,
	at: Vector2,
	r: float,
	time: float,
	show_pips: bool = true
) -> void:
	var er: float = effective_radius(r, tier)
	var bob := Vector2(0.0, sin(time * 3.0) * er * 0.08)
	var centre: Vector2 = at + bob
	_draw_aura(canvas, pet, tier, centre, er, time)
	if tier >= 4:
		_draw_sigil_ring(canvas, pet, centre, er, time)
	if tier >= 2:
		_draw_satellites(canvas, pet, tier, centre, er, time, false)
	if tier >= 3:
		_draw_evolution_wings(canvas, pet, centre, er, time)
	_draw_body(canvas, pet, tier, centre, er, time)
	_draw_eyes(canvas, pet, centre, er, time)
	_draw_signature_mark(canvas, pet, tier, centre, er, time)
	if tier >= 2:
		_draw_satellites(canvas, pet, tier, centre, er, time, true)
	if show_pips:
		_draw_pips(canvas, at + Vector2(0.0, er * 1.6), r, tier)


## Pass 2 (additive BLEND_MODE_ADD): soft radial glow + Apex halo.
static func draw_glow(
	canvas: CanvasItem, pet: PetData, tier: int, at: Vector2, r: float, time: float
) -> void:
	var tex: Texture2D = PathPalette.glow_texture()
	var er: float = effective_radius(r, tier)
	var bob := Vector2(0.0, sin(time * 3.0) * er * 0.08)
	var centre: Vector2 = at + bob
	var pulse: float = 0.75 + 0.25 * sin(time * 3.4)
	var size: float = er * (3.2 + 0.45 * tier) * pulse
	var alpha: float = (0.14 + 0.04 * tier) * pulse
	canvas.draw_texture_rect(
		tex,
		Rect2(centre - Vector2.ONE * size * 0.5, Vector2.ONE * size),
		false,
		Color(pet.color, alpha)
	)
	if tier >= 5:
		var halo_r: float = er * (1.75 + 0.1 * sin(time * 4.5))
		canvas.draw_arc(centre, halo_r, 0.0, TAU, 36, Color(GOLD_BRIGHT, 0.45 * pulse), 2.2)


static func _draw_aura(
	canvas: CanvasItem, pet: PetData, tier: int, centre: Vector2, r: float, time: float
) -> void:
	var pulse: float = 0.5 + 0.5 * sin(time * 2.4)
	var scale: float = 1.42 + 0.08 * tier + 0.1 * pulse
	canvas.draw_circle(centre, r * scale, Color(pet.color, 0.09 + 0.05 * pulse))
	if pet.kind == PetData.Kind.HEALER:
		var halo_w: float = 2.0 + 0.4 * tier
		canvas.draw_arc(
			centre + Vector2(0.0, -r * 1.25), r * 0.55, PI, TAU, 18, Color(1.0, 1.0, 0.7), halo_w
		)


static func _draw_body(
	canvas: CanvasItem, pet: PetData, tier: int, centre: Vector2, r: float, time: float
) -> void:
	var rim: Color = GOLD_BRIGHT if tier >= 5 else OUTLINE
	canvas.draw_circle(centre, r * 1.1, OUTLINE)
	if tier >= 5:
		var shimmer: float = 0.65 + 0.35 * sin(time * 5.0)
		canvas.draw_arc(centre, r * 1.06, 0.0, TAU, 28, Color(rim, shimmer), 2.0)
	if pet.kind == PetData.Kind.LEVIATHAN:
		var hex := PackedVector2Array()
		for i in 6:
			var a: float = i * TAU / 6.0 - PI * 0.5
			hex.append(centre + Vector2.from_angle(a) * r * 1.05)
		canvas.draw_colored_polygon(hex, pet.color.darkened(0.25))
		canvas.draw_polyline(hex + PackedVector2Array([hex[0]]), pet.color.lightened(0.25), 2.0)
		canvas.draw_circle(centre, r * 0.48, Color(1.0, 0.35, 0.48, 0.85))
	else:
		canvas.draw_circle(centre, r, pet.color)
		canvas.draw_circle(
			centre + Vector2(-r * 0.28, -r * 0.34), r * 0.36, Color(1.0, 1.0, 1.0, 0.22)
		)
	if tier >= 3:
		canvas.draw_circle(centre + Vector2(0.0, r * 0.25), r * 0.24, Color(1.0, 1.0, 1.0, 0.3))


static func _draw_evolution_wings(
	canvas: CanvasItem, pet: PetData, centre: Vector2, r: float, time: float
) -> void:
	var flap: float = sin(time * 4.0) * 0.14
	for side in [-1.0, 1.0]:
		var base: Vector2 = centre + Vector2(side * r * 0.95, 0.0)
		var tip: Vector2 = centre + Vector2(side * r * 1.75, -r * (0.55 + flap))
		var low: Vector2 = centre + Vector2(side * r * 1.4, r * 0.45)
		var wing := PackedVector2Array([base, tip, low])
		var col: Color = pet.color.lightened(0.2)
		if pet.kind == PetData.Kind.BANKER:
			col = GOLD
		elif pet.kind == PetData.Kind.SOLDIER:
			col = Color(0.45, 0.52, 0.38)
		canvas.draw_colored_polygon(wing, Color(col, 0.85))
		canvas.draw_polyline(wing + PackedVector2Array([base]), OUTLINE, 1.5)


static func _draw_sigil_ring(
	canvas: CanvasItem, pet: PetData, centre: Vector2, r: float, time: float
) -> void:
	var ring_r: float = r * 1.48
	var segments: int = 6
	var rot: float = time * 1.1
	var col := Color(pet.color.lightened(0.35), 0.55)
	for i in segments:
		var a0: float = rot + i * TAU / segments
		canvas.draw_arc(centre, ring_r, a0, a0 + TAU / (segments * 2.1), 8, col, 1.8)


static func _draw_satellites(
	canvas: CanvasItem,
	pet: PetData,
	tier: int,
	centre: Vector2,
	r: float,
	time: float,
	front_pass: bool
) -> void:
	var count: int = 1 if tier == 2 else (2 if tier == 3 else (3 if tier == 4 else 5))
	var orbit_x: float = r * (1.55 + 0.08 * tier)
	var orbit_y: float = r * 0.52
	for i in count:
		var angle: float = time * 2.2 + i * TAU / count
		var is_front: bool = sin(angle) >= 0.0
		if is_front != front_pass:
			continue
		var pos: Vector2 = centre + Vector2(cos(angle) * orbit_x, sin(angle) * orbit_y)
		var sr: float = r * (0.22 if is_front else 0.16)
		if pet.kind == PetData.Kind.BANKER:
			var spin_w: float = maxf(absf(cos(time * 5.0 + i)), 0.25)
			canvas.draw_set_transform(pos, 0.0, Vector2(spin_w, 1.0))
			canvas.draw_circle(Vector2.ZERO, sr * 1.25, OUTLINE)
			canvas.draw_circle(Vector2.ZERO, sr, GOLD)
			canvas.draw_circle(Vector2(-sr * 0.2, -sr * 0.2), sr * 0.35, GOLD_BRIGHT)
			canvas.draw_set_transform(Vector2.ZERO)
		else:
			canvas.draw_circle(pos, sr * 1.2, OUTLINE)
			canvas.draw_circle(pos, sr, pet.color.lightened(0.35))


static func _draw_eyes(
	canvas: CanvasItem, pet: PetData, centre: Vector2, r: float, time: float
) -> void:
	var blink: float = 0.15 if fmod(time, 3.7) < 0.12 else 1.0
	for side in [-1.0, 1.0]:
		var eye: Vector2 = centre + Vector2(side * r * 0.34, -r * 0.08)
		canvas.draw_set_transform(eye, 0.0, Vector2(1.0, blink))
		var sclera: Color = (
			Color(1.0, 0.9, 0.3) if pet.kind == PetData.Kind.LEVIATHAN else Color.WHITE
		)
		canvas.draw_circle(Vector2.ZERO, r * 0.2, sclera)
		canvas.draw_circle(Vector2(r * 0.04, r * 0.03), r * 0.1, OUTLINE)
		canvas.draw_set_transform(Vector2.ZERO)


static func _draw_signature_mark(
	canvas: CanvasItem, pet: PetData, tier: int, centre: Vector2, r: float, time: float
) -> void:
	match pet.kind:
		PetData.Kind.HEALER:
			_draw_cross(canvas, centre + Vector2(0.0, r * 0.45), r * 0.34)
		PetData.Kind.WIZARD:
			_draw_hat(canvas, centre, r, time)
		PetData.Kind.SOLDIER:
			_draw_helmet(canvas, centre, r)
		PetData.Kind.BANKER:
			_draw_banker_hat(canvas, centre, r, tier)
		PetData.Kind.LEVIATHAN:
			_draw_leviathan_horns(canvas, centre, r, tier)


static func _draw_cross(canvas: CanvasItem, centre: Vector2, size: float) -> void:
	var thick: float = size * 0.36
	canvas.draw_rect(Rect2(centre - Vector2(size, thick) * 0.5, Vector2(size, thick)), Color.WHITE)
	canvas.draw_rect(Rect2(centre - Vector2(thick, size) * 0.5, Vector2(thick, size)), Color.WHITE)


static func _draw_hat(canvas: CanvasItem, centre: Vector2, r: float, time: float) -> void:
	var brim: float = centre.y - r * 0.62
	var tip := Vector2(centre.x + r * 0.35, centre.y - r * 1.85)
	var hat := PackedVector2Array(
		[Vector2(centre.x - r * 0.9, brim), Vector2(centre.x + r * 0.9, brim), tip]
	)
	canvas.draw_colored_polygon(hat, Color(0.32, 0.22, 0.72))
	canvas.draw_polyline(hat + PackedVector2Array([hat[0]]), OUTLINE, 2.0)
	var star := Vector2(centre.x + r * 0.05, centre.y - r * 1.05)
	var twinkle: float = 0.7 + 0.3 * sin(time * 5.0)
	canvas.draw_circle(star, r * 0.14 * twinkle, GOLD_BRIGHT)


static func _draw_helmet(canvas: CanvasItem, centre: Vector2, r: float) -> void:
	canvas.draw_arc(centre, r * 0.98, PI + 0.15, TAU - 0.15, 20, Color(0.3, 0.38, 0.22), r * 0.42)
	var visor := Rect2(centre + Vector2(-r * 0.7, -r * 0.3), Vector2(r * 1.4, r * 0.18))
	canvas.draw_rect(visor, OUTLINE)


static func _draw_banker_hat(canvas: CanvasItem, centre: Vector2, r: float, tier: int) -> void:
	var brim := Rect2(centre + Vector2(-r * 0.85, -r * 0.88), Vector2(r * 1.7, r * 0.2))
	var crown := Rect2(centre + Vector2(-r * 0.55, -r * 1.65), Vector2(r * 1.1, r * 0.8))
	canvas.draw_rect(crown, Color(0.14, 0.16, 0.22))
	canvas.draw_rect(
		Rect2(crown.position + Vector2(0.0, r * 0.58), Vector2(crown.size.x, r * 0.18)), GOLD
	)
	canvas.draw_rect(brim, Color(0.14, 0.16, 0.22))
	canvas.draw_rect(crown, OUTLINE, false, 1.5)
	if tier >= 2:
		canvas.draw_arc(
			centre + Vector2(r * 0.34, -r * 0.08), r * 0.26, 0.0, TAU, 16, GOLD_BRIGHT, 1.6
		)


static func _draw_leviathan_horns(canvas: CanvasItem, centre: Vector2, r: float, tier: int) -> void:
	var reach: float = 1.45 if tier >= 3 else 1.2
	for side in [-1.0, 1.0]:
		var horn := PackedVector2Array(
			[
				centre + Vector2(side * r * 0.45, -r * 0.65),
				centre + Vector2(side * r * reach, -r * 1.55),
				centre + Vector2(side * r * 0.85, -r * 0.4),
			]
		)
		canvas.draw_colored_polygon(horn, Color(0.18, 0.08, 0.14))
		canvas.draw_polyline(horn + PackedVector2Array([horn[0]]), Color(1.0, 0.35, 0.48), 1.6)


static func _draw_pips(canvas: CanvasItem, centre: Vector2, r: float, tier: int) -> void:
	var gap: float = r * 0.42
	for i in PetData.TIERS:
		var at: Vector2 = centre + Vector2((i - 2) * gap, 0.0)
		canvas.draw_circle(at, r * 0.13, PIP if i < tier else PIP_EMPTY)
