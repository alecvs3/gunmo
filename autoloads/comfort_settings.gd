class_name ComfortSettings
extends RefCounted
## Accessibility, screen-effect comfort, and audio bus volume preferences.
## Stored in user://settings.cfg alongside display settings (owned by GameSettings).
## These change only local visuals and audio, never gameplay timing, radii, or damage.

const MIN_VOLUME_DB: float = -80.0
const MUTE_THRESHOLD: float = 0.001

const BUS_MUSIC: StringName = &"Music"
const BUS_WORLD: StringName = &"World"
const BUS_BOSS_CUES: StringName = &"BossCues"
const BUS_UI: StringName = &"UI"

## Softens flashes, disables RGB split and lightning re-seeding, freezes Static, halves shake.
var reduced_flash: bool = false
## Scales full-screen visual effects (0.0 keeps icons and timers only, 1.0 full strength).
var screen_effects: float = 1.0
## Scales camera shake intensity (0.0 disables shake, 1.0 full strength).
var camera_shake: float = 1.0
## Raises Blackout sight radius and floor brightness on this client only.
var reduced_darkness: bool = false
## Doubles danger outline thickness for readability.
var high_contrast_danger: bool = false
## Shows short captions for important boss audio cues.
var captions: bool = true
## Allows subtle boss camera zoom effects (off disables Pull/break zoom).
var monitor_safe_zoom: bool = true

## Linear bus volumes in [0.0, 1.0].
var music_volume: float = 0.8
var world_volume: float = 1.0
var boss_cue_volume: float = 1.0
var ui_volume: float = 1.0


static func clamp_unit(value: Variant, fallback: float) -> float:
	if value is float or value is int:
		var num: float = float(value)
		if is_finite(num):
			return clampf(num, 0.0, 1.0)
	return fallback


static func volume_to_db(linear: float) -> float:
	var clamped: float = clampf(linear, 0.0, 1.0)
	if clamped <= MUTE_THRESHOLD:
		return MIN_VOLUME_DB
	return linear_to_db(clamped)


func load_from(file: ConfigFile) -> void:
	reduced_flash = file.get_value("comfort", "reduced_flash", false) == true
	screen_effects = clamp_unit(file.get_value("comfort", "screen_effects", 1.0), 1.0)
	camera_shake = clamp_unit(file.get_value("comfort", "camera_shake", 1.0), 1.0)
	reduced_darkness = file.get_value("comfort", "reduced_darkness", false) == true
	high_contrast_danger = file.get_value("comfort", "high_contrast_danger", false) == true
	captions = file.get_value("comfort", "captions", true) == true
	monitor_safe_zoom = file.get_value("comfort", "monitor_safe_zoom", true) == true
	music_volume = clamp_unit(file.get_value("audio", "music_volume", 0.8), 0.8)
	world_volume = clamp_unit(file.get_value("audio", "world_volume", 1.0), 1.0)
	boss_cue_volume = clamp_unit(file.get_value("audio", "boss_cue_volume", 1.0), 1.0)
	ui_volume = clamp_unit(file.get_value("audio", "ui_volume", 1.0), 1.0)


func save_to(file: ConfigFile) -> void:
	file.set_value("comfort", "reduced_flash", reduced_flash)
	file.set_value("comfort", "screen_effects", screen_effects)
	file.set_value("comfort", "camera_shake", camera_shake)
	file.set_value("comfort", "reduced_darkness", reduced_darkness)
	file.set_value("comfort", "high_contrast_danger", high_contrast_danger)
	file.set_value("comfort", "captions", captions)
	file.set_value("comfort", "monitor_safe_zoom", monitor_safe_zoom)
	file.set_value("audio", "music_volume", music_volume)
	file.set_value("audio", "world_volume", world_volume)
	file.set_value("audio", "boss_cue_volume", boss_cue_volume)
	file.set_value("audio", "ui_volume", ui_volume)


func apply_audio_buses() -> void:
	_apply_bus(BUS_MUSIC, music_volume)
	_apply_bus(BUS_WORLD, world_volume)
	_apply_bus(BUS_BOSS_CUES, boss_cue_volume)
	_apply_bus(BUS_UI, ui_volume)


func _apply_bus(bus_name: StringName, linear: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped: float = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= MUTE_THRESHOLD)
	AudioServer.set_bus_volume_db(idx, volume_to_db(clamped))
