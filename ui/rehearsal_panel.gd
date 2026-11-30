class_name RehearsalPanel
extends VBoxContainer
## Boss Rehearsal picker listing The Foster, The Listener, and The Understudy with preset
## credits/Cores and personal best clear times.

signal boss_selected(boss_id: int)

var records_path: String = BossRehearsal.DEFAULT_PATH


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	rebuild()


func rebuild() -> void:
	for child in get_children():
		child.queue_free()
	var title := Label.new()
	title.text = "Boss Rehearsal"
	add_child(title)
	for boss_id in [1, 2, 3]:
		var preset: Dictionary = BossRehearsal.preset_for(boss_id)
		var best: String = BossRehearsal.format_time(BossRehearsal.best_time(boss_id, records_path))
		var btn := Button.new()
		btn.text = (
			"%s (W%d · %d cr · %d Cores · Best %s)"
			% [preset["name"], preset["wave"], preset["credits"], preset["cores"], best]
		)
		btn.pressed.connect(func() -> void: boss_selected.emit(boss_id))
		add_child(btn)
