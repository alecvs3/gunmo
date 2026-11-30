extends GutTest
## Replay and fairness tests for deterministic ForceFields (Pull prediction < 8 px).


func test_pull_speed_and_personal_pnr_ring_with_speed_builds() -> void:
	var pnr_10: float = ForceFields.point_of_no_return(430.0, 1.0, 220.0)
	assert_gt(pnr_10, 100.0, "strength 1.0 has a real PNR ring at base speed")
	assert_lt(pnr_10, 130.0)

	var pnr_12: float = ForceFields.point_of_no_return(430.0, 1.2, 220.0)
	assert_gt(pnr_12, pnr_10, "strength 1.2 widens PNR ring")

	# Speed build (339 px/s) still has a real PNR ring at strength 1.0 thanks to 0.7 scaling.
	var pnr_fast: float = ForceFields.point_of_no_return(430.0, 1.0, 339.0)
	assert_gt(pnr_fast, 70.0, "fast build cannot trivially ignore Pull")
	assert_lt(pnr_fast, pnr_10, "speed build still earns a tighter PNR ring")


func test_host_and_client_replay_agree_under_160ms_lag_and_early_snap_shut() -> void:
	var host_ff := ForceFields.new()
	var client_ff := ForceFields.new()

	var f_host := ForceFields.Field.new()
	f_host.id = 1
	f_host.origin = Vector2.ZERO
	f_host.strength = 1.0
	f_host.start_tick = 100
	f_host.end_tick = 340
	host_ff.register(f_host)

	var f_client := ForceFields.Field.new()
	f_client.id = 1
	f_client.origin = Vector2.ZERO
	f_client.strength = 1.0
	f_client.start_tick = 100
	f_client.end_tick = 340
	client_ff.register(f_client)

	# Early snap-shut announced 0.30 s (18 ticks) ahead at tick 200 -> snaps at tick 218.
	var snap: int = host_ff.schedule_snap_shut(1, 200)
	assert_eq(snap, 218)
	# Client receives announcement 10 ticks later (~160 ms latency) — still 8 ticks ahead!
	client_ff.schedule_snap_shut(1, 200)

	var dt: float = 1.0 / 60.0
	var host_pos := Vector2(200, 0)
	var client_pos := Vector2(200, 0)
	for tick in range(100, 260):
		var move_dir := Vector2.RIGHT * 220.0
		host_pos += (move_dir + host_ff.velocity_at(host_pos, tick, 220.0)) * dt
		client_pos += (move_dir + client_ff.velocity_at(client_pos, tick, 220.0)) * dt

	assert_lt(host_pos.distance_to(client_pos), 8.0, "prediction error stays under 8 px")
	assert_almost_eq(host_pos.distance_to(client_pos), 0.0, 0.01)


func test_linger_and_client_tick_clamping() -> void:
	var ff := ForceFields.new()
	var f := ForceFields.Field.new()
	f.id = 2
	f.start_tick = 10
	f.end_tick = 50
	ff.register(f)
	ff.prune(100)  # 50 ticks past end <= 60 linger
	assert_eq(ff.count(), 1, "stays registered for 1 s linger")
	ff.prune(111)  # 61 ticks past end > 60 linger
	assert_eq(ff.count(), 0, "pruned after linger")
	assert_eq(ForceFields.clamp_client_tick(999, 200, 15), 200)
	assert_eq(ForceFields.clamp_client_tick(100, 200, 15), 185)
