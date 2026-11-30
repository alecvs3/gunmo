class_name GameMenu
extends Control
## In-match menu on Esc: Resume, settings or Leave. On the host it also pauses the match for
## everyone (MatchPause) unless "Pause the game for everyone" is unticked; closing it resumes.
## On a client the match keeps running underneath, unless the host paused it.

const GROUP: StringName = &"game_menu"

@onready var _leave_button: Button = %LeaveButton
@onready var _pause_check: CheckBox = %PauseCheck
@onready var _title: Label = %Title


## Works while the match is paused.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	hide()
	%ResumeButton.pressed.connect(close)
	_leave_button.pressed.connect(_on_leave_pressed)
	_pause_check.toggled.connect(_on_pause_toggled)
	NetworkManager.pause.changed.connect(_update_title.unbind(1))
	NetworkManager.session_ended.connect(hide.unbind(1))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and NetworkManager.is_online():
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


## Whether the menu is on screen (the pause banner makes way for it).
static func is_open(tree: SceneTree) -> bool:
	var menu := tree.get_first_node_in_group(GROUP) as GameMenu
	return menu != null and menu.visible


static func title_text(paused: bool, is_host: bool) -> String:
	if not paused:
		return "Menu (the match keeps running)"
	return "Game paused for everyone" if is_host else "Paused by the host"


func open() -> void:
	_leave_button.text = "End match for everyone" if NetworkManager.is_host() else "Leave match"
	_pause_check.visible = NetworkManager.pause.can_pause()
	_pause_check.set_pressed_no_signal(GameSettings.pause_on_escape)
	NetworkManager.pause.set_paused(GameSettings.pause_on_escape)
	_update_title()
	show()


func close() -> void:
	hide()
	NetworkManager.pause.set_paused(false)


func _update_title() -> void:
	_title.text = title_text(NetworkManager.pause.is_paused(), NetworkManager.is_host())


func _on_pause_toggled(on: bool) -> void:
	GameSettings.set_pause_on_escape(on)
	NetworkManager.pause.set_paused(on)


func _on_leave_pressed() -> void:
	close()
	NetworkManager.leave()
