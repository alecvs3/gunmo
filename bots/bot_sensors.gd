class_name BotSensors
extends RefCounted
## Host-side world queries for bots: target danger ranking, line-of-sight raycasts,
## cover evaluation, and incoming bullet threat gathering.

## Bullets farther than this aren't looked at for dodging (px).
const DODGE_LOOK_DISTANCE: float = 500.0
## A Wizard's hexed enemy counts this much more dangerous (bots focus it).
const HEXED_DANGER: float = 2.0

## Each enemy type's target danger (BotBrain.danger_of), worked out once.
static var _danger: Dictionary = {}


## Anything hittable on another team, paired with sight and danger for BotBrain.choose_target.
static func target_candidates(
	player: Player, awareness_range: float, by_id: Dictionary
) -> Array[BotBrain.Candidate]:
	var candidates: Array[BotBrain.Candidate] = []
	var own_team: StringName = HitboxComponent.team_for(player.team_id)
	for hitbox in NetworkManager.lag_compensator.hitboxes():
		if hitbox.team == own_team or not hitbox.is_hittable():
			continue
		var id: int = hitbox.get_instance_id()
		var at: Vector2 = hitbox.center()
		var seen: bool = can_see(player, at, awareness_range)
		candidates.append(BotBrain.Candidate.new(id, at, seen, danger_of(hitbox)))
		by_id[id] = hitbox
	return candidates


## The target `target_id` (an instance id) if the bot keeps it, else null. BotBrain.choose_target
## keeps a visible current target within KEEP_TARGET_RANGE whatever else is around, so checking
## it first gives the same choice without a sight check on every other candidate.
static func kept_target(player: Player, target_id: int, awareness_range: float) -> HitboxComponent:
	if target_id == 0:
		return null
	var hitbox := instance_from_id(target_id) as HitboxComponent
	if hitbox == null or not hitbox.is_hittable():
		return null
	if hitbox.team == HitboxComponent.team_for(player.team_id):
		return null
	return hitbox if can_see(player, hitbox.center(), awareness_range) else null


## How much killing it matters: an enemy's danger (BotBrain.danger_of; bosses and Supports
## rank high), 1 for a player.
static func danger_of(hitbox: HitboxComponent) -> float:
	var enemy := hitbox.get_parent() as ChaserEnemy
	if enemy == null:
		return 1.0
	var hexed: bool = enemy.status.is_hexed(NetworkManager.clock.tick)
	var data: EnemyData = enemy.enemy_data
	if not _danger.has(data):
		_danger[data] = BotBrain.danger_of(data, DifficultyModel.load_default())
	return _danger[data] * (HEXED_DANGER if hexed else 1.0)


## Every opponent's whereabouts are known to the host; returns the nearest hittable one.
static func nearest_opponent(player: Player) -> Vector2:
	var own_team: StringName = HitboxComponent.team_for(player.team_id)
	var best := Vector2.INF
	for hitbox in NetworkManager.lag_compensator.hitboxes():
		if hitbox.team == own_team or not hitbox.is_hittable():
			continue
		var at: Vector2 = hitbox.center()
		if player.global_position.distance_to(at) < player.global_position.distance_to(best):
			best = at
	return best


## Live hostile bullets within dodge range.
static func gather_threats(player: Player, tree: SceneTree) -> Array[BotBrain.Threat]:
	var threats: Array[BotBrain.Threat] = []
	var own_team: StringName = player.get_hitbox().team
	for node in tree.get_nodes_in_group(Groups.BULLETS):
		var bullet := node as Bullet
		if bullet == null or bullet.shot.team == own_team:
			continue
		if bullet.global_position.distance_to(player.global_position) > DODGE_LOOK_DISTANCE:
			continue
		threats.append(
			BotBrain.Threat.new(bullet.global_position, bullet.shot.direction, bullet.shot.speed)
		)
	return threats


## Nearest roam point that `threat` does not have a clear line of sight to.
static func pick_cover(player: Player, roam_points: Array[Vector2], threat: Vector2) -> Vector2:
	var exposed: Array[bool] = []
	for point in roam_points:
		exposed.append(clear_line(player, point, threat))
	return BotBrain.cover_point(player.global_position, roam_points, exposed)


static func clear_line(player: Player, from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, Bullet.WORLD_MASK)
	return player.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


static func can_see(player: Player, point: Vector2, awareness_range: float) -> bool:
	var from: Vector2 = player.global_position
	if from.distance_to(point) > awareness_range * BotBrain.KEEP_TARGET_RANGE:
		return false
	var query := PhysicsRayQueryParameters2D.create(from, point, Bullet.WORLD_MASK)
	query.collide_with_areas = false
	return player.get_world_2d().direct_space_state.intersect_ray(query).is_empty()
