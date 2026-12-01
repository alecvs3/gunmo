class_name Player
extends CharacterBody2D
## A player's character, named after its owner's peer id and built from components.
## What runs depends on who this peer is to the player:
##   host    simulates it from its owner's input commands; that result is the truth
##   owner   predicts it from the same commands (PlayerPrediction), corrected by the host
##   others  show the host's interpolated snapshots
## simulate() is the one tick of player logic all of them share, so they agree.

## How see-through a spawn-protected player is drawn.
const PROTECTED_ALPHA: float = 0.45
## Downed players are drawn greyed out.
const DOWNED_TINT := Color(0.45, 0.45, 0.5, 0.8)
const REVIVE_COLOR := Color(0.35, 1.0, 0.5, 0.9)

@export var player_data: PlayerData

var peer_id: int = 1
## Set by the host before spawning; sent to clients once with the spawn.
var display_name: String = ""
## Host-run bot (negative peer id). Also spawn-synced, for the scoreboard.
var is_bot: bool = false
## Host: drives a bot instead of a human's input (set when the level spawns a bot).
var bot: BotController = null
## Host, remote human players only: where their own inputs put them (fair dodging).
var timeline: PlayerTimeline = null
## 0 = the co-op team; any other number is a team of its own (see HitboxComponent.team_for).
var team_id: int = 0:
	set(value):
		team_id = value
		if is_node_ready():
			_hitbox.team = HitboxComponent.team_for(value)
## Spawn protection (Gun Game): can't be hurt, drawn see-through. Replicated.
var is_protected: bool = false:
	set(value):
		is_protected = value
		if is_node_ready():
			_loadout.health.invulnerable = value
			$Visual.modulate.a = PROTECTED_ALPHA if value else 1.0
## Clients hide dead players too (it is replicated). A downed player stays visible.
var is_alive: bool = true:
	set(value):
		is_alive = value
		visible = value or down_left > 0
## Co-op downed (replicated, set by the mode): bleed-out time left as a share (1..255; 0 = not
## downed), and how full a teammate's revive is (0..255). Downed players lie greyed where
## they fell, with the revive ring over them.
var down_left: int = 0:
	set(value):
		down_left = value
		visible = is_alive or value > 0
		if is_node_ready():
			$Visual.modulate = DOWNED_TINT if value > 0 else Color(1, 1, 1, $Visual.modulate.a)
var revive_progress: int = 0:
	set(value):
		revive_progress = value
		PlayerSetup.set_revive_progress(_revive_ring, value)
## Host: the buttons of the last command simulated (the mode reads REVIVE from it).
var held_buttons: int = 0
## Which character it looks like (PlayerData.all_looks); picked by the host so nobody looks
## alike, sent once with the spawn. -1 = from the peer id.
var look_index: int = -1
## Host: extra damage from pets (0.1 = +10%) on the shots it fires; only the host's shots deal
## damage, so nobody else needs it.
var damage_bonus: float = 0.0
var teleport_count: int = 0
## The aim being simulated (the pivot's drawn rotation may lag behind it on the host).
var aim: float = 0.0
var last_command: int = -1
## Simulated walking velocity (knockback comes on top). Part of the snapshot (PlayerNetSync).
var move_velocity: Vector2 = Vector2.ZERO

var _revive_ring: Node2D = null


## What the HUD shows about a player (hud_stats).
class HudStats:
	var health: int = 0
	var max_health: int = 0
	var ammo: int = 0
	var magazine: int = 0
	## 0..1 while reloading, 0 when not.
	var reload: float = 0.0
	var credits: int = 0


@onready var _pivot: Node2D = $Visual/Pivot
@onready var _hitbox: HitboxComponent = $HitboxComponent
@onready var _loadout: PlayerLoadout = $PlayerLoadout
@onready var _prediction: PlayerPrediction = $PlayerPrediction
@onready var _net_sync: PlayerNetSync = $PlayerNetSync


## This peer's own player, if it has one (the HUD and shop read it).
static func find_local(tree: SceneTree) -> Player:
	return find_by_id(tree, tree.get_multiplayer().get_unique_id())


## The player (or bot) with this id on this peer, if there is one.
static func find_by_id(tree: SceneTree, id: int) -> Player:
	return PlayerSetup.find_by_id(tree, id)


func _exit_tree() -> void:
	if multiplayer.is_server():
		NetworkManager.stats.peer_inputs.erase(peer_id)


func _enter_tree() -> void:
	peer_id = name.to_int()


func _ready() -> void:
	var is_owner: bool = peer_id == multiplayer.get_unique_id()
	var is_server: bool = multiplayer.is_server()
	_revive_ring = PlayerSetup.configure(self, is_owner, is_server)
	if is_server:
		PlayerSetup.configure_host(self, _on_died, _on_commands_received)


func _physics_process(_delta: float) -> void:
	if not multiplayer.is_server():
		_prediction.run_tick(self)
		return
	var is_local_host: bool = peer_id == multiplayer.get_unique_id()
	for command in _prediction.input_source.take_host_commands(self, is_local_host):
		simulate(command, false)
		if timeline != null:
			var hittable: bool = is_alive and _hitbox.monitorable
			timeline.record(
				command.client_tick,
				NetworkManager.clock.tick,
				_hitbox.center(),
				hittable,
				command.view_tick
			)
	if bot == null and not is_local_host:
		_prediction.input_source.report_remote_stats(peer_id, display_name)


