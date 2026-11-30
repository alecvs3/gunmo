class_name ShieldRules
extends RefCounted
## Pure Shield timing, HP scaling, swarm cadence, and 12-add reward cap rules.

const ASSEMBLE_SECONDS: float = 1.2
const REWARD_CAP_PER_FIGHT: int = 12
const MAX_WAVE_ENEMIES: int = 40
const MAX_CALLED_CAP: int = 32
const SWARM_BASE_INTERVAL: float = 2.5
const SWARM_ACCEL_EVERY: float = 8.0
const SWARM_ACCEL_FACTOR: float = 1.2
const MIN_SWARM_INTERVAL: float = 0.75
const VULNERABLE_ON_BREAK: float = 4.0
const SECOND_SHIELD_FACTOR: float = 0.60


## Shield HP scaled like boss HP (60% for Foster's second shield).
static func shield_hp_for(duo_hp: int, player_count: int, second_shield: bool = false) -> int:
	var base: float = float(duo_hp) * HealthUnits.boss_scale_for(player_count)
	if second_shield:
		base *= SECOND_SHIELD_FACTOR
	return maxi(roundi(base), 100)


## Maximum alive called adds during a shield: 8 + 3 per living player, capped at 32.
static func max_called_alive(living_players: int) -> int:
	return mini(8 + 3 * maxi(living_players, 1), MAX_CALLED_CAP)


## Time between swarm batches (20% faster every 8 s, floored at 0.75 s).
static func swarm_interval(elapsed: float) -> float:
	var steps: float = floor(maxf(elapsed, 0.0) / SWARM_ACCEL_EVERY)
	return maxf(SWARM_BASE_INTERVAL / pow(SWARM_ACCEL_FACTOR, steps), MIN_SWARM_INTERVAL)


## Only the first 12 called enemies per fight grant any bounty or kill stacks.
static func grants_reward(called_so_far: int) -> bool:
	return called_so_far < REWARD_CAP_PER_FIGHT
