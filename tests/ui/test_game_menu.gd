extends GutTest
## The Esc menu's pause. Tests never await while paused: the test runner would stop too.

const TEST_PATH: String = "user://test_game_menu.cfg"

var _real_path: String = ""
var _real_choice: bool = true


func before_each() -> void:
	_real_path = GameSettings.settings_path
	_real_choice = GameSettings.pause_on_escape
	GameSettings.settings_path = TEST_PATH
	GameSettings.pause_on_escape = true
	NetworkManager.state = NetworkManager.State.HOSTING


func after_each() -> void:
	NetworkManager.pause.reset()
	NetworkManager.state = NetworkManager.State.OFFLINE
	NetworkManager.is_dedicated = false
	GameSettings.settings_path = _real_path
	GameSettings.pause_on_escape = _real_choice
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _menu() -> GameMenu:
	var menu: GameMenu = load("res://ui/game_menu.tscn").instantiate()
	add_child_autofree(menu)
	return menu


func _escape() -> InputEventAction:
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	return event


func test_escape_pauses_and_escape_again_resumes() -> void:
	var menu: GameMenu = _menu()
	menu._unhandled_input(_escape())
	assert_true(get_tree().paused, "ticked by default")
	assert_true(menu.can_process(), "the menu works while paused")
	assert_true((menu.get_node("%PauseCheck") as CheckBox).button_pressed)
	menu._unhandled_input(_escape())
	assert_false(get_tree().paused)
	assert_false(menu.visible)


func test_resume_button_resumes() -> void:
	var menu: GameMenu = _menu()
	menu.open()
	(menu.get_node("%ResumeButton") as Button).pressed.emit()
	assert_false(get_tree().paused)


func test_unticking_resumes_and_is_remembered() -> void:
	var menu: GameMenu = _menu()
	menu.open()
	var check := menu.get_node("%PauseCheck") as CheckBox
	check.button_pressed = false
	assert_false(get_tree().paused, "resumes at once")
	assert_true(menu.visible, "the menu stays open")
	menu.close()
	menu.open()
	assert_false(get_tree().paused, "the choice is kept")
	check.button_pressed = true
	assert_true(get_tree().paused)


func test_a_client_gets_no_pause_option() -> void:
	NetworkManager.state = NetworkManager.State.CONNECTED
	var menu: GameMenu = _menu()
	menu.open()
	assert_false(get_tree().paused)
	assert_false((menu.get_node("%PauseCheck") as CheckBox).visible)


func test_a_client_closing_its_menu_does_not_end_the_hosts_pause() -> void:
	NetworkManager.state = NetworkManager.State.CONNECTED
	var menu: GameMenu = _menu()
	NetworkManager.channel.event_received.emit(MatchPause.TOPIC, MatchPause.encode(true))
	menu.open()
	menu.close()
	assert_true(get_tree().paused)


func test_the_session_ending_unpauses_and_closes() -> void:
	var menu: GameMenu = _menu()
	menu.open()
	NetworkManager._end_session("test")
	assert_false(get_tree().paused)
	assert_false(menu.visible)


func test_title_says_what_happens() -> void:
	assert_string_contains(GameMenu.title_text(false, true), "keeps running")
	assert_eq(GameMenu.title_text(true, true), "Game paused for everyone")
	assert_eq(GameMenu.title_text(true, false), "Paused by the host")


func test_banner_shows_while_paused_unless_the_menu_is_open() -> void:
	var menu: GameMenu = _menu()
	var banner := PauseBanner.new()
	add_child_autofree(banner)
	banner._process(0.0)
	assert_false(banner.visible)
	NetworkManager.pause.set_paused(true)
	banner._process(0.0)
	assert_true(banner.visible)
	menu.open()
	banner._process(0.0)
	assert_false(banner.visible)