## One tick of this player for one input command. Identical on the host and the predicting
## owner; `replaying` is true when the owner re-runs a command after a correction (so shots
## already shown are not shown twice).
func simulate(command: InputCommand, replaying: bool) -> void:
	last_command = command.sequence
	held_buttons = command.buttons
	if not is_alive:
		return
	var delta: float = 1.0 / Engine.physics_ticks_per_second
	aim = command.aim
	_pivot.rotation = aim
	var stats: PlayerData = _loadout.effective_player
	move_velocity = PlayerMotor.step(move_velocity, command.move, delta, stats)
	var pull: Vector2 = ForceFields.current_velocity(
		global_position, command.client_tick, stats.move_speed
	)
	velocity = move_velocity + _net_sync.knockback.velocity + pull
	move_and_slide()
	_net_sync.knockback.bounce_off_collisions(self)
	_net_sync.knockback.step(delta)
	_switch_slot(command.slot_request(), stats.swap_time)
	var wants_fire: bool = command.has(InputCommand.FIRE)
	var fired: bool = _loadout.weapon.step(delta, wants_fire, command.has(InputCommand.RELOAD))
	if fired and not replaying:
		PlayerShooter.fire(
			self, _loadout.weapon, _loadout.look, _hitbox.team, command, multiplayer.is_server()
		)
	if fired:
		_loadout.arsenal.after_shot(_loadout.weapon)


## Keys 1-3 ask for a slot, the mouse wheel for the next or previous filled one.
func _switch_slot(request: int, swap_time: float) -> void:
	if request == InputCommand.NO_SLOT:
		return
	var arsenal := _loadout.arsenal
	if request == InputCommand.NEXT_SLOT or request == InputCommand.PREVIOUS_SLOT:
		request = arsenal.slots.cycled(1 if request == InputCommand.NEXT_SLOT else -1)
	arsenal.switch_to(request, swap_time, _loadout.weapon)


## What the HUD shows about this player.
func hud_stats() -> HudStats:
	var stats := HudStats.new()
	stats.health = _loadout.health.current_health
	stats.max_health = _loadout.health.max_health
	stats.ammo = _loadout.weapon.ammo
	stats.magazine = _loadout.weapon.weapon_data.magazine_size
	stats.reload = _loadout.weapon.reload_progress()
	stats.credits = _net_sync.wallet.credits
	return stats


func get_wallet() -> WalletComponent:
	return _net_sync.wallet


func get_loadout() -> PlayerLoadout:
	return _loadout


func get_score() -> ScoreComponent:
	return _net_sync.score


func get_hitbox() -> HitboxComponent:
	return _hitbox


## Host: how far this player's own screen is ahead of where the host has them now (seconds).
## Bots lead them by it.
func timeline_lead() -> float:
	return 0.0 if timeline == null else timeline.lead(NetworkManager.clock.tick)


## Host only: out of the fight without dying (a late joiner spectating until the break).
func make_spectator() -> void:
	move_velocity = Vector2.ZERO
	_net_sync.knockback.velocity = Vector2.ZERO
	_set_alive(false)


## Host: heal `amount` points (pets).
func heal(amount: int) -> void:
	_loadout.health.heal(amount)


func max_health() -> int:
	return _loadout.health.max_health


## Where the held gun's barrel ends, relative to the body, before turning by the aim.
func muzzle_offset() -> Vector2:
	return _loadout.look.muzzle_for(_loadout.weapon.weapon_data.pose)


func is_downed() -> bool:
	return down_left > 0


## Host only: down at 0 health (co-op). Stays where it fell; enemies ignore it.
func go_down() -> void:
	down_left = 255
	revive_progress = 0


## Host only: a teammate revived us where we lie, with `health_share` of our max health.
func revive_here(health_share: float) -> void:
	down_left = 0
	revive_progress = 0
	_loadout.health.reset()
	_loadout.health.set_health(roundi(_loadout.health.max_health * health_share))
	_set_alive(true)


## Host only: bled out; out of the fight until the break.
func bleed_out() -> void:
	down_left = 0
	revive_progress = 0


## Host only.
func respawn(at: Vector2) -> void:
	position = at
	move_velocity = Vector2.ZERO
	_net_sync.knockback.velocity = Vector2.ZERO
	teleport_count = (teleport_count + 1) & 0xFF
	reset_physics_interpolation()
	PlayerSetup.snap_display(self)
	_loadout.health.reset()
	down_left = 0
	revive_progress = 0
	_set_alive(true)


## Snapshot calls forwarded to PlayerNetSync.
func capture_net_state() -> NetState:
	return _net_sync.capture()


## Other clients: show this (interpolated) state.
func apply_net_state(state: NetState) -> void:
	_net_sync.show_state(state)


## Owner client: the host's verdict on where we are; prediction reconciles with it.
func receive_authoritative_state(_tick: int, state: NetState) -> void:
	_prediction.on_server_state(state)
	_prediction.show_first_state_if_paused(self)


## Owner client: jump back to the host's state before replaying unconfirmed commands.
func restore_from_state(state: NetState) -> void:
	_net_sync.restore(state)


func _on_commands_received(sender_id: int, data: PackedByteArray) -> void:
	if sender_id == peer_id:
		_prediction.input_source.receive_commands(data)


func _on_died(killer_id: int) -> void:
	move_velocity = Vector2.ZERO
	_net_sync.knockback.velocity = Vector2.ZERO
	_set_alive(false)
	EventBus.player_killed.emit(self, killer_id)


func _set_alive(alive: bool) -> void:
	is_alive = alive
	_hitbox.set_deferred("monitorable", alive)
	PlayerSetup.set_living(self, alive)
