class_name ComfortSettingsBox
extends VBoxContainer
## Audio bus sliders and comfort/accessibility toggles synced with GameSettings.comfort.

var _sliders: Dictionary[StringName, HSlider] = {}
var _checks: Dictionary[StringName, CheckBox] = {}


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	_add_heading("Audio")
	_add_slider(&"boss_cue", "Boss cues", GameSettings.set_boss_cue_volume)
	_add_slider(&"music", "Music", GameSettings.set_music_volume)
	_add_slider(&"world", "World SFX", GameSettings.set_world_volume)
	_add_slider(&"ui", "UI SFX", GameSettings.set_ui_volume)
	_add_heading("Comfort")
	_add_slider(&"screen_effects", "Screen effects", GameSettings.set_screen_effects)
	_add_slider(&"camera_shake", "Camera shake", GameSettings.set_camera_shake)
	_add_check(&"reduced_flash", "Reduced flash", GameSettings.set_reduced_flash)
	_add_check(&"reduced_darkness", "Reduced darkness", GameSettings.set_reduced_darkness)
	_add_check(
		&"high_contrast_danger", "High-contrast danger", GameSettings.set_high_contrast_danger
	)
	_add_check(&"captions", "Audio captions", GameSettings.set_captions)
	_add_check(&"monitor_safe_zoom", "Boss camera zoom", GameSettings.set_monitor_safe_zoom)
	_sync()
	GameSettings.comfort_changed.connect(_sync)


func _add_heading(title: String) -> void:
	var label := Label.new()
	label.text = title
	add_child(label)


func _add_slider(key: StringName, title: String, setter: Callable) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(120, 0)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(v: float) -> void: setter.call(v))
	row.add_child(label)
	row.add_child(slider)
	add_child(row)
	_sliders[key] = slider


func _add_check(key: StringName, title: String, setter: Callable) -> void:
	var check := CheckBox.new()
	check.text = title
	check.toggled.connect(func(on: bool) -> void: setter.call(on))
	add_child(check)
	_checks[key] = check


func _sync() -> void:
	var c: ComfortSettings = GameSettings.comfort
	_sliders[&"boss_cue"].set_value_no_signal(c.boss_cue_volume)
	_sliders[&"music"].set_value_no_signal(c.music_volume)
	_sliders[&"world"].set_value_no_signal(c.world_volume)
	_sliders[&"ui"].set_value_no_signal(c.ui_volume)
	_sliders[&"screen_effects"].set_value_no_signal(c.screen_effects)
	_sliders[&"camera_shake"].set_value_no_signal(c.camera_shake)
	_checks[&"reduced_flash"].set_pressed_no_signal(c.reduced_flash)
	_checks[&"reduced_darkness"].set_pressed_no_signal(c.reduced_darkness)
	_checks[&"high_contrast_danger"].set_pressed_no_signal(c.high_contrast_danger)
	_checks[&"captions"].set_pressed_no_signal(c.captions)
	_checks[&"monitor_safe_zoom"].set_pressed_no_signal(c.monitor_safe_zoom)
