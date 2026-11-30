class_name SquadScaling
extends RefCounted
## Pure multiplayer scaling values (svals) for 1P/2P/3P/4P+ (2P = 1.0 reference),
## boss HP probe formula (L * D * 0.35 * boss_scale), and 6-act Wave 1-25 target strain curve.

const BOSS_UPTIME_SHARE: float = 0.35
const ENEMY_HP_BY_PLAYERS: Array[float] = [0.85, 1.00, 1.20, 1.40]
const ENEMY_DMG_BY_PLAYERS: Array[float] = [0.85, 1.00, 1.05, 1.10]
const WAVE_SCALE_BY_PLAYERS: Array[float] = [0.62, 1.00, 1.42, 1.85]
const MAX_ALIVE_BY_PLAYERS: Array[int] = [30, 40, 48, 56]
const SPAWN_INTERVAL_BY_PLAYERS: Array[float] = [1.15, 1.00, 0.88, 0.78]


static func enemy_hp_mult(players: int) -> float:
	var n: int = maxi(players, 1)
	if n <= ENEMY_HP_BY_PLAYERS.size():
		return ENEMY_HP_BY_PLAYERS[n - 1]
	return ENEMY_HP_BY_PLAYERS[ENEMY_HP_BY_PLAYERS.size() - 1] + 0.18 * float(n - 4)


static func enemy_damage_mult(players: int) -> float:
	var n: int = maxi(players, 1)
	if n <= ENEMY_DMG_BY_PLAYERS.size():
		return ENEMY_DMG_BY_PLAYERS[n - 1]
	return minf(ENEMY_DMG_BY_PLAYERS[ENEMY_DMG_BY_PLAYERS.size() - 1] + 0.04 * float(n - 4), 1.30)


static func wave_difficulty_scale(players: int) -> float:
	var n: int = maxi(players, 1)
	if n <= WAVE_SCALE_BY_PLAYERS.size():
		return WAVE_SCALE_BY_PLAYERS[n - 1]
	return WAVE_SCALE_BY_PLAYERS[WAVE_SCALE_BY_PLAYERS.size() - 1] + 0.38 * float(n - 4)


static func max_alive_cap(players: int) -> int:
	var n: int = maxi(players, 1)
	if n <= MAX_ALIVE_BY_PLAYERS.size():
		return MAX_ALIVE_BY_PLAYERS[n - 1]
	return mini(MAX_ALIVE_BY_PLAYERS[MAX_ALIVE_BY_PLAYERS.size() - 1] + 6 * (n - 4), 72)


## How many enemies may be alive at once: the team's cap (max_alive_cap), but never more than the
## schedule's own `max_alive` (a test or stress schedule keeps its limit). 0 players = the
## schedule's limit alone.
static func alive_cap(schedule_max_alive: int, players: int) -> int:
	if players <= 0:
		return schedule_max_alive
	return mini(max_alive_cap(players), schedule_max_alive)


static func spawn_interval_mult(players: int) -> float:
	var n: int = maxi(players, 1)
	if n <= SPAWN_INTERVAL_BY_PLAYERS.size():
		return SPAWN_INTERVAL_BY_PLAYERS[n - 1]
	return maxf(
		SPAWN_INTERVAL_BY_PLAYERS[SPAWN_INTERVAL_BY_PLAYERS.size() - 1] - 0.05 * float(n - 4), 0.60
	)


## Boss HP from probe measurement: target_length * measured_duo_dps * 0.35 * boss_scale_for(n).
static func boss_hp_from_probe(
	target_length_s: float, measured_duo_dps: float, players: int
) -> int:
	var duo_hp: float = (
		maxf(target_length_s, 10.0) * maxf(measured_duo_dps, 1.0) * BOSS_UPTIME_SHARE
	)
	return maxi(roundi(duo_hp * HealthUnits.boss_scale_for(players)), 100)


## 6-act psychological pacing strain target (band +/- 10; w1=-18, w10=-10, w20=+10, w25=+20).
static func target_strain_for_wave(wave: int) -> float:
	var w: int = clampi(wave, 1, 25)
	if w <= 4:
		return lerpf(-18.0, -16.0, float(w - 1) / 3.0)
	if w <= 9:
		return lerpf(-16.0, -10.0, float(w - 4) / 5.0)
	if w == 10:
		return -10.0
	if w == 11:
		return -16.0
	if w <= 15:
		return lerpf(-14.0, -8.0, float(w - 12) / 3.0)
	if w <= 20:
		return lerpf(-6.0, 10.0, float(w - 16) / 4.0)
	if w == 21:
		return -4.0
	return lerpf(0.0, 20.0, float(w - 22) / 3.0)
