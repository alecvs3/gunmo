class_name WaveSpawner
extends Node
## Host: releases a wave's enemies into the level one at a time (a group type, like swarmers,
## a whole group at once around one point), at the schedule's pace, never more than max_alive
## at once, at spawn points away from the living players.

const CHASER_SCENE: PackedScene = preload("res://enemies/chaser.tscn")
## Group members spawn on a ring this far around the group's point (px).
const GROUP_SPREAD: float = 26.0
## Room left between a split or summoned enemy and its parent or siblings (px).
const SPLIT_GAP: float = 4.0

## The enemy health this wave planned (its queue at the start; pets measure against it).
var planned_health: int = 0

var _level: Level
var _schedule: WaveSchedule
var _queue: Array[EnemyData] = []
var _interval: float = 1.0
var _time_left: float = 0.0
var _rng := RandomNumberGenerator.new()
var _modifier_mask: int = 0
var _player_count: int = 0
## The enemies this wave spawned from its queue (split children not included).
var _spawned: Array[Node] = []


## The spawn point to use: a random one at least min_distance from every player, or (when
## none is that far) the one furthest from its nearest player.
static func pick_spawn_position(
	points: Array[Vector2], players: Array[Vector2], min_distance: float, rng: RandomNumberGenerator
) -> Vector2:
	var far_enough: Array[Vector2] = []
	var best: Vector2 = points[0]
	var best_gap: float = -1.0
	for point in points:
		var gap: float = INF
		for player in players:
			gap = minf(gap, point.distance_to(player))
		if gap >= min_distance:
			far_enough.append(point)
		if gap > best_gap:
			best_gap = gap
			best = point
	if far_enough.is_empty():
		return best
	return far_enough[rng.randi_range(0, far_enough.size() - 1)]


## How many enemies at the front of `queue` spawn together: the first one's group (the same
## type in a row, at most its group_size), never more than `room`.
static func group_count(queue: Array[EnemyData], room: int) -> int:
	if queue.is_empty() or room <= 0:
		return 0
	var first: EnemyData = queue[0]
	var count: int = 1
	while count < mini(first.group_size, room) and count < queue.size() and queue[count] == first:
		count += 1
	return count


## Where member `index` of a group of `size` stands around `point`.
static func group_offset(index: int, size: int) -> Vector2:
	if index == 0 or size <= 1:
		return Vector2.ZERO
	return Vector2.RIGHT.rotated(TAU * index / (size - 1)) * GROUP_SPREAD


## How many of `enemies` are still in the fight (not freed or being freed).
static func count_alive(enemies: Array[Node]) -> int:
	var count: int = 0
	for enemy in enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			count += 1
	return count


## Where `count` split or summoned enemies appear around their parent at `at`: on a ring just
## outside the parent's body and far enough apart that they don't touch each other either.
## `parent_reach` and `child_reach`: ChaserEnemy.body_reach of each.
static func split_positions(
	at: Vector2, count: int, parent_reach: float, child_reach: float
) -> Array[Vector2]:
	var radius: float = split_radius(count, parent_reach, child_reach)
	var positions: Array[Vector2] = []
	for index in count:
		positions.append(at + Vector2.RIGHT.rotated(TAU * index / count) * radius)
	return positions


## Pure: the ring's radius for split_positions (px).
static func split_radius(count: int, parent_reach: float, child_reach: float) -> float:
	var clear_of_parent: float = parent_reach + child_reach + SPLIT_GAP
	if count < 2:
		return clear_of_parent
	var clear_of_siblings: float = (child_reach + SPLIT_GAP / 2.0) / sin(PI / count)
	return maxf(clear_of_parent, clear_of_siblings)


func _ready() -> void:
	set_physics_process(multiplayer.is_server())
	if multiplayer.is_server():
		EventBus.enemy_split.connect(_on_enemy_split)
		EventBus.enemy_killed.connect(_on_enemy_killed)


