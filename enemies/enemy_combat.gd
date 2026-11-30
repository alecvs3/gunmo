class_name EnemyCombat
extends RefCounted
## Host: owns an enemy's attack execution state — cooldowns, windups, aim-locked volleys,
## dashes, touch hits, and self-destruct / death blasts.

## How long an enemy behind a wall waits before it looks for its target again (15 times a
## second, like the rest of its thinking).
const SIGHT_RETRY_SECONDS: float = 1.0 / 15.0

var _attack_cooldown_left: float = 0.0
var _shots_fired: int = 0
## Seconds left of a telegraphed attack's windup (0 = not winding up), and its total length.
var _windup_left: float = 0.0
var _windup_total: float = 0.0
## Which way the enemy aimed when the windup began (a Charger dashes this way).
var _windup_aim: Vector2 = Vector2.RIGHT
## A wind-up volley's shots, built when its aim locked and sent to every peer ahead of time
## (LatencyPolicy.schedule_windup_shots); they leave at _locked_fire_tick.
var _locked_shots: Array[Shot] = []
var _locked_fire_tick: int = 0
## A Charger's dash (ChargeAttack); idle for every other enemy.
var _dash := EnemyDash.new()
## Seconds until a Charger's next touch hit may land.
var _touch_left: float = 0.0
## A Bomber already exploded (so its death doesn't pop a second blast).
var _detonated: bool = false
## Seconds until a blocked line of sight is checked again (one ray per tick behind a wall adds
## up in a big wave).
var _sight_wait_left: float = 0.0


func is_busy() -> bool:
	return _dash.is_busy()


func is_stunned() -> bool:
	return _dash.is_stunned()


func damage_factor() -> float:
	return _dash.damage_factor()


## Standing still while winding up an attack that wants that (a Charger's dash), and from the
## moment a volley's aim locks until it fires (its shots leave from where it stands).
func is_rooted(attack: EnemyAttack) -> bool:
	if not _locked_shots.is_empty():
		return true
	return _windup_left > 0.0 and attack.stands_still_while_winding_up()


func windup_aim() -> Vector2:
	return _windup_aim


func telegraph_byte() -> int:
	return EnemyNetState.to_telegraph(_windup_left, _windup_total)


func telegraph_progress() -> float:
	return telegraph_byte() / float(EnemyNetState.TELEGRAPH_STEPS)


## The id its shots carry (negative: enemy bullets get fair dodging, see Shot).
func shooter_id(enemy: Node) -> int:
	var net_entity := enemy.get_node("NetEntity") as NetEntity
	return Shot.enemy_shooter_id(net_entity.net_id)


func next_shot_id() -> int:
	_shots_fired += 1
	return _shots_fired


## A telegraphed attack winds up first (every peer sees the ring fill), then fires.
func step_attack(
	enemy: Node2D,
	attack: EnemyAttack,
	target: Node2D,
	get_touching: Callable,
	world_mask: int,
	delta: float,
) -> void:
	if _windup_left > 0.0 or not _locked_shots.is_empty():
		_wind_up(enemy, attack, target, get_touching, delta)
		return
	_attack_cooldown_left = maxf(_attack_cooldown_left - delta, 0.0)
	if _attack_cooldown_left > 0.0:
		return
	var distance: float = INF
	if target != null:
		distance = enemy.global_position.distance_to(target.global_position)
	var can_see: bool = target != null
	# Seeing never makes an attack less willing, so out of range there's no need to look.
	if not attack.wants_to_attack(_attack_cooldown_left, distance, can_see):
		return
	if can_see and attack.needs_line_of_sight():
		can_see = _sight_check(enemy, target, world_mask, delta)
	if not attack.wants_to_attack(_attack_cooldown_left, distance, can_see):
		return
	if attack.windup > 0.0:
		_windup_left = attack.windup
		_windup_total = attack.windup
		if target != null:
			_windup_aim = enemy.global_position.direction_to(target.global_position)
	else:
		var touching: Array[HitboxComponent] = get_touching.call()
		if attack.perform(enemy, target, touching):
			_attack_cooldown_left = attack.interval


## A Charger's touch hit (ChargeAttack.touch) every touch_interval while it touches a player.
## Never during a dash, its stun or recovery: physics_process skips it then.
func step_touch(enemy: Node2D, attack: EnemyAttack, get_touching: Callable, delta: float) -> void:
	var charge := attack as ChargeAttack
	if charge == null or charge.touch_damage <= 0:
		return
	_touch_left = maxf(_touch_left - delta, 0.0)
	if _touch_left <= 0.0:
		var touching: Array[HitboxComponent] = get_touching.call()
		if charge.touch(enemy, touching):
			_touch_left = charge.touch_interval


## A ChargeAttack's windup is over: dash the way it aimed when the warning began.
func start_dash(attack: ChargeAttack) -> void:
	_dash.start(attack, _windup_aim)


