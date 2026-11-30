class_name PetPortrait
extends Control
## A pet's picture in the Pets menu and HUD dock: PetLook drawn to fit, gently animated,
## with hover-tier preview support and an elastic evolution pop tween.

var pet: PetData = null:
	set(value):
		pet = value
		queue_redraw()
var tier: int = 0:
	set(value):
		tier = value
		queue_redraw()
var preview_tier: int = -1:
	set(value):
		preview_tier = value
		queue_redraw()
var show_pips: bool = true

var _time: float = 0.0


func pop() -> void:
	pivot_offset = size * 0.5
	scale = Vector2(1.24, 1.24)
	create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).tween_property(
		self, "scale", Vector2.ONE, 0.45
	)


func _process(delta: float) -> void:
	if is_visible_in_tree() and pet != null:
		_time += delta
		queue_redraw()


func _draw() -> void:
	if pet == null:
		return
	var shown_tier: int = preview_tier if preview_tier >= 0 else tier
	var r: float = minf(size.x, size.y) * 0.22
	var at: Vector2 = size * 0.5 - Vector2(0.0, r * 0.2 if show_pips else 0.0)
	PetLook.draw(self, pet, shown_tier, at, r, _time, show_pips)
