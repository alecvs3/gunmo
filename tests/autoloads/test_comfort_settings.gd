extends GutTest
## Audio bus layout auto-loading, ComfortSettings persistence/clamping, and UI sync.

const GameSettingsScript: GDScript = preload("res://autoloads/game_settings.gd")
const TEST_PATH: String = "user://test_comfort_settings.cfg"

var _real_path: String = ""
var _saved_bus_db: Dictionary[StringName, float] = {}
var _saved_bus_mute: Dictionary[StringName, bool] = {}


func before_each() -> void:
	_remove_test_file()
	_real_path = GameSettings.settings_path
	GameSettings.settings_path = TEST_PATH
	for bus in [&"Music", &"World", &"BossCues", &"UI"]:
		var idx: int = AudioServer.get_bus_index(bus)
		if idx != -1:
			_saved_bus_db[bus] = AudioServer.get_bus_volume_db(idx)
			_saved_bus_mute[bus] = AudioServer.is_bus_mute(idx)


func after_each() -> void:
	GameSettings.settings_path = _real_path
	for bus in _saved_bus_db:
		var idx: int = AudioServer.get_bus_index(bus)
		if idx != -1:
			AudioServer.set_bus_volume_db(idx, _saved_bus_db[bus])
			AudioServer.set_bus_mute(idx, _saved_bus_mute[bus])
	_remove_test_file()


func _remove_test_file() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _fresh_settings() -> Node:
	var settings: Node = GameSettingsScript.new()
	settings.settings_path = TEST_PATH
	add_child_autofree(settings)
	return settings


func test_default_bus_layout_loads_all_boss_buses() -> void:
	for bus in [&"Music", &"World", &"Guns", &"Adds", &"BossCues", &"UI"]:
		assert_ne(AudioServer.get_bus_index(bus), -1, "%s bus exists" % bus)
	assert_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Guns")), &"World")
	assert_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Adds")), &"World")
	assert_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(&"BossCues")), &"Master")
	assert_eq(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(&"BossCues")), 0)


func test_music_and_adds_sidechain_boss_cues() -> void:
	var music_idx: int = AudioServer.get_bus_index(&"Music")
	var music_fx := AudioServer.get_bus_effect(music_idx, 0) as AudioEffectCompressor
	assert_not_null(music_fx)
	assert_eq(music_fx.sidechain, &"BossCues")
	var adds_idx: int = AudioServer.get_bus_index(&"Adds")
	var adds_fx := AudioServer.get_bus_effect(adds_idx, 0) as AudioEffectCompressor
	assert_not_null(adds_fx)
	assert_eq(adds_fx.sidechain, &"BossCues")


func test_comfort_settings_persist_and_clamp() -> void:
	var settings: Node = _fresh_settings()
	settings.set_reduced_flash(true)
	settings.set_screen_effects(0.45)
	settings.set_camera_shake(2.5)
	settings.set_reduced_darkness(true)
	settings.set_high_contrast_danger(true)
	settings.set_captions(false)
	settings.set_monitor_safe_zoom(false)
	settings.set_music_volume(0.0)
	settings.set_boss_cue_volume(0.75)

	var reloaded: Node = _fresh_settings()
	var c: ComfortSettings = reloaded.comfort
	assert_true(c.reduced_flash)
	assert_almost_eq(c.screen_effects, 0.45, 0.001)
	assert_almost_eq(c.camera_shake, 1.0, 0.001, "clamped above 1")
	assert_true(c.reduced_darkness)
	assert_true(c.high_contrast_danger)
	assert_false(c.captions)
	assert_false(c.monitor_safe_zoom)
	assert_almost_eq(c.music_volume, 0.0, 0.001)
	assert_almost_eq(c.boss_cue_volume, 0.75, 0.001)


func test_bad_saved_values_fall_back() -> void:
	var settings: Node = _fresh_settings()
	settings._save_value("comfort", "screen_effects", "loud")
	settings._save_value("audio", "music_volume", NAN)
	var reloaded: Node = _fresh_settings()
	assert_almost_eq(reloaded.comfort.screen_effects, 1.0, 0.001)
	assert_almost_eq(reloaded.comfort.music_volume, 0.8, 0.001)


func test_audio_volume_updates_bus_and_mutes_at_zero() -> void:
	var settings: Node = _fresh_settings()
	settings.set_music_volume(0.0)
	var music_idx: int = AudioServer.get_bus_index(&"Music")
	assert_true(AudioServer.is_bus_mute(music_idx))
	settings.set_music_volume(0.5)
	assert_false(AudioServer.is_bus_mute(music_idx))
	assert_almost_eq(AudioServer.get_bus_volume_db(music_idx), linear_to_db(0.5), 0.05)


func test_comfort_settings_box_syncs_with_game_settings() -> void:
	var prev_flash: bool = GameSettings.comfort.reduced_flash
	var box := ComfortSettingsBox.new()
	add_child_autofree(box)
	GameSettings.set_reduced_flash(not prev_flash)
	assert_eq(box._checks[&"reduced_flash"].button_pressed, not prev_flash)
	GameSettings.set_reduced_flash(prev_flash)
