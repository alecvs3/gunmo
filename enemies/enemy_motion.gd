class_name EnemyMotion
extends RefCounted
## Host: steers an enemy along its navigation path, combines movement/knockback/crowd velocity,
## and tracks where it faces (walking direction, shield turn rate, and hit flinches).

var facing := EnemyFacing.new()

var _repath_left: float = 0.0
var _id: int = 0


## `id`: its net id, handed to the movement (a flanker picks its side from it).
func configure(data: EnemyData, id: int) -> void:
	facing.configure(data.flinch_degrees, data.flinch_recovery)
	_id = id


## Host: its shield blocks a hit travelling along `incoming` from the front.
func shield_blocks(data: EnemyData, incoming: Vector2) -> bool:
	return data.shield.blocks(facing.angle(), incoming)


## Moves the enemy one physics tick and returns the target facing angle (radians).
func step(
	enemy: ChaserEnemy,
	agent: NavigationAgent2D,
	knockback: KnockbackComponent,
	target: Node2D,
	move_speed: float,
	crowd: Vector2,
	rooted: bool,
	windup_aim: Vector2,
	delta: float,
) -> float:
	var chase: Vector2 = Vector2.ZERO
	if target != null and not rooted:
		var movement := enemy.enemy_data.movement_in(enemy.phase_index())
		var goal: Vector2 = movement.goal_towards(
			enemy.global_position, target.global_position, aim_of(target), _id
		)
		if enemy.global_position.distance_squared_to(goal) > 1.0:
			chase = _direction_towards(enemy, agent, goal, delta) * move_speed
	if enemy.anchored:
		knockback.velocity = Vector2.ZERO
		enemy.velocity = Vector2.ZERO
	else:
		enemy.velocity = chase + knockback.velocity + crowd
		enemy.move_and_slide()
		knockback.bounce_off_collisions(enemy)
		knockback.step(delta)
	_turn(enemy, target, windup_aim if rooted else chase, delta)
	facing.step(delta)
	# While winding up it faces exactly where it will go (no flinch): the dash line is drawn
	# from this facing, so it never shows a direction the dash won't take.
	return windup_aim.angle() if rooted else facing.angle()


## Pure: where `target` aims (radians). A target that doesn't aim counts as aiming along +x.
static func aim_of(target: Node2D) -> float:
	var player := target as Player
	return player.aim if player != null else 0.0


## Host: it faces where it walks (`walking`); a shield-bearer instead turns slowly to face its
## target.
func _turn(enemy: ChaserEnemy, target: Node2D, walking: Vector2, delta: float) -> void:
	if enemy.enemy_data.shield != null and target != null:
		var towards: Vector2 = enemy.global_position.direction_to(target.global_position)
		facing.turn_towards(towards, enemy.enemy_data.shield.turn_step(delta))
	else:
		facing.walk_towards(walking)


## Along the navigation path around obstacles. Straight at the target while there is no path
## (the baked map reaches the navigation server a few physics frames after the level starts).
func _direction_towards(
	enemy: ChaserEnemy, agent: NavigationAgent2D, target_position: Vector2, delta: float
) -> Vector2:
	_repath_left -= delta
	if _repath_left <= 0.0:
		_repath_left = enemy.enemy_data.repath_interval
		agent.target_position = target_position
	var map: RID = agent.get_navigation_map()
	if NavigationServer2D.map_get_iteration_id(map) == 0 or agent.is_navigation_finished():
		return enemy.global_position.direction_to(target_position)
	var next: Vector2 = agent.get_next_path_position()
	if next.is_equal_approx(enemy.global_position):
		return enemy.global_position.direction_to(target_position)
	return enemy.global_position.direction_to(next)
