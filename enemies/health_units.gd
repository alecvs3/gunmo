class_name HealthUnits
extends RefCounted
## Pure helpers for scaling boss HP by player count (fixed at spawn) and packing/unpacking HP
## above 65,535 into EnemyNetState's u16 `health` field with zero extra network bytes.

const MAX_U16: int = 65535
## Boss HP multiplier by player count (1..8 players; 2P = 1.0 reference).
const BOSS_SCALE_BY_PLAYERS: Array[float] = [0.55, 1.0, 1.45, 1.95, 2.45, 2.95, 3.45, 3.95]


## Multiplier for a boss's max HP at `player_count` players (<= 0 returns 1.0).
static func boss_scale_for(player_count: int) -> float:
	if player_count <= 0:
		return 1.0
	if player_count <= BOSS_SCALE_BY_PLAYERS.size():
		return BOSS_SCALE_BY_PLAYERS[player_count - 1]
	var extra: int = player_count - BOSS_SCALE_BY_PLAYERS.size()
	return BOSS_SCALE_BY_PLAYERS[BOSS_SCALE_BY_PLAYERS.size() - 1] + 0.5 * extra


## Scales a base HP value by `scale` (at least 1 HP).
static func scaled_max_health(base_hp: int, scale: float) -> int:
	return maxi(roundi(float(base_hp) * maxf(scale, 0.01)), 1)


## How many HP each wire unit represents (1 for any enemy <= 65,535 max HP).
static func unit_size(max_hp: int) -> int:
	if max_hp <= MAX_U16:
		return 1
	return maxi(ceili(float(max_hp) / float(MAX_U16)), 1)


## Packs `hp` into 0..65535 units. Any living enemy (hp > 0) packs to at least 1 unit.
static func to_units(hp: int, max_hp: int) -> int:
	if hp <= 0:
		return 0
	var step: int = unit_size(max_hp)
	return clampi(ceili(float(hp) / float(step)), 1, MAX_U16)


## Unpacks wire `units` back into HP clamped to [0, max_hp].
static func from_units(units: int, max_hp: int) -> int:
	if units <= 0 or max_hp <= 0:
		return 0
	return clampi(units * unit_size(max_hp), 0, max_hp)
