class_name WavePathRuntime
extends Node
## Host only (Waves): runs passive Path regen and deterministic data-driven CombatProcEffects
## (ON_HIT, ON_KILL, ON_WAVE_START). Timed buffs go through PlayerLoadout.set_buff_source(&"path")
## so they compose with SoldierPowers without clobbering and replicate over existing buff fields.

var _level: Level
## peer_id -> fractional regen accumulator.
var _regen_accum: Dictionary = {}
## "peer_id:proc_id" -> next tick the proc may trigger.
var _cooldowns: Dictionary = {}
## peer_id -> Array of [until_tick: int, action: int, magnitude: float].
var _buffs: Dictionary = {}


func _init(level: Level) -> void:
	_level = level


func _ready() -> void:
	EventBus.enemy_damaged.connect(_on_enemy_damaged)
	EventBus.enemy_killed.connect(_on_enemy_killed)


func _physics_process(delta: float) -> void:
	var now: int = NetworkManager.clock.tick
	for player in _level.players():
		if player.is_alive:
			_tick_regen(player, delta)
		_tick_buffs(player, now)


func on_wave_started() -> void:
	var now: int = NetworkManager.clock.tick
	for player in _level.players():
		if player.is_alive:
			trigger_procs(
				player, CombatProcEffect.Trigger.ON_WAVE_START, player.global_position, now
			)


func clear() -> void:
	_regen_accum.clear()
	_cooldowns.clear()
	_buffs.clear()


## Public for deterministic unit tests: evaluate all matching procs for `player` at `now`.
func trigger_procs(player: Player, trigger: int, at: Vector2, now: int) -> void:
	if player == null or not player.is_alive:
		return
	var mods: PathModifiers = player.get_loadout().path_mods
	if mods == null or mods.procs.is_empty():
		return
	for i in mods.procs.size():
		var proc := mods.procs[i] as CombatProcEffect
		if proc == null or proc.trigger != trigger:
			continue
		if not _proc_ready(player.peer_id, i, proc, now):
			continue
		_apply_proc(player, proc, at, now)


func _on_enemy_damaged(enemy: Node2D, _amount: int, source_id: int) -> void:
	var player: Player = _level.player(source_id) if source_id != 0 else null
	if player != null and enemy != null:
		trigger_procs(
			player,
			CombatProcEffect.Trigger.ON_HIT,
			enemy.global_position,
			NetworkManager.clock.tick
		)


func _on_enemy_killed(enemy: Node2D, killer_id: int) -> void:
	var player: Player = _level.player(killer_id) if killer_id != 0 else null
	if player != null and enemy != null:
		trigger_procs(
			player,
			CombatProcEffect.Trigger.ON_KILL,
			enemy.global_position,
			NetworkManager.clock.tick
		)


func _tick_regen(player: Player, delta: float) -> void:
	var rate: float = player.get_loadout().path_mods.regen_per_second
	if rate <= 0.0:
		return
	var accum: float = float(_regen_accum.get(player.peer_id, 0.0)) + rate * delta
	var whole: int = int(floor(accum))
	if whole > 0:
		player.heal(whole)
		accum -= float(whole)
	_regen_accum[player.peer_id] = accum


func _tick_buffs(player: Player, now: int) -> void:
	var list: Array = _buffs.get(player.peer_id, [])
	if list.is_empty():
		return
	var active: Array = []
	var fire: float = 0.0
	var move: float = 0.0
	var damage: float = 0.0
	for entry in list:
		if now < int(entry[0]):
			active.append(entry)
			var action: int = int(entry[1])
			var mag: float = float(entry[2])
			if action == CombatProcEffect.Action.TEMP_BUFF_FIRE_RATE:
				fire += mag
			elif action == CombatProcEffect.Action.TEMP_BUFF_MOVE:
				move += mag
			elif action == CombatProcEffect.Action.TEMP_BUFF_DAMAGE:
				damage += mag
	_buffs[player.peer_id] = active
	var loadout: PlayerLoadout = player.get_loadout()
	loadout.set_buff_source(&"path", fire, move, damage)
	player.damage_bonus = loadout.damage_bonus


func _proc_ready(peer_id: int, slot: int, proc: CombatProcEffect, now: int) -> bool:
	var key: String = "%d:%d" % [peer_id, slot]
	if now < int(_cooldowns.get(key, 0)):
		return false
	if proc.chance < 1.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([peer_id, slot, now])
		if rng.randf() >= proc.chance:
			return false
	if proc.cooldown_seconds > 0.0:
		_cooldowns[key] = now + roundi(proc.cooldown_seconds * NetClock.tick_rate())
	return true


func _apply_proc(player: Player, proc: CombatProcEffect, at: Vector2, now: int) -> void:
	match proc.action:
		CombatProcEffect.Action.HEAL_SHARE:
			var amount: int = maxi(roundi(player.max_health() * proc.magnitude), 1)
			player.heal(amount)
		CombatProcEffect.Action.GRANT_CREDITS:
			player.get_wallet().add(maxi(roundi(proc.magnitude), 0))
		CombatProcEffect.Action.BLAST_NOVA:
			_apply_blast_nova(player, proc, at)
		_:
			_add_temp_buff(player, proc, now)


func _add_temp_buff(player: Player, proc: CombatProcEffect, now: int) -> void:
	var until: int = now + maxi(roundi(proc.duration_seconds * NetClock.tick_rate()), 1)
	var list: Array = _buffs.get(player.peer_id, [])
	list.append([until, proc.action, proc.magnitude])
	_buffs[player.peer_id] = list
	_tick_buffs(player, now)


func _apply_blast_nova(player: Player, proc: CombatProcEffect, at: Vector2) -> void:
	if proc.radius <= 0.0 or _level == null:
		return
	var base_dmg: int = player.get_loadout().weapon.weapon_data.damage
	var dmg: int = maxi(roundi(base_dmg * proc.magnitude), 1)
	for node in _level.get_tree().get_nodes_in_group(Groups.ENEMIES):
		var enemy := node as ChaserEnemy
		if enemy == null or enemy.is_queued_for_deletion():
			continue
		if enemy.global_position.distance_to(at) <= proc.radius:
			enemy.hitbox().hit(
				dmg,
				player.peer_id,
				Vector2.ZERO,
				DamageType.Type.BLAST,
				Vector2.ZERO,
				HitOrigin.Type.PATH_PROC
			)
	EventBus.blast_requested.emit(at, proc.radius)
