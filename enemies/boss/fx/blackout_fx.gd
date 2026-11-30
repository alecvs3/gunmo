class_name BlackoutFx
extends CanvasLayer
## Layer 5 Blackout overlay (strictly below Layer 8 DangerOverlay so danger rings stay fully lit).
## Normal sight radius 200 px (350 px with reduced_darkness); muzzle flashes illuminate 320 px.

const LAYER_INDEX: int = 5
const SIGHT_NORMAL_PX: float = 200.0
const SIGHT_REDUCED_PX: float = 350.0
const MUZZLE_FLASH_PX: float = 320.0
const MUZZLE_FLASH_SECONDS: float = 0.25

var active: bool = false
var _flashes: Array[Dictionary] = []


func _init() -> void:
	layer = LAYER_INDEX


static func sight_radius(reduced_darkness: bool) -> float:
	return SIGHT_REDUCED_PX if reduced_darkness else SIGHT_NORMAL_PX


func add_muzzle_flash(world_pos: Vector2) -> void:
	_flashes.append({"pos": world_pos, "left": MUZZLE_FLASH_SECONDS, "radius": MUZZLE_FLASH_PX})


func active_flash_count() -> int:
	return _flashes.size()


func step_flashes(delta: float) -> void:
	if delta <= 0.0:
		return
	var kept: Array[Dictionary] = []
	for f in _flashes:
		var left: float = float(f["left"]) - delta
		if left > 0.0:
			f["left"] = left
			kept.append(f)
	_flashes = kept
