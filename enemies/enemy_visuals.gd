class_name EnemyVisuals
extends RefCounted
## Every peer: manages an enemy's visual presentation — body scaling, type look layer,
## telegraph ring, wave modifier tint/stat setup, status visual cues, and snapshot packing.

## Tint on top of its colour while slowed.
const FROSTED := Color(0.65, 0.85, 1.3)

var _status_flags: int = 0
## Draws its type's look (null = it has none).
var _look_layer: EnemyLookLayer
## The ring that shows a windup (the host's own, or from snapshots).
var _telegraph: EnemyTelegraph


## Scales collision/telegraph shapes and attaches telegraph + type look nodes.
func setup(enemy: Node2D, body: Sprite2D, data: EnemyData) -> void:
	_telegraph = EnemyTelegraph.new()
	scale_body(enemy, data.body_scale)
	enemy.add_child(_telegraph)
	_add_look(enemy, body, data)


## Bosses are bigger: hitbox, touch area and body grow with body_scale (every peer).
func scale_body(enemy: Node2D, factor: float) -> void:
	if is_equal_approx(factor, 1.0):
		return
	var hitbox := enemy.get_node("HitboxComponent") as HitboxComponent
	hitbox.scale_size(factor)
	(enemy.get_node("HitboxComponent/CollisionShape2D") as Node2D).scale = Vector2.ONE * factor
	(enemy.get_node("ContactArea/CollisionShape2D") as Node2D).scale = Vector2.ONE * factor
	(enemy.get_node("Crowd/CollisionShape2D") as Node2D).scale = Vector2.ONE * factor
	(enemy.get_node("CollisionShape2D") as Node2D).scale = Vector2.ONE * factor
	if _telegraph != null:
		_telegraph.radius *= factor


## The wave's modifiers change health, speed, armor, traits and regeneration, and tint the enemy
## so players can read the wave (every peer tints; only the host's numbers matter).
## Returns {base_damage_taken, speed, regen_per_second}.
func apply_modifiers(
	body: Sprite2D,
	health: HealthComponent,
	data: EnemyData,
	modifier_mask: int,
	combined: WaveModifier = null,
	health_scale: float = 1.0,
	apply_boss_caps: bool = false,
) -> Dictionary:
	if combined == null:
		combined = ModifierCatalog.load_default().combined(modifier_mask)
	if apply_boss_caps and data.is_boss():
		combined = BossModifierCaps.clamp_for_boss(combined)
	var tinted: Color = data.color
	if modifier_mask != 0:
		tinted = data.color.lerp(combined.color, 0.45)
	body.modulate = tinted
	body.scale = Vector2.ONE * data.visual_scale
	health.max_health = HealthUnits.scaled_max_health(
		combined.scaled_health(data.max_health), health_scale
	)
	var base_damage_taken: float = combined.damage_taken_multiplier * data.damage_taken
	health.damage_taken_multiplier = base_damage_taken
	health.type_multipliers = EnemyTrait.profile(data.traits + combined.adds_traits)
	return {
		"base_damage_taken": base_damage_taken,
		"speed": data.move_speed * combined.speed_multiplier,
		"regen_per_second": combined.regen_per_second * data.heal_received,
	}


## Slowed enemies look frosty, hexed ones wear a purple mark, stunned ones stars.
func show_status(body: Sprite2D, flags: int) -> void:
	if flags == _status_flags:
		return
	_status_flags = flags
	body.self_modulate = FROSTED if flags & EnemyStatus.FLAG_SLOWED else Color.WHITE
	if _telegraph != null:
		_telegraph.hexed = flags & EnemyStatus.FLAG_HEXED != 0
		_telegraph.stunned = flags & EnemyStatus.FLAG_STUNNED != 0


## Turns the sprite smoothly towards the facing (where it walks, plus flinches).
## Not towards where it moves: a push would spin it around.
func step_process(body: Sprite2D, facing_target: float, turn_rate: float, delta: float) -> void:
	var weight: float = 1.0 - exp(-turn_rate * delta)
	body.rotation = lerp_angle(body.rotation, facing_target, weight)
	if _telegraph == null:
		return
	_telegraph.line_angle = facing_target
	if _look_layer != null:
		_look_layer.windup = _telegraph.progress


func set_telegraph_progress(value: float) -> void:
	if _telegraph != null:
		_telegraph.progress = value


## Host: builds the replicated snapshot state for this enemy.
func capture_net_state(
	pos: Vector2,
	health: int,
	facing_target: float,
	telegraph: int,
	status_flags: int,
	max_hp: int = 0
) -> NetState:
	var state := EnemyNetState.new()
	state.position = pos
	state.health = HealthUnits.to_units(health, max_hp) if max_hp > 0 else health
	state.facing = EnemyNetState.to_facing(facing_target)
	state.telegraph = telegraph
	state.status = status_flags
	return state


## Clients: applies a replicated snapshot state and returns the unpacked facing target angle.
func apply_net_state(
	enemy: Node2D, body: Sprite2D, health: HealthComponent, state: NetState
) -> float:
	var enemy_state := state as EnemyNetState
	enemy.position = enemy_state.position
	health.apply_replicated(HealthUnits.from_units(enemy_state.health, health.max_health))
	set_telegraph_progress(enemy_state.telegraph / float(EnemyNetState.TELEGRAPH_STEPS))
	show_status(body, enemy_state.status)
	enemy.visible = true
	return EnemyNetState.facing_angle(enemy_state.facing)


## Its type's extra shapes on the sprite, and a Charger's dash line / Bomber's blast radius.
func _add_look(enemy: Node2D, body: Sprite2D, data: EnemyData) -> void:
	var charge := data.attack as ChargeAttack
	if charge != null:
		_telegraph.line_length = charge.dash_distance
	var bomb := data.attack as BlastAttack
	if bomb != null:
		_telegraph.blast_radius = bomb.radius
	if data.look == null:
		return
	_look_layer = EnemyLookLayer.new()
	_look_layer.look = data.look
	_look_layer.follow = body
	enemy.add_child(_look_layer)
