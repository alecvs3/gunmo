class_name EnemyContact
extends RefCounted
## Host: handles an enemy's physical contact queries — fair player touch detection
## (ContactJudge), player body pushback, and crowd separation (EnemyCrowd).

## How enemies push each other apart (they don't block each other).
const CROWD: EnemyCrowd = preload("res://enemies/behaviours/data/crowd.tres")

## Remote humans, found once per physics frame and shared by every enemy (the answer is the same
## for all of them): the frame they were found on, and the list.
static var _remote_frame: int = -1
static var _remote: Array[Player] = []
## The contact area's half size, read on the first touch check (its shape is scaled once at
## spawn, EnemyVisuals.setup).
var _half: Vector2 = Vector2.ZERO
## Reused for the remote human's place, so a touch check allocates nothing.
var _them := PositionHistory.Place.new(Vector2.ZERO, false)

## Fair contact: player hitbox -> the tick of that player's own timeline its last touch
## was judged on (only remote humans are judged that way).
var _judged_ticks: Dictionary = {}
## When it picks its target and reads its crowd again (EnemyThink), and what it decided.
var _think := EnemyThink.new()
var _target: Node2D = null
var _crowd: Vector2 = Vector2.ZERO


## Host: its net id (set when it entered the tree) spreads enemies over the thinking ticks,
## the same way in every run.
## Returns its net id (the movement uses it too: a flanker picks its side from it).
func configure_thinking(enemy: ChaserEnemy) -> int:
	var entity: NetEntity = enemy.get_node(^"NetEntity")
	_think.configure(entity.net_id)
	return entity.net_id


## On its thinking ticks it picks the nearest living player and reads its crowd again; in
## between it keeps both, but a target that died, went down or left is replaced at once.
## Returns the target (null = no living player). `rooted`: it stands still, so no crowd push.
func think(enemy: ChaserEnemy, crowd_area: Area2D, rooted: bool, tick: int) -> Node2D:
	var thinking: bool = _think.is_turn(tick)
	if thinking or not is_instance_valid(_target) or not EnemyThink.still_chasing(_target):
		_target = nearest_living_player(enemy)
	if rooted:
		_crowd = Vector2.ZERO
	elif thinking:
		_crowd = crowd_push(enemy, crowd_area)
	return _target


## The crowd push it decided on its last thinking tick (px/s).
func crowd() -> Vector2:
	return _crowd


## The tick of the victim's own timeline its last touch on `hitbox` was judged on, or -1
## (not judged on their view: the host's own player, a bot, or fair contact off).
func judged_tick(hitbox: HitboxComponent) -> int:
	return _judged_ticks.get(hitbox, -1)


## A player whose body overlaps its body shoves it aside, straight away from the player
## (body_push), so walking into an enemy doesn't feel like walking through air. Only its body,
## not its larger touch area, so a melee enemy still reaches the player it was pushed off. The
## enemy moves, never the player, so the players' own prediction is untouched.
func push_by_players(
	enemy: ChaserEnemy,
	contact_area: Area2D,
	knockback: KnockbackComponent,
	facing_angle: float,
) -> void:
	if enemy.enemy_data.body_push <= 0.0:
		return
	var half: Vector2 = Vector2.ONE * ChaserEnemy.BODY_HALF_SIZE * enemy.enemy_data.body_scale
	for area in contact_area.get_overlapping_areas():
		var hitbox := area as HitboxComponent
		if hitbox == null:
			continue
		var player: Vector2 = hitbox.center()
		if not ContactJudge.touches(enemy.global_position, half, player, hitbox.circle_radius()):
			continue
		var away: Vector2 = player.direction_to(enemy.global_position)
		if away == Vector2.ZERO:
			away = -Vector2.from_angle(facing_angle)
		knockback.push_at_least(away, enemy.enemy_data.body_push)


## The player hitboxes it touches. With the mode's LatencyPolicy.fair_contact on, a remote human
## is touched only if, where they saw this enemy, it touched where their own inputs put them
## (ContactJudge); everyone else (the host's own player, bots) by the contact area's overlap.
func touching_hitboxes(
	enemy: Node2D,
	contact_area: Area2D,
	hitbox_node: HitboxComponent,
	contact_half: Vector2 = Vector2.ZERO,
) -> Array[HitboxComponent]:
	_judged_ticks.clear()
	var overlapping: Array[HitboxComponent] = []
	for area in contact_area.get_overlapping_areas():
		var hitbox := area as HitboxComponent
		if hitbox != null:
			overlapping.append(hitbox)
	if not NetworkManager.latency_policy.fair_contact:
		return overlapping
	var remote: Array[Player] = _remote_humans(enemy)
	if remote.is_empty():
		return overlapping
	if contact_half == Vector2.ZERO and _half == Vector2.ZERO:
		_half = _contact_half(contact_area)
	var half: Vector2 = contact_half if contact_half != Vector2.ZERO else _half
	var touching: Array[HitboxComponent] = []
	for hitbox in overlapping:
		if remote.all(func(player: Player) -> bool: return player.get_hitbox() != hitbox):
			touching.append(hitbox)
	for player in remote:
		if _touches_as_seen(player, hitbox_node, half):
			touching.append(player.get_hitbox())
	return touching


