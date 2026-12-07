extends GutTest
## Delta snapshots (#331): a host Sender and a client Receiver talking through
## SnapshotCodec packets, with loss, ack lag, joiners, old or missing baselines and the pause.
## Every state the client rebuilds must be byte for byte what the host captured.

const PEER: int = 5
const ENEMIES: int = 30

var _rng := RandomNumberGenerator.new()
var _positions: Array[Vector2] = []
var _sender: DeltaSnapshots.Sender
var _receiver: DeltaSnapshots.Receiver


func before_each() -> void:
	_rng.seed = 331
	_positions.clear()
	for i in ENEMIES:
		_positions.append(Vector2(_rng.randf_range(0, 2000), _rng.randf_range(0, 2000)))
	_sender = DeltaSnapshots.Sender.new()
	_receiver = DeltaSnapshots.Receiver.new()
	_receiver.history.capacity = _sender.history.capacity * 2


## One tick of the world: every enemy moves a little, some get hurt or turn; one player.
func _capture() -> Array[SnapshotCodec.Entry]:
	var entries: Array[SnapshotCodec.Entry] = []
	for i in ENEMIES:
		_positions[i] += Vector2(_rng.randf_range(-4, 4), _rng.randf_range(-4, 4))
		var state := EnemyNetState.new()
		state.position = _positions[i]
		state.health = 100 - (i % 7 if _rng.randf() < 0.02 else 0)
		state.facing = i * 8 + (1 if _rng.randf() < 0.06 else 0)
		entries.append(_encoded(SnapshotCodec.Entry.new(i + 10, NetKinds.ENEMY, state)))
	var player := PlayerNetState.new()
	player.position = _positions[0]
	player.health = 90
	entries.append(_encoded(SnapshotCodec.Entry.new(1, NetKinds.PLAYER, player, true)))
	return entries


static func _encoded(entry: SnapshotCodec.Entry) -> SnapshotCodec.Entry:
	entry.payload = entry.bytes()
	return entry


## The host's packets to PEER for this tick.
func _send(tick: int, entries: Array[SnapshotCodec.Entry], max_bytes: int = 1100) -> Array:
	_sender.remember(tick, entries)
	var offset: int = _sender.baseline_offset(PEER, tick)
	return SnapshotCodec.encode(tick, _sender.as_deltas(entries, tick, offset), max_bytes, offset)


## The client reads `packet`; checks every rebuilt entry against what the host captured.
func _read(packet: PackedByteArray, sent: Dictionary) -> int:
	var snapshot: Dictionary = SnapshotCodec.decode(packet)
	var expected: Dictionary = sent[snapshot["tick"]]
	var got: Array[SnapshotCodec.Entry] = _receiver.receive(snapshot)
	for entry in got:
		assert_eq(entry.payload, expected[entry.net_id], "entity %d byte-exact" % entry.net_id)
		assert_not_null(entry.state)
	return got.size()


static func _by_id(entries: Array[SnapshotCodec.Entry]) -> Dictionary:
	var out: Dictionary = {}
	for entry in entries:
		out[entry.net_id] = entry.payload
	return out


func test_states_arrive_byte_exact_through_loss_and_ack_lag() -> void:
	var sent: Dictionary = {}
	var acks_in_flight: Array[int] = []
	var bytes: int = 0
	for tick in range(1000, 1600):
		var entries: Array[SnapshotCodec.Entry] = _capture()
		sent[tick] = _by_id(entries)
		for packet: PackedByteArray in _send(tick, entries, 200):
			bytes += packet.size()
			if _rng.randf() >= 0.2:
				_read(packet, sent)
		acks_in_flight.append(_receiver.ack)
		if acks_in_flight.size() > 6:
			_sender.acks[PEER] = acks_in_flight.pop_front()
	assert_gt(_receiver.delta_parts, _receiver.whole_parts * 4, "mostly deltas")
	var whole_bytes: int = 600 * (ENEMIES * 12 + 4 + PlayerNetState.PUBLIC_SIZE)
	assert_lt(bytes, whole_bytes * 0.8, "deltas are much smaller than whole states")


