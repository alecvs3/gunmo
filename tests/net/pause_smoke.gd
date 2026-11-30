extends "res://tests/net/smoke_script.gd"
## The host's pause over a real connection. Roles:
##   pausehost    walks, pauses, waits for a late joiner, checks nothing moved and no tick passed,
##                resumes, then pauses again and leaves
##   pauseclient  (lagged) checks it stops too, can't unpause, moves again on resume without a jump
##                or extra smoothing, and is unpaused when the host leaves
##   pauselate    joins while the match is paused: starts paused, sees the world, then plays
## Usage: -s res://tests/net/pause_smoke.gd -- <role> <port> [latency,jitter,loss%]

const WATCHDOG_SECONDS: float = 75.0
## When the late joiner joins (the host is paused well before and waits for it).
const LATE_SECONDS: float = 9.0
## A pause must not make the client smooth more than this many seconds extra.
const MAX_EXTRA_BUFFER: float = 0.03

var _net: Node
var _end_reason: String = ""


func _initialize() -> void:
	_boot("pausehost", 7799, WATCHDOG_SECONDS)


func _run() -> void:
	_net = root.get_node("NetworkManager")
	_net.session_ended.connect(func(reason: String) -> void: _end_reason = reason)
	if _args.size() > 2:
		var sim: PackedStringArray = _args[2].split(",")
		_net.configure_simulator(sim[0].to_int(), sim[1].to_int(), sim[2].to_float() / 100.0)
	match _role:
		"pausehost":
			await _run_host()
		"pauseclient":
			await _run_client()
		"pauselate":
			await _run_late()
	_finish("")


func _run_host() -> void:
	_check(_net.host(_port) == OK, "host() failed")
	await _wait_until(func() -> bool: return _net.peers.size() >= 2, 20.0)
	await create_timer(3.0).timeout
	var player: Node2D = _own_player()
	_script(player, 0.0, 0, Vector2.RIGHT)
	await create_timer(0.3).timeout
	_net.pause.set_paused(true)
	await physics_frame
	_check(paused, "the host did not pause")
	var tick: int = _net.clock.tick
	var place: Vector2 = player.position
	await _wait_until(func() -> bool: return _net.peers.size() >= 3, 20.0)
	_check(_net.peers.size() == 3, "nobody could join during the pause (%s)" % [_net.peers])
	await create_timer(3.0).timeout
	_check(_net.clock.tick == tick, "%d ticks passed while paused" % (_net.clock.tick - tick))
	_check(player.position == place, "the host's player moved while paused")
	_net.pause.set_paused(false)
	await create_timer(0.3).timeout
	_check(_net.clock.tick > tick, "no tick passed after resuming")
	_check(player.position != place, "the host's player is still stuck after resuming")
	_script(player, 0.0, 0)
	await create_timer(7.0).timeout
	_check(_net.peers.size() == 3, "someone dropped out (%s)" % [_net.peers])
	_net.pause.set_paused(true)
	await create_timer(1.0).timeout
	_net.leave()
	await create_timer(1.0).timeout
	_check(not paused, "the host is still paused after leaving")


func _run_client() -> void:
	await create_timer(0.5).timeout
	if not await _join_and_wait():
		return
	await create_timer(2.0).timeout
	var buffer: float = _net.clock.buffer_delay()
	await _wait_until(func() -> bool: return paused, 20.0)
	_check(paused, "never heard of the pause")
	var player: Node2D = _own_player()
	_net.pause.set_paused(false)
	_check(paused, "a client could unpause")
	await create_timer(0.5).timeout
	var place: Vector2 = player.position
	var drawn: float = _net.clock.server_tick_now()
	_script(player, 0.0, 0, Vector2.RIGHT)
	await create_timer(2.0).timeout
	_check(player.position == place, "our player moved while paused")
	var drift: float = absf(_net.clock.server_tick_now() - drawn)
	_info("the clock drifted %.2f ticks while paused" % drift)
	_check(drift < 3.0, "our clock ran on while paused (%.1f ticks)" % drift)
	await _check_resume(player, place, buffer)
	await _expect_unpaused_at_the_end()


func _check_resume(player: Node2D, place: Vector2, buffer: float) -> void:
	await _wait_until(func() -> bool: return not paused, 20.0)
	await create_timer(0.5).timeout
	_check(player.position.distance_to(place) > 20.0, "our player is stuck after resuming")
	var worst: float = 0.0
	for i in 15:
		worst = maxf(worst, _net.stats.prediction_error)
		await create_timer(0.1).timeout
	_script(player, 0.0, 0)
	await create_timer(1.0).timeout
	var latest: RefCounted = player.get_node("NetEntity").buffer.latest()
	var gap: float = player.position.distance_to(latest.position)
	var extra: float = _net.clock.buffer_delay() - buffer
	_info("worst correction %.2f px, gap %.2f px, extra smoothing %.3f s" % [worst, gap, extra])
	_check(worst < 10.0, "the resume jumped (%.1f px)" % worst)
	_check(gap < 2.0, "predicted position is %.1f px from the host's" % gap)
	_check(extra < MAX_EXTRA_BUFFER, "the pause counted as lag (%.0f ms)" % (extra * 1000.0))


func _run_late() -> void:
	await create_timer(LATE_SECONDS).timeout
	if not await _join_and_wait():
		return
	_check(paused, "joined a paused match without pausing")
	await create_timer(0.2).timeout
	var off: float = root.get_camera_2d().global_position.distance_to(_own_player().global_position)
	_check(off < 5.0, "the camera is %.0f px off our player while paused" % off)
	await _wait_until(func() -> bool: return not paused, 20.0)
	_check(not paused, "never resumed")
	var player: Node2D = _own_player()
	var place: Vector2 = player.position
	_script(player, 0.0, 0, Vector2.RIGHT)
	await create_timer(1.0).timeout
	_check(player.position.distance_to(place) > 20.0, "can't move after resuming")
	_script(player, 0.0, 0)
	await _expect_unpaused_at_the_end()


func _join_and_wait() -> bool:
	_check(_net.join("127.0.0.1", _port) == OK, "join() failed")
	var ready := func() -> bool: return _own_player() != null and _own_player().visible
	await _wait_until(ready, 10.0)
	_check(ready.call(), "never got our player")
	return ready.call()


## The host pauses again and leaves: the session ends and the menus must work.
func _expect_unpaused_at_the_end() -> void:
	await _wait_until(func() -> bool: return paused, 20.0)
	_check(paused, "never heard of the second pause")
	await _wait_until(func() -> bool: return not _end_reason.is_empty(), 20.0)
	_check(_end_reason.contains("closed"), "end reason '%s'" % _end_reason)
	_check(not paused, "still paused after the session ended")
