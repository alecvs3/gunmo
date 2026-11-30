class_name ChaserEnemy
extends CharacterBody2D
## One scene for every enemy type. It targets the nearest living player; its EnemyData decides
## the numbers (speed, health, color...) and the behaviours: where it walks (movement) and how
## it hurts players (attack).
## The AI runs only on the host; clients show its interpolated snapshots.

## Where clients may load enemy data from (the path arrives from the host at spawn).
const DATA_FOLDER: String = "res://enemies/data/"
## Hitbox and shot team (enemies never hurt each other, except a Bomber's blast).
const TEAM: StringName = &"enemies"
## Walls, for line of sight.
const WORLD_MASK: int = 1
## Damage a Bomber deals itself when its fuse burns out: more than any health it can have.
const SELF_DESTRUCT_DAMAGE: int = 100000000
## Tint on top of its colour while slowed.
const FROSTED := EnemyVisuals.FROSTED
## Half the side of its body's collision box in chaser.tscn, before body_scale (px).
const BODY_HALF_SIZE: float = 14.0
## How enemies push each other apart (they don't block each other).
const CROWD := preload("res://enemies/behaviours/data/crowd.tres")

## How fast the sprite turns towards its facing (higher = snappier). Looks only.
@export_range(1.0, 60.0) var turn_rate: float = 12.0
## Set before the enemy enters the tree; its path is sent to clients with the spawn.
@export var enemy_data: EnemyData:
	set(value):
		enemy_data = value
		data_path = value.resource_path if value != null else ""

## Synced once at spawn, so clients play the same type.
var data_path: String = ""
## The wave's modifiers (bitmask); set before spawning, synced once.
var modifier_mask: int = 0
## Boss HP multiplier fixed at spawn (1.0 for normal enemies); synced once at spawn.
var health_scale: float = 1.0
## Host: the navigation map to path on, set before spawning (Level.add_enemy gives big bodies
## the big-body map). Invalid = the world's default map.
var navigation_map: RID
## Host: slowed and hexed by pets (EnemyStatus). Clients: the flags from the snapshot.
var status := EnemyStatus.new()
## Host: immune to movement, knockback, crowd push, and rune pulls (boss ability casts).
var anchored: bool = false

## Host: the boss phase it is in (always 0 for other enemies).
var _phase: int = 0
var _base_damage_taken: float = 1.0
var _speed: float = 0.0
var _regen_per_second: float = 0.0
var _regen_carry: float = 0.0
## The angle the sprite turns towards: the host's own, or the latest from a snapshot.
var _facing_target: float = 0.0
var _motion := EnemyMotion.new()
var _combat := EnemyCombat.new()
var _contact := EnemyContact.new()
var _visuals := EnemyVisuals.new()

@onready var _body: Sprite2D = $Body
@onready var _health: HealthComponent = $HealthComponent
@onready var _knockback: KnockbackComponent = $KnockbackComponent
@onready var _contact_area: Area2D = $ContactArea
@onready var _agent: NavigationAgent2D = $NavigationAgent2D
@onready var _crowd_area: Area2D = $Crowd


## Pure: how far a `data` enemy's body reaches from its centre at most (its box's corner).
static func body_reach(data: EnemyData) -> float:
	return BODY_HALF_SIZE * data.body_scale * sqrt(2.0)


## Pure: whether a `data` enemy needs the level's big-body walking map. The normal map fits the
## standard body; anything bigger (bosses) snags on corners there (#211).
static func needs_large_navigation(data: EnemyData) -> bool:
	return data.body_scale > 1.0


func _ready() -> void:
	if not multiplayer.is_server():
		_load_data_from_host()
	var stats: Dictionary = _visuals.apply_modifiers(
		_body, _health, enemy_data, modifier_mask, null, health_scale
	)
	_base_damage_taken = stats["base_damage_taken"]
	_speed = stats["speed"]
	_regen_per_second = stats["regen_per_second"]
	_knockback.configure(
		enemy_data.knockback_friction, enemy_data.knockback_bounce, enemy_data.knockback_taken
	)
	_visuals.setup(self, _body, enemy_data)
	if enemy_data.is_boss():
		add_to_group(Groups.BOSSES)
	if not multiplayer.is_server():
		set_physics_process(false)
		_contact_area.monitoring = false
		_crowd_area.monitoring = false
		return
	_health.reset()
	_health.died.connect(_on_died)
	_health.damaged.connect(
		func(amount: int, source_id: int) -> void:
			EventBus.enemy_damaged.emit(self, amount, source_id)
	)
	add_to_group(Groups.ENEMIES)
	if navigation_map.is_valid():
		_agent.set_navigation_map(navigation_map)
	_motion.configure(enemy_data)
	if enemy_data.shield != null:
		hitbox().guard = _shield_blocks
	_knockback.pushed.connect(_motion.facing.flinch_from)


func _exit_tree() -> void:
	_combat.cancel_locked_shots()