func test_a_new_client_gets_whole_states_until_it_acks() -> void:
	var sent: Dictionary = {}
	var entries: Array[SnapshotCodec.Entry] = _capture()
	sent[1] = _by_id(entries)
	var packets: Array = _send(1, entries)
	assert_eq(SnapshotCodec.decode(packets[0])["baseline"], -1)
	assert_eq(_read(packets[0], sent), ENEMIES + 1)
	assert_eq(_receiver.ack, 1)
	_sender.acks[PEER] = _receiver.ack
	entries = _capture()
	sent[2] = _by_id(entries)
	packets = _send(2, entries)
	assert_eq(SnapshotCodec.decode(packets[0])["baseline"], 1, "now against what it has")
	assert_eq(_read(packets[0], sent), ENEMIES + 1)


func test_an_ack_older_than_the_history_gets_whole_states() -> void:
	for tick in range(1, 60):
		_sender.remember(tick, _capture())
	_sender.acks[PEER] = 59 - _sender.history.capacity
	assert_eq(_sender.baseline_offset(PEER, 59), 0)
	_sender.acks[PEER] = 59 - _sender.history.capacity + 1
	assert_eq(_sender.baseline_offset(PEER, 59), _sender.history.capacity - 1)
	_sender.acks[PEER] = 59
	assert_eq(_sender.baseline_offset(PEER, 59), 0, "never against the same tick (a pause)")
	_sender.acks[PEER] = 70
	assert_eq(_sender.baseline_offset(PEER, 59), 0, "never from the future")


func test_a_missing_baseline_drops_the_delta_and_asks_for_whole_states() -> void:
	var sent: Dictionary = {}
	for tick in range(1, 3):
		var entries: Array[SnapshotCodec.Entry] = _capture()
		sent[tick] = _by_id(entries)
		_send(tick, entries)
	_sender.acks[PEER] = 1  # the client never got tick 1
	var entries: Array[SnapshotCodec.Entry] = _capture()
	sent[3] = _by_id(entries)
	var packets: Array = _send(3, entries)
	assert_eq(_read(packets[0], sent), 0, "nothing to rebuild from")
	assert_eq(_receiver.ack, -1)
	_sender.acks[PEER] = _receiver.ack
	entries = _capture()
	sent[4] = _by_id(entries)
	assert_eq(_read(_send(4, entries)[0], sent), ENEMIES + 1, "whole again")


func test_a_split_snapshot_is_acked_only_with_every_part() -> void:
	var sent: Dictionary = {}
	var entries: Array[SnapshotCodec.Entry] = _capture()
	sent[1] = _by_id(entries)
	var packets: Array = _send(1, entries, 150)
	assert_gt(packets.size(), 2)
	for i in packets.size() - 1:
		_read(packets[i], sent)
	assert_eq(_receiver.ack, -1, "a part is missing")
	_read(packets[packets.size() - 1], sent)
	assert_eq(_receiver.ack, 1)


func test_the_pause_repeats_a_tick_safely() -> void:
	var sent: Dictionary = {}
	var entries: Array[SnapshotCodec.Entry] = _capture()
	sent[7] = _by_id(entries)
	for repeat in 3:
		_sender.acks[PEER] = _receiver.ack
		var packets: Array = _send(7, entries)
		assert_eq(SnapshotCodec.decode(packets[0])["baseline"], -1)
		assert_eq(_read(packets[0], sent), ENEMIES + 1)
	assert_eq(_receiver.ack, 7)


func test_turned_off_sends_whole_states() -> void:
	_sender.enabled = false
	_sender.remember(1, _capture())
	_sender.acks[PEER] = 1
	_sender.remember(2, _capture())
	assert_eq(_sender.baseline_offset(PEER, 2), 0)


func test_peers_that_left_are_forgotten() -> void:
	_sender.acks[PEER] = 3
	_sender.acks[9] = 3
	_sender.forget_peers_except(PackedInt32Array([9]))
	assert_false(_sender.acks.has(PEER))
	assert_true(_sender.acks.has(9))


func test_forms_and_kinds_never_stand_in_for_each_other() -> void:
	var public_key: int = SnapshotHistory.key_of(4, NetKinds.PLAYER, true)
	assert_ne(public_key, SnapshotHistory.key_of(4, NetKinds.PLAYER, false))
	assert_ne(public_key, SnapshotHistory.key_of(4, NetKinds.ENEMY, true))
	assert_ne(public_key, SnapshotHistory.key_of(5, NetKinds.PLAYER, true))