## Plans the wave (the same seed gives the same enemies) and starts releasing it. Every enemy
## gets the wave's modifiers (ModifierCatalog bitmask); `modifier` is them merged
## (ModifierCatalog.combined), so a tougher wave needs fewer enemies to reach its difficulty.
## `players`: how many players the wave is for (DifficultyCurve.player_scale).
func start_wave(
	level: Level,
	schedule: WaveSchedule,
	wave: int,
	seed_value: int,
	modifier_mask: int,
	modifier: WaveModifier,
	players: int = 0
) -> void:
	_level = level
	_modifier_mask = modifier_mask
	_player_count = players
	_schedule = schedule
	_rng.seed = seed_value
	var model: DifficultyModel = DifficultyModel.load_default()
	_queue = WaveComposer.plan(schedule, model, wave, _rng, modifier, players)
	planned_health = 0
	_spawned.clear()
	for data in _queue:
		planned_health += data.max_health
	_interval = (
		schedule.spawn_interval(wave) * SquadScaling.spawn_interval_mult(players)
		if players > 0
		else schedule.spawn_interval(wave)
	)
	_time_left = 0.0


func stop() -> void:
	_queue.clear()
	_spawned.clear()


## Enemies this wave spawned from its queue that are still alive (leftovers from earlier
## waves and split children don't count).
func alive_count() -> int:
	return count_alive(_spawned)


## Enemies of this wave not spawned yet.
func remaining() -> int:
	return _queue.size()


func is_finished() -> bool:
	return _queue.is_empty()


func _physics_process(delta: float) -> void:
	if _queue.is_empty() or _level == null:
		return
	_time_left -= delta
	var cap: int = (
		SquadScaling.max_alive_cap(_player_count) if _player_count > 0 else _schedule.max_alive
	)
	if _time_left > 0.0 or _level.enemy_count() >= cap:
		return
	_time_left = _interval
	var count: int = group_count(_queue, cap - _level.enemy_count())
	var point: Vector2 = _pick_point()
	for index in count:
		_spawned.append(
			_spawn(_queue.pop_front(), point + group_offset(index, count), _modifier_mask)
		)


## Host: a split enemy's children join the fight at once (not the queue: they never wait for
## max_alive, and remaining() stays the enemies not spawned yet).
func _on_enemy_split(enemy: Node2D, into: Resource, count: int) -> void:
	var data := into as EnemyData
	var parent := enemy as ChaserEnemy
	if _level == null or data == null or parent == null:
		return
	var parent_reach: float = ChaserEnemy.body_reach(parent.enemy_data)
	var child_reach: float = ChaserEnemy.body_reach(data)
	for at in split_positions(enemy.global_position, count, parent_reach, child_reach):
		_spawn(data, _walkable(at), parent.modifier_mask)


## Host: the nearest point enemies can walk to (so a spot next to a wall isn't inside it).
## Unchanged while the level's navigation isn't ready.
func _walkable(at: Vector2) -> Vector2:
	var map: RID = _level.get_world_2d().navigation_map
	if NavigationServer2D.map_get_iteration_id(map) == 0:
		return at
	return NavigationServer2D.map_get_closest_point(map, at)


## Host: the final boss died, so the rest of its wave goes with it (the wave is won).
func _on_enemy_killed(enemy: Node2D, _killer_peer_id: int) -> void:
	var killed := enemy as ChaserEnemy
	if _level != null and killed != null and killed.enemy_data.ends_wave_on_death:
		stop()
		_level.clear_enemies()


func _pick_point() -> Vector2:
	var player_positions: Array[Vector2] = []
	for player in _level.players():
		if player.is_alive:
			player_positions.append(player.global_position)
	return pick_spawn_position(
		_level.enemy_spawn_positions(), player_positions, _schedule.min_spawn_distance, _rng
	)


func _spawn(data: EnemyData, at: Vector2, modifier_mask: int) -> ChaserEnemy:
	var enemy: ChaserEnemy = CHASER_SCENE.instantiate()
	enemy.enemy_data = data
	enemy.modifier_mask = modifier_mask
	if _player_count > 0:
		enemy.health_scale = (
			HealthUnits.boss_scale_for(_player_count)
			if data.is_boss()
			else SquadScaling.enemy_hp_mult(_player_count)
		)
	enemy.position = at
	_level.add_enemy(enemy)
	return enemy