## Nearest living player to `enemy`, or null if none are alive.
func nearest_living_player(enemy: Node2D) -> Node2D:
	var nearest: Node2D = null
	var nearest_distance: float = INF
	for candidate: Node2D in enemy.get_tree().get_nodes_in_group(Groups.LIVING_PLAYERS):
		var distance: float = enemy.global_position.distance_squared_to(candidate.global_position)
		if distance < nearest_distance:
			nearest = candidate
			nearest_distance = distance
	return nearest


## Half the size of the contact square, scaled like the body.
func _contact_half(contact_area: Area2D) -> Vector2:
	var shape := contact_area.get_node("CollisionShape2D") as CollisionShape2D
	return (shape.shape as RectangleShape2D).size * shape.scale / 2.0


## The push (px/s) from the enemies it overlaps (EnemyCrowd). Not while it stands still
## for an attack (a locked volley leaves from where it stands).
func crowd_push(enemy: ChaserEnemy, crowd_area: Area2D) -> Vector2:
	var spots: Array[Vector2] = []
	var scales: Array[float] = []
	for body in crowd_area.get_overlapping_bodies():
		var other := body as ChaserEnemy
		if other != null and other != enemy:
			spots.append(other.global_position)
			scales.append(other.enemy_data.body_scale)
	return (
		CROWD
		. push(
			enemy.global_position,
			enemy.enemy_data.body_scale,
			spots,
			scales,
			enemy.get_instance_id(),
		)
	)


## Living players whose inputs carry their own timeline (remote humans). Found once per physics
## frame for all enemies; one that went down or left since is skipped. Every enemy runs on the
## host's physics frame, so a player revived mid-frame counts from the next one.
func _remote_humans(enemy: Node2D) -> Array[Player]:
	var frame: int = Engine.get_physics_frames()
	if frame != _remote_frame:
		_remote_frame = frame
		_remote.clear()
		for node in enemy.get_tree().get_nodes_in_group(Groups.LIVING_PLAYERS):
			var player := node as Player
			if player != null and player.timeline != null:
				_remote.append(player)
	var still: Array[Player] = []
	for player in _remote:
		if is_instance_valid(player) and player.is_in_group(Groups.LIVING_PLAYERS):
			still.append(player)
	return still


## Pure: a box around every place a remote human with this `history` may be judged at, grown by
## how far a touch reaches. PositionHistory.sample() never leaves `history.bounds`, so an enemy
## whose own history can't reach this box can't touch them at any stamp.
static func reach_box(history: PositionHistory, radius: float, contact_half: Vector2) -> Rect2:
	return history.bounds.grow(radius + contact_half.length())


## Fair contact for one remote human: at their newest input, where they saw this enemy.
func _touches_as_seen(player: Player, hitbox_node: HitboxComponent, contact_half: Vector2) -> bool:
	var stamp: int = player.timeline.newest_tick()
	if stamp < 0:
		return false
	var lag: LagCompensator = NetworkManager.lag_compensator
	var radius: float = player.get_hitbox().circle_radius()
	var history: PositionHistory = player.timeline.history
	# Cheapest first: nowhere this enemy was can reach anywhere this player was.
	if not lag.may_reach(hitbox_node, reach_box(history, radius, contact_half)):
		return false
	if not history.sample_into(stamp, _them) or not _them.hittable:
		return false
	# Then: nowhere in this enemy's history is close enough to touch where they are.
	var near: Rect2 = Rect2(_them.position, Vector2.ZERO).grow(radius + contact_half.length())
	if not lag.may_reach(hitbox_node, near):
		return false
	var me: PositionHistory.Place = lag.position_at(hitbox_node, player.timeline.view_at(stamp))
	if not ContactJudge.touches(me.position, contact_half, _them.position, radius):
		return false
	_judged_ticks[player.get_hitbox()] = stamp
	return true
