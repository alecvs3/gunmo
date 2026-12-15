class_name WavePath
extends RefCounted
## Host: the Path's part of a Waves match, applied to the players' loadouts. Pays Cores (wave
## cleared, boss killed, the solo bonus), resets break step budgets, and validates/applies
## REQUEST_PATH sub-ops (take, batch take, refund, respec).

const OP_TAKE: int = 0
const OP_TAKE_BATCH: int = 1
const OP_REFUND: int = 2
const OP_RESPEC_ALL: int = 3
const MAX_BATCH: int = 16


## Every player in the match gets the Cores for clearing `wave` (standing or not).
static func pay_wave(
	players: Array[Player], settings: MatchSettings, wave: int, powers: PetPowers = null
) -> void:
	var cores: int = PathRules.wave_cores(settings, wave, _solo(players))
	for player in players:
		var extra: int = powers.bonus_wave_cores(player, wave) if powers != null else 0
		var path: PathProgress = player.get_loadout().path
		path.cores = mini(path.cores + cores + extra, 255)


## A boss died: every player gets cores_per_boss plus their own Path's extra.
static func pay_boss(
	players: Array[Player], settings: MatchSettings, powers: PetPowers = null
) -> void:
	for player in players:
		var loadout: PlayerLoadout = player.get_loadout()
		var base: int = PathRules.boss_cores(settings, loadout.path_tree, loadout.path)
		var extra: int = powers.bonus_boss_cores(player) if powers != null else 0
		loadout.path.cores = mini(loadout.path.cores + base + extra, 255)


## A break began: reset each player's step counter for this break.
static func start_break(players: Array[Player]) -> void:
	for player in players:
		PathRules.start_break(player.get_loadout().path)


## Takes node `index` for `player` if the rules allow it; "" when taken, otherwise why not.
static func take(player: Player, index: int, in_break: bool, steps_per_break: int = 1) -> String:
	var loadout: PlayerLoadout = player.get_loadout()
	var problem: String = PathRules.check(
		loadout.path_tree, loadout.path, index, in_break, steps_per_break
	)
	if problem.is_empty():
		loadout.take_path_node(index, in_break, steps_per_break)
	return problem


static func encode_take(index: int) -> PackedByteArray:
	return PackedByteArray([OP_TAKE, index])


static func encode_batch(indices: PackedInt32Array) -> PackedByteArray:
	var count: int = mini(indices.size(), MAX_BATCH)
	var bytes := PackedByteArray()
	bytes.resize(2 + count)
	bytes[0] = OP_TAKE_BATCH
	bytes[1] = count
	for i in count:
		bytes[2 + i] = indices[i]
	return bytes


static func encode_refund(index: int) -> PackedByteArray:
	return PackedByteArray([OP_REFUND, index])


static func encode_respec_all() -> PackedByteArray:
	return PackedByteArray([OP_RESPEC_ALL])


## Decodes a REQUEST_PATH payload, or returns {} when malformed / out of range.
static func decode_request(data: PackedByteArray) -> Dictionary:
	if data.is_empty():
		return {}
	var op: int = data[0]
	if op == OP_TAKE or op == OP_REFUND:
		if data.size() != 2 or data[1] >= PathTree.MAX_NODES:
			return {}
		return {"op": op, "index": int(data[1])}
	if op == OP_RESPEC_ALL:
		return {"op": op} if data.size() == 1 else {}
	if op == OP_TAKE_BATCH:
		return _decode_batch(data)
	return {}


## Host: decodes and executes a REQUEST_PATH payload; "" when applied, otherwise why not.
static func handle_request(
	player: Player, data: PackedByteArray, in_break: bool, settings: MatchSettings
) -> String:
	var req: Dictionary = decode_request(data)
	if req.is_empty():
		return "Malformed Path request."
	var loadout: PlayerLoadout = player.get_loadout()
	var steps: int = PathRules.steps_limit(
		settings.path_steps_per_break, loadout.pet_mods.extra_path_steps
	)
	var op: int = req["op"]
	if op == OP_TAKE:
		return take(player, req["index"], in_break, steps)
	if op == OP_TAKE_BATCH:
		var indices: PackedInt32Array = req["indices"]
		var problem: String = PathRules.check_batch(
			loadout.path_tree, loadout.path, indices, in_break, steps
		)
		if problem.is_empty():
			loadout.take_path_batch(indices, in_break, steps)
		return problem
	if op == OP_REFUND:
		var idx: int = req["index"]
		var problem: String = PathRules.check_refund(
			loadout.path_tree, loadout.path, idx, in_break, settings.path_allow_respec
		)
		if problem.is_empty():
			loadout.refund_path_node(idx, in_break, settings.path_allow_respec)
		return problem
	return _handle_respec_all(loadout, in_break, settings)


static func _decode_batch(data: PackedByteArray) -> Dictionary:
	if data.size() < 3:
		return {}
	var count: int = data[1]
	if count < 1 or count > MAX_BATCH or data.size() != 2 + count:
		return {}
	var indices := PackedInt32Array()
	indices.resize(count)
	for i in count:
		var idx: int = data[2 + i]
		if idx >= PathTree.MAX_NODES:
			return {}
		indices[i] = idx
	return {"op": OP_TAKE_BATCH, "indices": indices}


static func _handle_respec_all(
	loadout: PlayerLoadout, in_break: bool, settings: MatchSettings
) -> String:
	if not settings.path_allow_respec:
		return "Respec is disabled."
	if not in_break:
		return "The Path opens between waves."
	if not loadout.respec_path(in_break, true, settings.path_respec_refund_ratio):
		return "Nothing to respec."
	return ""


static func _solo(players: Array[Player]) -> bool:
	var humans: int = 0
	for player in players:
		if not player.is_bot:
			humans += 1
	return PathRules.is_solo(humans, players.size() - humans)