## A dash goes straight on, hurts the players it reaches and stuns it on walls.
## Returns the facing angle after the step.
func step_dash(
	enemy: CharacterBody2D,
	knockback: KnockbackComponent,
	facing: EnemyFacing,
	get_touching: Callable,
	world_mask: int,
	delta: float,
) -> float:
	enemy.velocity = _dash.velocity() + knockback.velocity
	enemy.move_and_slide()
	if _dash.is_dashing():
		_dash_into_walls(enemy, world_mask)
		_dash_into_players(enemy, get_touching.call())
	knockback.bounce_off_collisions(enemy)
	knockback.step(delta)
	_dash.step(delta)
	facing.walk_towards(_dash.direction)
	facing.step(delta)
	return facing.angle()


## A BlastAttack's fuse burned out: blast everyone around it, then die (no bounty).
func detonate(
	enemy: Node2D,
	attack: BlastAttack,
	own_hitbox: HitboxComponent,
	health: HealthComponent,
	self_destruct_damage: int,
) -> void:
	_detonated = true
	attack.blast(enemy.global_position, own_hitbox, true, 0)
	health.take_damage(self_destruct_damage)


## A Bomber shot before its fuse burned out still pops, but only enemies get hurt
## (its killer gets their bounties).
func pop_on_death(
	enemy: Node2D, attack: EnemyAttack, own_hitbox: HitboxComponent, killer_peer_id: int
) -> void:
	var bomb := attack as BlastAttack
	if bomb == null or _detonated:
		return
	_detonated = true
	bomb.blast(enemy.global_position, own_hitbox, false, killer_peer_id)


## Leaving before a locked volley fired (died, or the match reset): its shots never leave.
func cancel_locked_shots() -> void:
	if not _locked_shots.is_empty():
		EventBus.shots_cancelled.emit(_locked_shots)
		_locked_shots.clear()


## One tick of a windup. A volley locks its aim near the end and fires the locked shots
## on their tick; any other attack performs when the windup runs out.
func _wind_up(
	enemy: Node2D,
	attack: EnemyAttack,
	target: Node2D,
	get_touching: Callable,
	delta: float,
) -> void:
	_windup_left = maxf(_windup_left - delta, 0.0)
	var policy: LatencyPolicy = NetworkManager.latency_policy
	var lock_now: bool = EnemyAttack.lock_left(_windup_left, policy.aim_lock_seconds) <= 0.0
	if _locked_shots.is_empty() and _windup_left > 0.0 and lock_now:
		if policy.schedule_windup_shots and attack.schedules_shots(policy.aim_lock_seconds):
			_lock_aim(enemy, attack, target)
	if not _locked_shots.is_empty():
		if NetworkManager.clock.tick >= _locked_fire_tick:
			_fire_locked_shots(attack)
	elif _windup_left <= 0.0:
		_attack_cooldown_left = attack.interval
		var touching: Array[HitboxComponent] = get_touching.call()
		attack.perform(enemy, target, touching)


## Build the volley now and tell every peer, so its bullets reach them before they leave.
func _lock_aim(enemy: Node2D, attack: EnemyAttack, target: Node2D) -> void:
	_locked_fire_tick = NetworkManager.clock.tick + ceili(_windup_left * NetClock.tick_rate())
	_locked_shots = attack.build_shots(enemy, target, _locked_fire_tick)
	if not _locked_shots.is_empty():
		EventBus.shots_scheduled.emit(_locked_shots)


func _fire_locked_shots(attack: EnemyAttack) -> void:
	for shot in _locked_shots:
		EventBus.shot_fired.emit(shot)
	_locked_shots.clear()
	_windup_left = 0.0
	_attack_cooldown_left = attack.interval


## Running head-on into a wall (not another enemy) stuns it.
func _dash_into_walls(enemy: CharacterBody2D, world_mask: int) -> void:
	for index in enemy.get_slide_collision_count():
		var collision: KinematicCollision2D = enemy.get_slide_collision(index)
		var layer: int = PhysicsServer2D.body_get_collision_layer(collision.get_collider_rid())
		if layer & world_mask and _dash.hit_wall(collision.get_normal()):
			return


## The players it touches take the hit, and the dash ends.
func _dash_into_players(enemy: Node2D, touching: Array[HitboxComponent]) -> void:
	if touching.is_empty():
		return
	var attack: ChargeAttack = _dash.attack
	for hitbox in touching:
		var away: Vector2 = enemy.global_position.direction_to(hitbox.center())
		hitbox.hit(
			attack.damage,
			0,
			away * attack.knockback,
			DamageType.Type.KINETIC,
			Vector2.ZERO,
			HitOrigin.Type.ENEMY
		)
		EventBus.contact_hit.emit(enemy, hitbox)
	_dash.hit_player()


## Line of sight, but after a blocked check it waits SIGHT_RETRY_SECONDS before casting again.
func _sight_check(enemy: Node2D, target: Node2D, world_mask: int, delta: float) -> bool:
	_sight_wait_left -= delta
	if _sight_wait_left > 0.0:
		return false
	if _can_see(enemy, target, world_mask):
		return true
	_sight_wait_left = SIGHT_RETRY_SECONDS
	return false


## No wall between the enemy and its target.
func _can_see(enemy: Node2D, target: Node2D, world_mask: int) -> bool:
	if target == null:
		return false
	var query := PhysicsRayQueryParameters2D.create(
		enemy.global_position, target.global_position, world_mask
	)
	return enemy.get_world_2d().direct_space_state.intersect_ray(query).is_empty()
