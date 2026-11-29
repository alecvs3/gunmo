class_name WaveVotes
extends RefCounted
## Host: tracks per-peer ready votes and early-call votes, counting bots once all humans agree.

var _ready_peers: Dictionary = {}
## Peers voting to call the next wave early (current wave only).
var _call_peers: Dictionary = {}


## Living players in `players`.
static func count_living(players: Array[Player]) -> int:
	var living: int = 0
	for player in players:
		if player.is_alive:
			living += 1
	return living


## Whether calling the next wave early is allowed right now.
static func can_call(
	active: bool, wave: int, total_waves: int, all_spawned: bool, last_wave: int
) -> bool:
	return EarlyCall.can_call(active, wave, total_waves, all_spawned, last_wave)


func clear_ready() -> void:
	_ready_peers.clear()


func clear_call() -> void:
	_call_peers.clear()


func forget(peer_id: int) -> void:
	_ready_peers.erase(peer_id)
	_call_peers.erase(peer_id)


func set_ready(peer_id: int, is_ready: bool) -> void:
	if is_ready:
		_ready_peers[peer_id] = true
	else:
		_ready_peers.erase(peer_id)


func set_call(peer_id: int, vote: bool, allowed: bool) -> void:
	if vote and allowed:
		_call_peers[peer_id] = true
	else:
		_call_peers.erase(peer_id)


## Bots are ready whenever every human is (they never hold a break up), but a lobby of bots
## alone waits for its timer.
func count_ready(players: Array[Player]) -> int:
	return _count_votes(players, _ready_peers)


## Players voting to call the next wave early (bots agree once all humans vote).
func count_call(players: Array[Player]) -> int:
	return _count_votes(players, _call_peers)


## Whether the early-call vote passes right now.
func early_call_passes(players: Array[Player], allowed: bool) -> bool:
	return allowed and EarlyCall.passes(_count_votes(players, _call_peers), players.size())


static func _count_votes(players: Array[Player], peers: Dictionary) -> int:
	var humans: int = 0
	var humans_in: int = 0
	var bots: int = 0
	for player in players:
		if player.is_bot:
			bots += 1
		else:
			humans += 1
			if peers.has(player.peer_id):
				humans_in += 1
	return WaveFlow.ready_with_bots(humans, humans_in, bots)
