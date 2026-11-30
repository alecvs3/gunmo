class_name PathNode
extends Resource
## One step on the Path: its identity, radial placement, Core cost, graph connections
## (undirected neighbors, hard requirements, mutual exclusions), tags, and effects.
## Real nodes live in path/data/*.tres and are listed in the PathTree.

enum Kind { ORIGIN, MINOR, NOTABLE, BRIDGE, CAPSTONE }

## Stable semantic identifier (e.g. &"fortitude"). Never change once shipped.
@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var kind: Kind = Kind.MINOR
## Macro-family sector (e.g. &"ordnance", &"precision", &"vanguard", &"tactician").
@export var family: StringName = &""
## Archetype spoke / cluster id (e.g. &"marksman", &"arcanist").
@export var cluster: StringName = &""
## The branch label shown in the UI (also used by legacy column layouts).
@export var branch: String = ""
## 1 = the first step of its branch; deeper tiers need earlier steps.
@export_range(1, 5) var tier: int = 1
## Radial depth from center (0 = hub origin, 1..6 = outer rings).
@export_range(0, 6) var ring: int = 1
@export_range(0, 20) var core_cost: int = 1
## Undirected graph edges (bidirectional: listing A on B connects A <-> B).
@export var neighbors: Array[PathNode] = []
## Hard AND-prerequisites: every one of these must be owned first.
@export var requires: Array[PathNode] = []
## Owning any of these locks this one out, and the other way round.
@export var excludes: Array[PathNode] = []
## Search, UI filter, and bot-planning tags (e.g. &"shotgun", &"wizard", &"pierce").
@export var tags: Array[StringName] = []
@export var effects: Array[PathEffect] = []
## Where it sits on the Path board, in board cells (or radial coordinates centered at 0,0).
@export var board_position: Vector2 = Vector2.ZERO
## Its picture on the board. Empty = a procedural/letter placeholder token.
@export var icon: Texture2D
