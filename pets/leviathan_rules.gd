class_name LeviathanRules
extends RefCounted
## Pure rules for The Leviathan (reads LeviathanData).

const CONSTRUCT: int = 1
const ADAPTIVE: int = 2
const DREADNOUGHT: int = 3
const TITAN: int = 4
const WORLD_ENDER: int = 5


static func forge_pet_multiplier(data: LeviathanData, tier: int, stacks: int) -> float:
	if tier < CONSTRUCT or stacks <= 0:
		return 1.0
	var per_stack: float = data.forge_pct_t4 if tier >= TITAN else data.forge_pct_per_stack
	var mult: float = 1.0 + float(stacks) * per_stack
	if tier >= WORLD_ENDER:
		mult *= data.apex_pet_multiplier
	return mult


static func owner_forge_bonus(data: LeviathanData, tier: int, stacks: int) -> float:
	if tier < DREADNOUGHT or stacks <= 0:
		return 0.0
	var per_stack: float = data.forge_pct_t4 if tier >= TITAN else data.forge_pct_per_stack
	return float(stacks) * per_stack * data.owner_forge_share


static func pylon_count(tier: int) -> int:
	if tier >= WORLD_ENDER:
		return 6
	if tier >= DREADNOUGHT:
		return 4
	if tier >= ADAPTIVE:
		return 2
	return 1


static func lance_interval(data: LeviathanData, tier: int) -> float:
	if tier < CONSTRUCT:
		return 0.0
	return data.lance_interval_t2 if tier >= ADAPTIVE else data.lance_interval_t1


static func lance_damage(
	data: LeviathanData, tier: int, branch: int, gun_damage: int, stacks: int, is_boss: bool
) -> int:
	var base: float = maxf(float(gun_damage) * data.lance_damage_share, 20.0)
	var scaled: float = base * forge_pet_multiplier(data, tier, stacks)
	if tier >= DREADNOUGHT and branch == 0 and is_boss:
		scaled *= 1.0 + data.boss_bonus_fork_a
	return maxi(roundi(scaled), 1)


static func should_execute(
	data: LeviathanData, tier: int, branch: int, current_hp: int, max_hp: int, is_boss: bool
) -> bool:
	if tier < DREADNOUGHT or branch != 0 or is_boss or max_hp <= 0:
		return false
	return float(current_hp) / float(max_hp) <= data.execute_threshold_fork_a


static func beam_damage(
	data: LeviathanData, tier: int, wave: int, stacks: int, is_boss: bool
) -> int:
	if tier < TITAN:
		return 0
	var base: float = float(data.beam_base_damage + data.beam_damage_per_wave * wave)
	var scaled: float = base * forge_pet_multiplier(data, tier, stacks)
	if is_boss:
		scaled *= data.beam_boss_share
	return maxi(roundi(scaled), 1)


static func supernova_damage(data: LeviathanData, tier: int, stacks: int, is_boss: bool) -> int:
	if tier < WORLD_ENDER:
		return 0
	var scaled: float = float(data.supernova_damage) * forge_pet_multiplier(data, tier, stacks)
	if is_boss:
		scaled *= data.supernova_boss_share
	return maxi(roundi(scaled), 1)


## Adaptive Chassis (T2+): picks best damage type against the target enemy's armor/traits.
static func adaptive_damage_type(
	data: LeviathanData, tier: int, hitbox: HitboxComponent
) -> DamageType.Type:
	if tier < ADAPTIVE or hitbox == null or hitbox.health == null:
		return data.damage_type
	var best_type: DamageType.Type = DamageType.Type.KINETIC
	var best_factor: float = hitbox.health.type_factor(DamageType.Type.KINETIC)
	for candidate: DamageType.Type in [
		DamageType.Type.PIERCE, DamageType.Type.BLAST, DamageType.Type.ARCANE
	]:
		var factor: float = hitbox.health.type_factor(candidate)
		if factor > best_factor:
			best_factor = factor
			best_type = candidate
	return best_type
