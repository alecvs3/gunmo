class_name HealerPowers
extends PetPowerHandler
## Host: The Warden (Healer) abilities — Mending Pulse with Aegis overheal, Wave's End carry-over,
## T3 Aegis Conduit offense aura, Fork A Blood Siphon / Fork B Bastion Link, T4 Sanctuary Dome,
## and T5 team-wide once-per-wave Seraphim Protocol cheat-death.

const PULSE_SECONDS: float = 8.0
const SANCTUARY_SECONDS: float = 16.0
const AEGIS_CAP_SHARE: float = 0.35
const BLOOD_SIPHON_CAP: float = 0.75

var _level: Level
var _dealt: int = 0
var _wave_health: int = 0
var _mended: Dictionary = {}
var _guarded: Dictionary = {}
var _siphoned: Dictionary = {}
var _pulse_ready: Dictionary = {}
var _sanctuary_ready: Dictionary = {}
## peer_id -> tick until Seraphim +50% damage boost ends.
var _seraphim_until: Dictionary = {}


func _init(level: Level) -> void:
	_level = level


static func healer_of(player: Player) -> Array:
	if player == null:
		return [null, 0, 0]
	var loadout: PlayerLoadout = player.get_loadout()
	var data := loadout.pet() as HealerData
	return [data, loadout.pet_tier if data != null else 0, loadout.pet_branch]


static func show_heal(player: Player) -> void:
	PetEffects.broadcast(
		PetEffects.Kind.HEAL, PackedVector2Array([player.global_position]), 0.0, 0.7
	)


func on_wave_started(_wave: int, planned_health: int) -> void:
	_dealt = 0
	_wave_health = planned_health
	_mended.clear()
	_guarded.clear()
	_siphoned.clear()


func tick(players: Array[Player], now: int, auras: PetAuraSystem) -> void:
	var has_conduit: bool = _any_tier_at_least(players, HealerRules.TRIAGE)
	for player in players:
		_apply_aegis_aura(player, has_conduit, now, auras)
		var info: Array = healer_of(player)
		if info[0] == null or not player.is_alive:
			continue
		_tick_pulse(player, info[0], info[1], info[2], players, now)
		if int(info[1]) >= HealerRules.SIPHON:
			_tick_sanctuary(player, info[0], players, now)


func _apply_aegis_aura(player: Player, has_conduit: bool, now: int, auras: PetAuraSystem) -> void:
	var dmg: float = 0.0
	var move: float = 0.0
	var flag: int = 0
	if has_conduit and player.get_loadout().health.shield > 0:
		dmg += 0.25
		move += 0.10
		flag = PetAuraSystem.AURA_WARDEN
	if now < int(_seraphim_until.get(player.peer_id, 0)):
		dmg += 0.50
		flag = PetAuraSystem.AURA_WARDEN
	if dmg > 0.0 or move > 0.0 or flag != 0:
		auras.add_buff(player.peer_id, 0.0, move, dmg, 1.0, 1.0, flag)


func on_wave_cleared(players: Array[Player], _settings: MatchSettings, _wave: int) -> void:
	var share: float = 0.0
	for player in players:
		var info: Array = healer_of(player)
		if info[0] != null:
			var mods: PathModifiers = player.get_loadout().path_mods
			var scaled: float = (
				HealerRules.wave_end_share(info[0], info[1]) * mods.pet_heal_multiplier
			)
			share = maxf(share, scaled)
	if share <= 0.0:
		return
	for player in players:
		if player.is_alive:
			_heal_with_aegis(
				player, HealerRules.amount(share, player.max_health()), AEGIS_CAP_SHARE
			)
			show_heal(player)


func save_from_going_down(player: Player, players: Array[Player]) -> bool:
	if _guarded.has(player.peer_id):
		return false
	var saver: HealerData = _team_guardian(player, players)
	if saver == null:
		return false
	_guarded[player.peer_id] = true
	player.revive_here(saver.guardian_share)
	var hc: HealthComponent = player.get_loadout().health
	hc.add_shield(roundi(player.max_health() * AEGIS_CAP_SHARE), roundi(player.max_health() * 0.75))
	_seraphim_until[player.peer_id] = NetworkManager.clock.tick + roundi(6.0 * NetClock.tick_rate())
	show_heal(player)
	PetEffects.broadcast(
		PetEffects.Kind.SANCTUARY, PackedVector2Array([player.global_position]), 120.0, 0.75
	)
	return true


func on_enemy_damaged(source: Player, _enemy: ChaserEnemy, amount: int, _now: int) -> void:
	_dealt += amount
	_siphon(source, amount)
	var any_healer: HealerData = _healer_data_any()
	if any_healer != null and HealerRules.mending_ready(any_healer, _dealt, _wave_health):
		_mend_everyone()


