class_name PlayerNetSync
extends Node
## A player's part of the snapshot. Player forwards NetEntity's calls here:
##   capture   host: the player's state right now, as a PlayerNetState
##   show      other clients: put an (already interpolated) state on screen
##   restore   owner client: jump back to the host's verdict before PlayerPrediction replays
##             the unconfirmed commands
## Adding a networked field: PlayerNetState (and its public form if others need it), capture,
## then show and/or restore. tests/shared/network/test_net_state_fields.gd checks the round trip.

@export var player: Player
@export var pivot: Node2D
@export var health: HealthComponent
@export var weapon: WeaponComponent
@export var loadout: PlayerLoadout
@export var wallet: WalletComponent
@export var score: ScoreComponent
@export var knockback: KnockbackComponent

## Other clients: the player's Path owned mask, put together from the pieces snapshots carry.
var _shown_path: PackedByteArray = PathMask.empty()


func capture() -> PlayerNetState:
	var state := PlayerNetState.new()
	state.position = player.position
	state.move_velocity = player.move_velocity
	state.knockback = knockback.velocity
	state.aim = player.aim
	state.health = health.current_health
	state.max_health = health.max_health
	state.shield = health.shield
	state.ammo = weapon.ammo
	state.cooldown_left = weapon.cooldown_left
	state.reload_left = weapon.reload_left
	state.alive = player.is_alive
	state.protected = player.is_protected
	state.down_left = player.down_left
	state.revive_progress = player.revive_progress
	state.pet = loadout.pet_index + 1
	state.pet_tier = loadout.pet_tier
	state.pet_branch = loadout.pet_branch
	state.buff_fire = roundi(loadout.fire_rate_bonus * 100.0)
	state.buff_move = roundi(loadout.move_bonus * 100.0)
	state.aura_flags = loadout.aura_flags
	state.team_id = player.team_id
	state.kills = score.kills
	state.deaths = score.deaths
	state.tier = score.tier
	state.tier_kills = score.tier_kills
	state.teleport_count = player.teleport_count
	state.last_command = player.last_command
	state.weapon_index = loadout.weapon_index
	_capture_slots(state)
	state.upgrade_levels = loadout.levels.duplicate()
	state.credits = wallet.credits
	state.path_owned = loadout.path.owned_mask.duplicate()
	state.path_piece = posmod(NetworkManager.clock.tick, PathMask.PIECES)
	state.cores = loadout.path.cores
	state.path_steps_used = loadout.path.steps_used
	return state


## The owner's slots, holstered magazines and owned guns (PlayerArsenal).
func _capture_slots(state: PlayerNetState) -> void:
	state.slot_weapons = loadout.arsenal.slots.weapons.duplicate()
	state.active_slot = loadout.arsenal.slots.active
	state.slot_ammo = loadout.arsenal.slots.ammo.duplicate()
	state.owned_weapons = loadout.arsenal.owned


## Other clients: show this (interpolated) state.
func show_state(raw_state: NetState) -> void:
	var state := raw_state as PlayerNetState
	player.position = state.position
	player.aim = state.aim
	pivot.rotation = state.aim
	loadout.load_state(state.weapon_index, state.upgrade_levels)
	loadout.load_pet(state.pet, state.pet_tier, state.pet_branch)
	if state.path_piece < 0:
		_shown_path = PathMask.normalized(state.path_owned)
	else:
		var bytes: PackedByteArray = PathMask.piece(state.path_owned, state.path_piece)
		PathMask.write_piece(_shown_path, state.path_piece, bytes)
	loadout.load_path(_shown_path, state.cores, state.path_steps_used)
	health.max_health = maxi(state.max_health, 1)
	health.apply_replicated(state.health)
	health.apply_replicated_shield(state.shield)
	wallet.apply_replicated(state.credits)
	weapon.ammo = state.ammo
	player.teleport_count = state.teleport_count
	player.is_alive = state.alive
	_apply_common_flags(state)


## Owner client: jump back to the host's state before replaying unconfirmed commands.
func restore(raw_state: NetState) -> void:
	var state := raw_state as PlayerNetState
	player.position = state.position
	player.move_velocity = state.move_velocity
	knockback.velocity = state.knockback
	player.aim = state.aim
	loadout.apply_snapshot(state)
	wallet.apply_replicated(state.credits)
	weapon.restore(state.ammo, state.cooldown_left, state.reload_left)
	health.apply_replicated(state.health)
	health.apply_replicated_shield(state.shield)
	player.teleport_count = state.teleport_count
	player.last_command = state.last_command
	player.is_alive = state.alive
	_apply_common_flags(state)


## Clients: non-stat flags and score replicated the same way on every peer.
func _apply_common_flags(state: PlayerNetState) -> void:
	player.is_protected = state.protected
	player.down_left = state.down_left
	player.revive_progress = state.revive_progress
	if player.team_id != state.team_id:
		player.team_id = state.team_id
	score.apply_replicated(state.kills, state.deaths, state.tier, state.tier_kills)
