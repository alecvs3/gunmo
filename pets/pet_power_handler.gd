class_name PetPowerHandler
extends RefCounted
## Base interface for host-only pet ability modules managed by PetPowers.
## Subclasses override only the hooks they need; defaults are no-ops.

const PET_HIT_ORIGIN: int = HitOrigin.Type.PET


func on_wave_started(_wave: int, _planned_health: int) -> void:
	pass


func on_wave_cleared(_players: Array[Player], _settings: MatchSettings, _wave: int) -> void:
	pass


func tick(_players: Array[Player], _now: int, _auras: PetAuraSystem) -> void:
	pass


func on_enemy_damaged(_source: Player, _enemy: ChaserEnemy, _amount: int, _now: int) -> void:
	pass


func on_enemy_killed(_killer: Player, _enemy: ChaserEnemy, _now: int) -> void:
	pass


func modify_bounty(
	_killer: Player, _players: Array[Player], _enemy: ChaserEnemy, base_bounty: int
) -> int:
	return base_bounty


func modify_interest(
	_player: Player,
	_players: Array[Player],
	_credits: int,
	_settings: MatchSettings,
	base_interest: int
) -> int:
	return base_interest


func bonus_wave_cores(_player: Player, _players: Array[Player], _wave: int) -> int:
	return 0


func bonus_boss_cores(_player: Player, _players: Array[Player]) -> int:
	return 0


func save_from_going_down(_player: Player, _players: Array[Player]) -> bool:
	return false


func clear() -> void:
	pass
