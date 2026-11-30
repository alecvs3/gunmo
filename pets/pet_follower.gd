class_name PetFollower
extends Node2D
## Every peer: draws its owner player's pet floating behind them (2-pass PetLook + additive glow),
## tapered Tier 3+ motion ribbon, local evolution fanfare burst, and co-op readability opacity.

const OFFSET := Vector2(-30.0, -30.0)
const FOLLOW_RATE: float = 6.0
const RADIUS: float = 11.0
const TRAIL_POINTS: int = 7
const EVOLVE_SECONDS: float = 0.75

var _owner: Player
var _time: float = 0.0
var _pet: PetData = null
var _tier: int = -1
var _last_tier: int = 0
var _evolve_age: float = -1.0
var _trail: PackedVector2Array = PackedVector2Array()
var _glow: _GlowPass


class _GlowPass:
	extends Node2D

	var follower: PetFollower

	func _draw() -> void:
		if follower != null and follower._pet != null:
			PetLook.draw_glow(
				self,
				follower._pet,
				follower._tier,
				Vector2.ZERO,
				PetFollower.RADIUS,
				follower._time
			)


func _ready() -> void:
	_owner = get_parent() as Player
	top_level = true
	_glow = _GlowPass.new()
	_glow.follower = self
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	add_child(_glow)
	if _owner != null:
		global_position = _owner.global_position + OFFSET
		_apply_coop_layer()


func _process(delta: float) -> void:
	if _owner == null:
		return
	var loadout: PlayerLoadout = _owner.get_loadout()
	_pet = loadout.pet()
	_tier = loadout.pet_tier
	visible = _pet != null and _owner.visible
	if not visible:
		_trail.clear()
		_last_tier = _tier
		return
	_apply_coop_layer()
	if _tier > _last_tier and _last_tier > 0:
		_evolve_age = 0.0
	_last_tier = _tier
	if _evolve_age >= 0.0:
		_evolve_age += delta
		if _evolve_age >= EVOLVE_SECONDS:
			_evolve_age = -1.0
	_time += delta
	var goal: Vector2 = _owner.global_position + OFFSET
	global_position = global_position.lerp(goal, 1.0 - exp(-FOLLOW_RATE * delta))
	_update_trail()
	queue_redraw()
	_glow.queue_redraw()


func _apply_coop_layer() -> void:
	var local: bool = _owner.peer_id == multiplayer.get_unique_id()
	z_index = 5 if local else 3
	modulate.a = 1.0 if local else 0.68


func _update_trail() -> void:
	if _tier < 3:
		_trail.clear()
		return
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(global_position) > 5.0:
		_trail.append(global_position)
		if _trail.size() > TRAIL_POINTS:
			_trail.remove_at(0)


func _draw() -> void:
	if _pet == null:
		return
	_draw_trail()
	PetLook.draw(self, _pet, _tier, Vector2.ZERO, RADIUS, _time)
	if _evolve_age >= 0.0:
		var t: float = _evolve_age / EVOLVE_SECONDS
		var ring_r: float = RADIUS * (1.2 + 3.2 * t)
		draw_arc(
			Vector2.ZERO, ring_r, 0.0, TAU, 32, Color(PetLook.GOLD_BRIGHT, 1.0 - t), 3.0 * (1.0 - t)
		)


func _draw_trail() -> void:
	if _trail.size() < 2:
		return
	for i in _trail.size() - 1:
		var frac: float = float(i + 1) / float(_trail.size())
		var p0: Vector2 = to_local(_trail[i])
		var p1: Vector2 = to_local(_trail[i + 1])
		draw_line(p0, p1, Color(_pet.color, 0.28 * frac), RADIUS * 0.55 * frac)
