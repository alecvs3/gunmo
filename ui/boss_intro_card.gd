class_name BossIntroCard
extends Control
## Non-blocking boss intro name card (3.4 s first time, 1.4 s on retry).
## Players keep full movement control while the card plays.

const FIRST_TIME_SECONDS: float = 3.4
const RETRY_SECONDS: float = 1.4

var _title: Label
var _subtitle: Label
var _left: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.offset_top = 48.0
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	box.add_child(_subtitle)
	add_child(box)
	hide()


func show_intro(boss_name: String, boss_subtitle: String, is_retry: bool = false) -> float:
	_title.text = boss_name.to_upper()
	_subtitle.text = boss_subtitle
	_left = RETRY_SECONDS if is_retry else FIRST_TIME_SECONDS
	show()
	return _left


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		hide()
