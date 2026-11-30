class_name ScreenFxLayer
extends CanvasLayer
## Layer 5 full-screen boss effect overlay — strictly beneath Layer 8 DangerOverlay and Layer 20
## HUD/menus so danger outlines, reticle, tags, and HUD are never obscured.

const LAYER_INDEX: int = 5

var state := ScreenFx.new()
var _rect: ColorRect


func _init() -> void:
	layer = LAYER_INDEX


func _ready() -> void:
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color(0, 0, 0, 0)
	add_child(_rect)


func _process(delta: float) -> void:
	state.step(delta)
	if _rect == null:
		return
	var strength: float = GameSettings.comfort.screen_effects if GameSettings != null else 1.0
	var w: Dictionary[int, float] = state.weights(strength)
	var tint := Color(0, 0, 0, 0)
	if w.has(ScreenFx.Kind.DREAD):
		tint = Color(0.55, 0.06, 0.08, 0.28 * w[ScreenFx.Kind.DREAD])
	elif w.has(ScreenFx.Kind.PULL_SMEAR):
		tint = Color(0.28, 0.16, 0.45, 0.24 * w[ScreenFx.Kind.PULL_SMEAR])
	elif w.has(ScreenFx.Kind.STATIC):
		tint = Color(0.36, 0.80, 1.0, 0.16 * w[ScreenFx.Kind.STATIC])
	_rect.color = tint