func _physics_process(delta: float) -> void:
	_regenerate(delta)
	var now: int = NetworkManager.clock.tick
	_health.damage_taken_multiplier = (
		_base_damage_taken * status.damage_factor(now) * _combat.damage_factor()
	)
	_visuals.show_status(_body, _status_flags_now(now))
	_phase = phase_index()
	if not anchored:
		_contact.push_by_players(self, _contact_area, _knockback, _facing_target)
	if _combat.is_busy():
		_facing_target = _combat.step_dash(
			self, _knockback, _motion.facing, _touching_hitboxes, WORLD_MASK, delta
		)
		return
	var target: Node2D = _contact.nearest_living_player(self)
	var attack := enemy_data.attack_in(_phase)
	var rooted: bool = anchored or _combat.is_rooted(attack)
	var move_speed: float = _speed * enemy_data.speed_in(_phase) * status.speed_factor(now)
	var crowd: Vector2 = Vector2.ZERO if rooted else _contact.crowd_push(self, _crowd_area)
	_facing_target = _motion.step(
		self, _agent, _knockback, target, move_speed, crowd, rooted, _combat.windup_aim(), delta
	)
	_combat.step_attack(self, attack, target, _touching_hitboxes, WORLD_MASK, delta)
	_visuals.set_telegraph_progress(_combat.telegraph_progress())
	_combat.step_touch(self, attack, _touching_hitboxes, delta)


## Every peer turns the sprite smoothly towards the facing (where it walks, plus flinches).
## Not towards where it moves: a push would spin it around.
func _process(delta: float) -> void:
	_visuals.step_process(_body, _facing_target, turn_rate, delta)


func capture_net_state() -> NetState:
	var flags: int = _status_flags_now(NetworkManager.clock.tick)
	var tele: int = _combat.telegraph_byte()
	return _visuals.capture_net_state(
		position, _health.current_health, _facing_target, tele, flags, _health.max_health
	)


func apply_net_state(state: NetState) -> void:
	_facing_target = _visuals.apply_net_state(self, _body, _health, state)


func hitbox() -> HitboxComponent:
	return $HitboxComponent


## Share of its health left (0..1), on every peer (clients get health in snapshots).
func health_share() -> float:
	return float(_health.current_health) / maxf(_health.max_health, 1.0)


## A boss's phase from its health (the same on every peer); 0 for other enemies.
func phase_index() -> int:
	return BossPhase.index_for(enemy_data.phases, health_share())


## Every peer: whether its shield would block a hit along `incoming` as it is drawn here (the
## facing from its snapshot). Looks only: a shooter's PC uses it so a shot it sees stopped by
## the shield doesn't flash as a hit (the host's own check decides).
func blocks_as_drawn(incoming: Vector2) -> bool:
	return enemy_data.shield != null and enemy_data.shield.blocks(_facing_target, incoming)


## Host: a ChargeAttack's windup is over: dash the way it aimed when the warning began.
func start_dash(attack: ChargeAttack) -> void:
	_combat.start_dash(attack)


## Host: a BlastAttack's fuse burned out: blast everyone around it, then die (no bounty).
func detonate(attack: BlastAttack) -> void:
	_combat.detonate(self, attack, hitbox(), _health, SELF_DESTRUCT_DAMAGE)


## The id its shots carry (negative: enemy bullets get fair dodging).
func shooter_id() -> int:
	return _combat.shooter_id(self)


func next_shot_id() -> int:
	return _combat.next_shot_id()


## Host: the tick of the victim's own timeline its last touch on `hitbox` was judged on, or -1
## (not judged on their view: the host's own player, a bot, or fair contact off).
func judged_tick(hitbox: HitboxComponent) -> int:
	return _contact.judged_tick(hitbox)


## Where it is drawn (the host draws remote things a little back for display delay).
func drawn_position() -> Vector2:
	return _body.global_position


## The colour its death burst uses: its body tint (wave modifiers included).
func burst_color() -> Color:
	return _body.modulate


## Host: whether it has lost health (support enemies heal these).
func is_wounded() -> bool:
	return _health.current_health < _health.max_health


## Host: heal `amount` points (support enemies), less if it resists healing (heal_received).
func heal(amount: int) -> void:
	_health.heal(enemy_data.received_heal(amount))


## Host: moves the enemy by `by` unless anchored (Arcanist Gravity Frost Rune, etc.).
func displace(by: Vector2) -> void:
	if anchored or not by.is_finite():
		return
	global_position += by


func max_health() -> int:
	return _health.max_health


## Host: the snapshot's status flags (pets' slow and hex, a Charger's stun).
func _status_flags_now(now: int) -> int:
	return status.flags(now) | (EnemyStatus.FLAG_STUNNED if _combat.is_stunned() else 0)


func _shield_blocks(incoming: Vector2) -> bool:
	return _motion.shield_blocks(enemy_data, incoming)


func _touching_hitboxes() -> Array[HitboxComponent]:
	return _contact.touching_hitboxes(self, _contact_area, hitbox())


func _on_died(killer_peer_id: int) -> void:
	EventBus.enemy_killed.emit(self, killer_peer_id)
	_combat.pop_on_death(self, enemy_data.attack_in(_phase), hitbox(), killer_peer_id)
	if enemy_data.split_into != null and enemy_data.split_count > 0:
		EventBus.enemy_split.emit(self, enemy_data.split_into, enemy_data.split_count)
	remove_from_group(Groups.ENEMIES)
	queue_free()


## Host: heal a share of max health per second (whole points; the rest carries over).
func _regenerate(delta: float) -> void:
	if _regen_per_second <= 0.0 or _health.current_health >= _health.max_health:
		return
	_regen_carry += _regen_per_second * _health.max_health * delta
	var whole: int = floori(_regen_carry)
	if whole > 0:
		_regen_carry -= whole
		_health.heal(whole)


## Clients: the host told us which type this is; only enemy data files are accepted.
func _load_data_from_host() -> void:
	if not data_path.begins_with(DATA_FOLDER) or not ResourceLoader.exists(data_path):
		return
	var loaded := load(data_path) as EnemyData
	if loaded != null:
		enemy_data = loaded
