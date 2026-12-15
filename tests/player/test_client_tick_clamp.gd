extends GutTest
## #345: the host clamps a remote player's client_tick before simulate() evaluates boss Pull
## fields with it, so a stale stamp can't dodge a pull.

var _clock: NetClock
var _saved_tick: int


func before_each() -> void:
	_clock = NetworkManager.clock
	_saved_tick = _clock.tick
	_clock.tick = 1000


func after_each() -> void:
	_clock.tick = _saved_tick


func test_stale_and_future_stamps_are_clamped() -> void:
	var lag: LagCompensator = NetworkManager.lag_compensator
	var oldest: float = 1000.0 - lag.max_rewind_ticks()
	var commands: Array[InputCommand] = [_command(0.0), _command(5000.0), _command(-1.0e9)]
	PlayerInputSource.clamp_client_ticks(commands, lag)
	assert_eq(commands[0].client_tick, oldest, "a stamp from before the boss: back to max_rewind")
	assert_eq(commands[1].client_tick, 1000.0, "never in the future")
	assert_eq(commands[2].client_tick, oldest)


func test_honest_stamps_are_unchanged() -> void:
	var lag: LagCompensator = NetworkManager.lag_compensator
	var commands: Array[InputCommand] = [_command(997.5), _command(1000.0)]
	PlayerInputSource.clamp_client_ticks(commands, lag)
	assert_eq(commands[0].client_tick, 997.5)
	assert_eq(commands[1].client_tick, 1000.0)


## The pull a stale stamp would have dodged applies once the stamp is clamped.
func test_clamped_stamp_feels_an_active_pull() -> void:
	var fields := ForceFields.new()
	var field := ForceFields.Field.new()
	field.id = 1
	field.origin = Vector2.ZERO
	field.start_tick = 900
	field.end_tick = 1100
	fields.register(field)
	var at := Vector2(200.0, 0.0)
	assert_eq(fields.velocity_at(at, 0, 220.0), Vector2.ZERO, "tick 0: no pull (the cheat)")
	var commands: Array[InputCommand] = [_command(0.0)]
	PlayerInputSource.clamp_client_ticks(commands, NetworkManager.lag_compensator)
	var tick: int = int(commands[0].client_tick)
	assert_true(fields.velocity_at(at, tick, 220.0).x < 0.0, "pulled towards the mouth")


func _command(client_tick: float) -> InputCommand:
	var command := InputCommand.new()
	command.client_tick = client_tick
	return command
