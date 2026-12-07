class_name EnemyMovement
extends Resource
## How an enemy moves: given where it is and where its target is, the point it walks to (the
## enemy paths there around walls). Pure and stateless, so one file can serve many enemy types.
## Subclasses: ChaseMovement, KeepDistanceMovement, FlankMovement. Set on EnemyData.movement.


## The point to walk to. The base stays where it is.
func goal(own: Vector2, _target: Vector2) -> Vector2:
	return own


## The point to walk to, knowing also where the target aims (`target_aim`, radians) and the
## enemy's `id` (its net id: any number that differs between enemies). The base ignores both.
func goal_towards(own: Vector2, target: Vector2, _target_aim: float, _id: int) -> Vector2:
	return goal(own, target)
