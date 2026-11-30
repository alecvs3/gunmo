class_name PlayerShooter
extends RefCounted
## Fires one weapon shot from a player: a bullet per pellet, each with its own seeded spread.
## Bullets leave the drawn barrel of the held weapon on the simulated body (not eased visuals),
## so the host and the predicting owner compute the same origins and directions.


static func fire(
	player: Player,
	weapon: WeaponComponent,
	look: PlayerLook,
	hitbox_team: StringName,
	command: InputCommand,
	is_server: bool
) -> void:
	var muzzle: Vector2 = look.muzzle_for(weapon.weapon_data.pose)
	var origin: Vector2 = player.global_position + muzzle.rotated(command.aim)
	for pellet in weapon.weapon_data.pellets:
		var shot: Shot = _make_shot(
			player,
			weapon,
			hitbox_team,
			command,
			origin,
			Shot.make_id(command.sequence, pellet),
			is_server
		)
		if is_server:
			EventBus.shot_fired.emit(shot)
		else:
			EventBus.shot_predicted.emit(shot)


static func _make_shot(
	player: Player,
	weapon: WeaponComponent,
	hitbox_team: StringName,
	command: InputCommand,
	origin: Vector2,
	shot_id: int,
	is_server: bool
) -> Shot:
	var seed_value: int = WeaponComponent.shot_seed(player.peer_id, shot_id)
	var direction: Vector2 = weapon.spread_direction(Vector2.from_angle(command.aim), seed_value)
	var shot: Shot = Shot.from_weapon(weapon.weapon_data, origin, direction)
	shot.hit_origin = player.global_position
	shot.shooter_id = player.peer_id
	shot.shot_id = shot_id
	shot.team = hitbox_team
	shot.fire_tick = NetworkManager.clock.server_tick_now()
	shot.view_tick = command.view_tick
	if is_server:
		var loadout: PlayerLoadout = player.get_loadout()
		var scale: float = (1.0 + player.damage_bonus) * loadout.damage_multiplier
		if not is_equal_approx(scale, 1.0):
			shot.damage = maxi(roundi(shot.damage * scale), 1)
			if shot.blast_damage > 0:
				shot.blast_damage = maxi(roundi(shot.blast_damage * scale), 1)
		var mods: PathModifiers = loadout.path_mods
		var pmods: PetModifiers = loadout.pet_mods
		var has_pet_crit: bool = pmods != null and pmods.crit_chance > 0.0
		if (mods != null and mods.has_hit_modifiers()) or has_pet_crit:
			shot.damage_resolver = PathDamage.resolve.bind(
				mods, seed_value, NetworkManager.clock.tick, pmods
			)
	return shot
