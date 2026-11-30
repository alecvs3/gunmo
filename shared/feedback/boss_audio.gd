class_name BossAudio
extends Node
## Client-side boss audio controller: implements Strike's signature 0.4 s silence drop
## (tweens Music, World, and UI to -60 dB in 60 ms at t=1.6 s while leaving BossCues open,
## then restores user bus volumes in 20 ms at t=2.0 s under the thunder).

const SILENCE_DB: float = -60.0
const DIP_SECONDS: float = 0.06
const RESTORE_SECONDS: float = 0.02
const DUCKED_BUSES: Array[StringName] = [&"Music", &"World", &"UI"]

var _silence_active: bool = false
var _tween: Tween


func is_silence_active() -> bool:
	return _silence_active


func start_strike_silence() -> void:
	_silence_active = true
	_kill_tween()
	if not is_inside_tree():
		_set_buses_db(SILENCE_DB)
		return
	_tween = create_tween()
	_tween.set_parallel(true)
	for bus in DUCKED_BUSES:
		var idx: int = AudioServer.get_bus_index(bus)
		if idx == -1:
			continue
		var start_db: float = AudioServer.get_bus_volume_db(idx)
		_tween.tween_method(
			func(db: float) -> void: AudioServer.set_bus_volume_db(idx, db),
			start_db,
			SILENCE_DB,
			DIP_SECONDS
		)


func restore_buses() -> void:
	_silence_active = false
	_kill_tween()
	if GameSettings != null:
		GameSettings.comfort.apply_audio_buses()
		return
	_set_buses_db(0.0)


func _set_buses_db(db: float) -> void:
	for bus in DUCKED_BUSES:
		var idx: int = AudioServer.get_bus_index(bus)
		if idx != -1:
			AudioServer.set_bus_volume_db(idx, db)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
