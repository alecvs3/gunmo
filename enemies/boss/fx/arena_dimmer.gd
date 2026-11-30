class_name ArenaDimmer
extends Node
## Smoothly dims arena floor nodes during boss fights without darkening players, bullets, or HUD.

const FADE_SPEED: float = 3.0

var floor_nodes: Array[CanvasItem] = []
var active: bool = false
var target_dim: float = 0.42
var _current: Color = Color.WHITE


func set_boss_active(on: bool, dim_level: float = 0.42) -> void:
	active = on
	target_dim = dim_level


func _process(delta: float) -> void:
	if floor_nodes.is_empty():
		return
	var reduced: bool = GameSettings.comfort.reduced_darkness if GameSettings != null else false
	var goal: Color = FxPalette.floor_dim_color(target_dim, reduced) if active else Color.WHITE
	_current = _current.lerp(goal, clampf(delta * FADE_SPEED, 0.0, 1.0))
	for node in floor_nodes:
		if is_instance_valid(node):
			node.modulate = _current
