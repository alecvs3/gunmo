class_name PetAuraSystem
extends RefCounted
## Host: aggregates non-stacking (MAX policy) team pet auras each tick and flushes them onto each
## player's loadout (predicted buffs, host damage bonus/multiplier, shop discount, HUD aura flags).

const AURA_BANKER: int = 1
const AURA_VANGUARD: int = 2
const AURA_WARDEN: int = 4
const AURA_ARCANIST: int = 8

## peer_id -> {fire, move, damage, damage_mult, shop_discount, flags}.
var _frame: Dictionary = {}


func begin_tick() -> void:
	_frame.clear()


func add_buff(
	peer_id: int,
	fire_rate: float = 0.0,
	move: float = 0.0,
	damage: float = 0.0,
	damage_mult: float = 1.0,
	shop_discount: float = 1.0,
	flag: int = 0
) -> void:
	var entry: Dictionary = _entry(peer_id)
	entry["fire"] = maxf(float(entry["fire"]), fire_rate)
	entry["move"] = maxf(float(entry["move"]), move)
	entry["damage"] = float(entry["damage"]) + damage
	entry["damage_mult"] = float(entry["damage_mult"]) * damage_mult
	entry["shop_discount"] = minf(float(entry["shop_discount"]), shop_discount)
	entry["flags"] = int(entry["flags"]) | flag


func flush(players: Array[Player]) -> void:
	for player in players:
		var entry: Dictionary = _frame.get(player.peer_id, {})
		var fire: float = float(entry.get("fire", 0.0))
		var move: float = float(entry.get("move", 0.0))
		var damage: float = float(entry.get("damage", 0.0))
		var mult: float = float(entry.get("damage_mult", 1.0))
		var discount: float = float(entry.get("shop_discount", 1.0))
		var flags: int = int(entry.get("flags", 0))
		var loadout: PlayerLoadout = player.get_loadout()
		loadout.set_buff_source(&"pet_aura", fire, move, damage)
		loadout.damage_multiplier = mult
		loadout.shop_discount_aura = discount
		loadout.aura_flags = flags
		player.damage_bonus = loadout.damage_bonus


func _entry(peer_id: int) -> Dictionary:
	if not _frame.has(peer_id):
		_frame[peer_id] = {
			"fire": 0.0,
			"move": 0.0,
			"damage": 0.0,
			"damage_mult": 1.0,
			"shop_discount": 1.0,
			"flags": 0,
		}
	return _frame[peer_id]
