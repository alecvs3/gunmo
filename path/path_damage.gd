class_name PathDamage
extends RefCounted
## Host-only deterministic damage resolver for Path weapon modifiers (boss/armored/status/close
## bonuses and seeded critical hits). Attached to Shot.damage_resolver by PlayerShooter.


static func resolve(
	shot: Shot,
	hitbox: HitboxComponent,
	mods: PathModifiers,
	seed_value: int,
	now_tick: int,
	pet_mods: PetModifiers = null
) -> int:
	var multiplier: float = 1.0
	var owner_node: Node = hitbox.get_parent() if hitbox != null else null
	var enemy := owner_node as ChaserEnemy
	if enemy != null and mods != null:
		multiplier += _enemy_bonus(shot, enemy, hitbox, mods, now_tick)
	var crit_chance: float = mods.crit_chance if mods != null else 0.0
	var crit_mult: float = mods.crit_multiplier if mods != null else 1.5
	if pet_mods != null and pet_mods.crit_chance > 0.0:
		crit_chance = minf(crit_chance + pet_mods.crit_chance, 1.0)
		crit_mult = maxf(crit_mult, pet_mods.crit_mult)
	if crit_chance > 0.0 and _rolls_crit(seed_value, now_tick, crit_chance):
		multiplier *= crit_mult
	return maxi(roundi(shot.damage * multiplier), 1)


static func _enemy_bonus(
	shot: Shot, enemy: ChaserEnemy, hitbox: HitboxComponent, mods: PathModifiers, now_tick: int
) -> float:
	var bonus: float = 0.0
	if mods.vs_boss_bonus > 0.0 and enemy.enemy_data != null and enemy.enemy_data.is_boss():
		bonus += mods.vs_boss_bonus
	if mods.vs_armored_bonus > 0.0 and _is_armored(hitbox):
		bonus += mods.vs_armored_bonus
	if enemy.status != null:
		if mods.vs_slowed_bonus > 0.0 and enemy.status.is_slowed(now_tick):
			bonus += mods.vs_slowed_bonus
		if mods.vs_hexed_bonus > 0.0 and enemy.status.is_hexed(now_tick):
			bonus += mods.vs_hexed_bonus
	if (
		mods.close_damage_bonus > 0.0
		and shot.hit_origin.distance_to(enemy.global_position) <= PathModifiers.CLOSE_RANGE_PX
	):
		bonus += mods.close_damage_bonus
	return bonus


static func _is_armored(hitbox: HitboxComponent) -> bool:
	if hitbox == null or hitbox.health == null:
		return false
	return hitbox.health.type_factor(DamageType.Type.KINETIC) < 0.99


static func _rolls_crit(seed_value: int, now_tick: int, chance: float) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, now_tick])
	return rng.randf() < chance
