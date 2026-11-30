class_name PetPowers
extends Node
## Host only (Waves): thin dispatcher managing all five pet ability modules (Healer/Warden,
## Wizard/Arcanist, Soldier/Vanguard, Banker, Leviathan) and the non-stacking PetAuraSystem.
## Exposes economy, interest, Path Core, and cheat-death hooks for WaveMode, WaveEconomy, and
## WavePath.

var _level: Level
var _auras := PetAuraSystem.new()
var _handlers: Array[PetPowerHandler] = []
var _healer: HealerPowers
var _wizard: WizardPowers
var _soldier: SoldierPowers
var _banker: BankerPowers
var _leviathan: LeviathanPowers


func _init(level: Level) -> void:
	_level = level
	_healer = HealerPowers.new(level)
	_wizard = WizardPowers.new(level)
	_soldier = SoldierPowers.new(level)
	_banker = BankerPowers.new(level)
	_leviathan = LeviathanPowers.new(level)
	_handlers = [_healer, _wizard, _soldier, _banker, _leviathan]


static func healer_of(player: Player) -> Array:
	return HealerPowers.healer_of(player)


static func revive_speed(reviver: Player) -> float:
	var healer: Array = HealerPowers.healer_of(reviver)
	return HealerRules.revive_speed(healer[0], healer[1]) if healer[0] != null else 1.0


static func revive_bonus(reviver: Player) -> float:
	var healer: Array = HealerPowers.healer_of(reviver)
	return HealerRules.revive_bonus(healer[0], healer[1]) if healer[0] != null else 0.0


static func show_heal(player: Player) -> void:
	HealerPowers.show_heal(player)


func _ready() -> void:
	EventBus.enemy_damaged.connect(_on_enemy_damaged)
	EventBus.enemy_killed.connect(_on_enemy_killed)


func _physics_process(_delta: float) -> void:
	var players: Array[Player] = _level.players()
	var now: int = NetworkManager.clock.tick
	_auras.begin_tick()
	for handler in _handlers:
		handler.tick(players, now, _auras)
	_auras.flush(players)


func on_wave_started(planned_health: int, wave: int = 0) -> void:
	for handler in _handlers:
		handler.on_wave_started(wave, planned_health)
		handler.clear()


func on_wave_cleared(settings: MatchSettings = null, wave: int = 0) -> void:
	var players: Array[Player] = _level.players()
	for handler in _handlers:
		handler.on_wave_cleared(players, settings, wave)


func save_from_going_down(player: Player) -> bool:
	var players: Array[Player] = _level.players()
	for handler in _handlers:
		if handler.save_from_going_down(player, players):
			return true
	return false


func modify_bounty(killer: Player, enemy: ChaserEnemy, base_bounty: int) -> int:
	var players: Array[Player] = _level.players()
	var amount: int = base_bounty
	for handler in _handlers:
		amount = handler.modify_bounty(killer, players, enemy, amount)
	return amount


func modify_interest(
	player: Player, credits: int, settings: MatchSettings, base_interest: int
) -> int:
	var players: Array[Player] = _level.players()
	var amount: int = base_interest
	for handler in _handlers:
		amount = handler.modify_interest(player, players, credits, settings, amount)
	return amount


func bonus_wave_cores(player: Player, wave: int) -> int:
	var players: Array[Player] = _level.players()
	var total: int = 0
	for handler in _handlers:
		total += handler.bonus_wave_cores(player, players, wave)
	return total


func bonus_boss_cores(player: Player) -> int:
	var players: Array[Player] = _level.players()
	var total: int = 0
	for handler in _handlers:
		total += handler.bonus_boss_cores(player, players)
	return total


func _on_enemy_damaged(enemy: Node2D, amount: int, source_id: int) -> void:
	var source: Player = _level.player(source_id) if source_id != 0 else null
	if source == null:
		return
	var chaser := enemy as ChaserEnemy
	var now: int = NetworkManager.clock.tick
	for handler in _handlers:
		handler.on_enemy_damaged(source, chaser, amount, now)


func _on_enemy_killed(enemy: Node2D, killer_id: int) -> void:
	var killer: Player = _level.player(killer_id) if killer_id != 0 else null
	if killer == null:
		return
	var chaser := enemy as ChaserEnemy
	var now: int = NetworkManager.clock.tick
	for handler in _handlers:
		handler.on_enemy_killed(killer, chaser, now)