func _siphon(player: Player, amount: int) -> void:
	var info: Array = healer_of(player)
	if info[0] == null or not player.is_alive:
		return
	var data: HealerData = info[0]
	var tier: int = info[1]
	var branch: int = info[2]
	if tier >= HealerRules.TRIAGE and branch == 0:
		var hc: HealthComponent = player.get_loadout().health
		var gain: int = maxi(roundi(amount * data.siphon_share), 1)
		hc.add_shield(gain, roundi(player.max_health() * BLOOD_SIPHON_CAP))
	var mods: PathModifiers = player.get_loadout().path_mods
	var healed: int = int(_siphoned.get(player.peer_id, 0))
	var extra_cap: int = roundi(mods.siphon_cap_bonus * player.max_health())
	var heal: int = HealerRules.siphon_heal(
		data, tier, amount, maxi(healed - extra_cap, 0), player.max_health()
	)
	heal = roundi(heal * mods.pet_heal_multiplier)
	if heal > 0:
		_siphoned[player.peer_id] = healed + heal
		_heal_with_aegis(player, heal, AEGIS_CAP_SHARE)


func _mend_everyone() -> void:
	for player in _level.players():
		var info: Array = healer_of(player)
		if info[0] == null or _mended.has(player.peer_id) or not player.is_alive:
			continue
		var share: float = (
			HealerRules.mending_share(info[0], info[1])
			* player.get_loadout().path_mods.pet_heal_multiplier
		)
		if share > 0.0:
			_mended[player.peer_id] = true
			_heal_with_aegis(
				player, HealerRules.amount(share, player.max_health()), AEGIS_CAP_SHARE
			)
			show_heal(player)


func _tick_pulse(
	player: Player, data: HealerData, tier: int, branch: int, players: Array[Player], now: int
) -> void:
	if now < int(_pulse_ready.get(player.peer_id, 0)):
		return
	var cd: float = PULSE_SECONDS * player.get_loadout().path_mods.pet_cooldown_multiplier
	_pulse_ready[player.peer_id] = now + roundi(cd * NetClock.tick_rate())
	var share: float = HealerRules.mending_share(data, tier) * 0.7
	_heal_with_aegis(player, HealerRules.amount(share, player.max_health()), AEGIS_CAP_SHARE)
	if tier >= HealerRules.TRIAGE and branch == 1:
		var lowest: Player = _lowest_ally(player, players)
		if lowest != null:
			_heal_with_aegis(
				lowest, HealerRules.amount(share, lowest.max_health()), AEGIS_CAP_SHARE
			)
			show_heal(lowest)


func _tick_sanctuary(player: Player, _data: HealerData, players: Array[Player], now: int) -> void:
	if now < int(_sanctuary_ready.get(player.peer_id, 0)):
		return
	var cd: float = SANCTUARY_SECONDS * player.get_loadout().path_mods.pet_cooldown_multiplier
	_sanctuary_ready[player.peer_id] = now + roundi(cd * NetClock.tick_rate())
	for ally in players:
		if ally.is_alive and ally.global_position.distance_to(player.global_position) <= 260.0:
			var hc: HealthComponent = ally.get_loadout().health
			hc.add_shield(roundi(ally.max_health() * 0.25), roundi(ally.max_health() * 0.60))
	PetEffects.broadcast(
		PetEffects.Kind.SANCTUARY, PackedVector2Array([player.global_position]), 220.0, 1.2
	)


func _heal_with_aegis(player: Player, amount: int, cap_share: float) -> void:
	var hc: HealthComponent = player.get_loadout().health
	var missing: int = maxi(hc.max_health - hc.current_health, 0)
	if missing > 0:
		player.heal(mini(amount, missing))
	var excess: int = amount - missing
	if excess > 0:
		hc.add_shield(excess, roundi(hc.max_health * cap_share))


func _team_guardian(player: Player, players: Array[Player]) -> HealerData:
	var own: Array = healer_of(player)
	if own[0] != null and int(own[1]) >= HealerRules.GUARDIAN:
		return own[0]
	for ally in players:
		if not ally.is_alive:
			continue
		var info: Array = healer_of(ally)
		if info[0] != null and int(info[1]) >= HealerRules.GUARDIAN:
			return info[0]
	return null


func _lowest_ally(owner: Player, players: Array[Player]) -> Player:
	var best: Player = null
	var best_ratio: float = 2.0
	for ally in players:
		if ally == owner or not ally.is_alive:
			continue
		var ratio: float = (
			float(ally.get_loadout().health.current_health) / float(maxi(ally.max_health(), 1))
		)
		if ratio < best_ratio:
			best_ratio = ratio
			best = ally
	return best


func _any_tier_at_least(players: Array[Player], min_tier: int) -> bool:
	for player in players:
		var info: Array = healer_of(player)
		if info[0] != null and int(info[1]) >= min_tier:
			return true
	return false


func _healer_data_any() -> HealerData:
	for player in _level.players():
		var info: Array = healer_of(player)
		if info[0] != null:
			return info[0]
	return null
