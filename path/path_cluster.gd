class_name PathCluster
extends Resource
## Metadata for one archetype spoke / cluster on the radial Path constellation.

@export var id: StringName = &""
@export var display_name: String = ""
## Macro-family grouping neighboring spokes into a color-coded sector.
@export var family: StringName = &""
@export var color: Color = Color.WHITE
## Base angle around the radial constellation center, in degrees.
@export var angle_deg: float = 0.0
