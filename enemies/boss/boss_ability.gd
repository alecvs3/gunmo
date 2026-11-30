class_name BossAbility
extends RefCounted
## Base interface for host-side boss ability runners owned by BossDirector.

var id: StringName = &""
var wire_id: int = BossEvents.AbilityWire.NONE
var duration: float = 2.0
var cooldown: float = 8.0
var roots_boss: bool = false


## Starts the ability and returns the CAST_START event payload to broadcast.
func start(_ctx: Dictionary) -> BossEvents.EventData:
	return BossEvents.EventData.new()


## Advances the ability on the host; returns true while still running, false once finished.
func step(_ctx: Dictionary, _delta: float) -> bool:
	return false


## Cleans up if the fight ends or boss dies mid-cast.
func cancel(_ctx: Dictionary) -> void:
	pass


## Published danger zones for bots (PR 9): Array of {kind, origin, radius, end_time, order}.
func danger_zones() -> Array[Dictionary]:
	return []
