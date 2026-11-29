class_name WavePlanner
extends RefCounted
## Host: owns the match seed, picks each wave's modifiers, builds the exact next-wave
## forecast (rebuilding it when the team size changes), and starts waves on WaveSpawner.

var modifier_mask: int = 0
## The next wave, shown in the lobby and breaks (null when none comes).
var forecast: WaveForecast = null

var _match_seed: int = 0
var _modifiers: ModifierCatalog = ModifierCatalog.load_default()


## Starts a new seeded match and builds the wave-1 forecast.
func reset(schedule: WaveSchedule, player_count: int) -> void:
	_match_seed = randi()
	modifier_mask = 0
	forecast_wave(schedule, 1, player_count)


## Works out wave `wave` ahead for the forecast (none past the last wave).
func forecast_wave(schedule: WaveSchedule, wave: int, player_count: int) -> void:
	forecast = null
	if wave <= schedule.total_waves:
		forecast = WaveForecast.of(
			schedule, DifficultyModel.load_default(), _modifiers, _match_seed, wave, player_count
		)


## Someone joined or left while waiting: the next wave scales with the team, so rebuild the
## forecast so it stays exact.
func keep_forecast_current(schedule: WaveSchedule, waiting: bool, player_count: int) -> void:
	if waiting and forecast != null and forecast.players != player_count:
		forecast_wave(schedule, forecast.wave, player_count)


## Picks wave `wave`'s modifiers and seed and hands the wave to `spawner`.
func launch_wave(spawner: WaveSpawner, level: Level, schedule: WaveSchedule, wave: int) -> void:
	modifier_mask = _modifiers.pick_for_wave(schedule, _match_seed, wave)
	var seed_value: int = WaveComposer.wave_seed(_match_seed, wave)
	var merged: WaveModifier = _modifiers.combined(modifier_mask)
	spawner.start_wave(
		level, schedule, wave, seed_value, modifier_mask, merged, level.players().size()
	)
