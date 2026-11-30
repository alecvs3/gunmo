extends GutTest
## Who may pause, and what stops. Never await while paused: the test runner would stop too.


func after_each() -> void:
	NetworkManager.pause.reset()
	NetworkManager.state = NetworkManager.State.OFFLINE
	NetworkManager.is_dedicated = false


func _event(data: PackedByteArray, topic: int = MatchPause.TOPIC) -> void:
	NetworkManager.channel.event_received.emit(topic, data)


func test_only_a_playing_host_may_pause() -> void:
	assert_true(MatchPause.may_pause(true, false))
	assert_false(MatchPause.may_pause(true, true), "dedicated server")
	assert_false(MatchPause.may_pause(false, false), "client")


func test_set_paused_is_refused_off_the_host() -> void:
	for state: NetworkManager.State in [
		NetworkManager.State.OFFLINE, NetworkManager.State.JOINING, NetworkManager.State.CONNECTED
	]:
		NetworkManager.state = state
		NetworkManager.pause.set_paused(true)
		assert_false(get_tree().paused, "state %d" % state)


func test_a_client_follows_the_host() -> void:
	NetworkManager.state = NetworkManager.State.CONNECTED
	_event(MatchPause.encode(true))
	assert_true(get_tree().paused)
	NetworkManager.pause.set_paused(false)
	assert_true(get_tree().paused, "a client can't resume")
	_event(MatchPause.encode(false))
	assert_false(get_tree().paused)


func test_bad_or_foreign_events_are_ignored() -> void:
	NetworkManager.state = NetworkManager.State.CONNECTED
	_event(PackedByteArray())
	_event(PackedByteArray([1, 1]))
	_event(MatchPause.encode(true), MatchPause.TOPIC + 1)
	assert_false(get_tree().paused)
	NetworkManager.state = NetworkManager.State.OFFLINE
	_event(MatchPause.encode(true))
	assert_false(get_tree().paused, "not in a session")


func test_changes_are_announced_once() -> void:
	NetworkManager.state = NetworkManager.State.HOSTING
	watch_signals(NetworkManager.pause)
	NetworkManager.pause.set_paused(true)
	NetworkManager.pause.set_paused(true)
	assert_signal_emit_count(NetworkManager.pause, "changed", 1)


func test_shared_time_stops_but_the_connection_does_not() -> void:
	NetworkManager.state = NetworkManager.State.HOSTING
	NetworkManager.pause.set_paused(true)
	assert_false(NetworkManager.clock.can_process(), "clock")
	assert_false(NetworkManager.lag_compensator.can_process(), "lag compensator")
	assert_true(NetworkManager.channel.can_process(), "channel")
	assert_true(NetworkManager.replicator.can_process(), "replicator")
	assert_true(NetworkManager.ping.can_process(), "ping")
	assert_true(GameSettings.can_process(), "fullscreen keys")


func test_the_clock_forgets_arrivals_on_resume() -> void:
	NetworkManager.state = NetworkManager.State.HOSTING
	NetworkManager.clock.snapshot_jitter.observe(0.0, 0.0)
	NetworkManager.pause.set_paused(true)
	NetworkManager.pause.set_paused(false)
	assert_eq(NetworkManager.clock.snapshot_jitter.sample_count(), 0)


func test_the_backlog_after_a_pause_plays_at_one_per_tick() -> void:
	var queue := CommandQueue.new()
	for i in 6:
		queue.take_for_tick()  # saves up catch-up budget
	var commands: Array[InputCommand] = []
	for i in 8:
		var command := InputCommand.new()
		command.sequence = i
		commands.append(command)
	queue.push(commands, 1.0)
	queue.on_resumed()
	assert_eq(queue.jitter.sample_count(), 0)
	for i in 8:
		assert_eq(queue.take_for_tick().size(), 1, "tick %d" % i)
