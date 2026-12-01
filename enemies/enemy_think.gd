class_name EnemyThink
extends RefCounted
## Host: when an enemy "thinks" (picks the nearest player again, reads its crowd again).
## Moving, walls, knockback, contact damage and attacks still run every physics tick; these
## decisions only every EVERY_TICKS ticks (15 times a second at 60 Hz). Each enemy has its own
## slot, so a crowd spreads its thinking over the ticks instead of all thinking on the same one.

## Ticks between two thoughts.
const EVERY_TICKS: int = 4

var _slot: int = 0


## `id`: any number that differs between enemies (its net id), so neighbours get different slots.
func configure(id: int) -> void:
	_slot = posmod(id, EVERY_TICKS)


## Whether this enemy thinks on `tick`.
func is_turn(tick: int) -> bool:
	return turn_of(tick, _slot)


## Pure: whether slot `slot` thinks on `tick`, every `every` ticks.
static func turn_of(tick: int, slot: int, every: int = EVERY_TICKS) -> bool:
	return posmod(tick + slot, every) == 0


## Pure: whether `target` is still worth chasing until the next thought (it is a living
## player; a downed one is dropped at once). Check is_instance_valid() before passing a target
## that may have been freed: a freed object can't be passed as a Node2D.
static func still_chasing(target: Node2D) -> bool:
	return target != null and target.is_inside_tree() and target.is_in_group(Groups.LIVING_PLAYERS)
