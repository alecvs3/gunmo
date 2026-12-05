class_name MainMenu
extends Control
## Name, mode, map, bots, Host / Join / Cancel / Quit. Only talks to NetworkManager and
## GameSettings; main.gd asks it for the chosen match when hosting starts, hides it once a
## session starts and shows it again with the reason when one ends.

const DEFAULT_ADDRESS: String = "127.0.0.1"
const MAPS_FOLDER: String = "res://levels/data"
## What the host can pick. `bots`: the mode fills empty slots with bots. `maps`: the MapData
## flag a map needs to be offered for it.
const MODES: Array[Dictionary] = [
	{
		"name": "Waves (co-op)",
		"match": "res://modes/data/default_match.tres",
		"bots": true,
		"maps": "supports_waves"
	},
	{
		"name": "Gun Game",
		"match": "res://modes/data/gun_game_match.tres",
		"bots": true,
		"maps": "supports_gun_game"
	},
	{
		"name": "Rehearsal: The Foster (W10)",
		"match": "res://modes/data/default_match.tres",
		"bots": true,
		"maps": "supports_waves",
		"rehearsal_boss": 1,
	},
	{
		"name": "Rehearsal: The Listener (W20)",
		"match": "res://modes/data/default_match.tres",
		"bots": true,
		"maps": "supports_waves",
		"rehearsal_boss": 2,
	},
	{
		"name": "Rehearsal: The Understudy (W25)",
		"match": "res://modes/data/default_match.tres",
		"bots": true,
		"maps": "supports_waves",
		"rehearsal_boss": 3,
	},
]

@onready var _ip_edit: LineEdit = %IpEdit
@onready var _port_edit: LineEdit = %PortEdit
@onready var _status_label: Label = %StatusLabel
@onready var _host_button: Button = %HostButton
@onready var _join_button: Button = %JoinButton
@onready var _cancel_button: Button = %CancelButton
@onready var _name_edit: LineEdit = %NameEdit
@onready var _mode_select: OptionButton = %ModeSelect
@onready var _bots_spin: SpinBox = %BotsSpin
@onready var _map_select: OptionButton = %MapSelect


func _ready() -> void:
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_cancel_button.pressed.connect(NetworkManager.cancel_join)
	%QuitButton.pressed.connect(get_tree().quit)
	NetworkManager.joined_host.connect(_set_joining.bind(false))
	NetworkManager.join_failed.connect(_set_joining.bind(false).unbind(1))
	_port_edit.text = str(NetworkManager.config.default_port)
	_name_edit.text = GameSettings.player_name
	for mode: Dictionary in MODES:
		_mode_select.add_item(mode["name"])
	_mode_select.item_selected.connect(_on_mode_selected)
	_on_mode_selected(_mode_select.selected)
	_set_joining(false)


## Every map (sorted by file) whose `flag` (supports_waves or supports_gun_game) is on and that
## is shown in the menu (MapData.in_menu).
static func maps_for(flag: String) -> Array[MapData]:
	var found: Array[MapData] = []
	for resource in ContentRegistry.load_all(MAPS_FOLDER):
		var map := resource as MapData
		if map != null and map.in_menu and map.get(flag):
			found.append(map)
	return found


## The host's choice: a copy of the mode's match settings with the menu's map and bot count.
func chosen_match() -> MatchSettings:
	var mode: Dictionary = MODES[maxi(_mode_select.selected, 0)]
	var settings: MatchSettings = (load(mode["match"]) as MatchSettings).duplicate()
	if _map_select.selected >= 0:
		settings.map = _map_select.get_selected_metadata() as MapData
	if mode["bots"]:
		settings.bot_fill_to = roundi(_bots_spin.value)
	var rehearsal_id: int = int(mode.get("rehearsal_boss", 0))
	if rehearsal_id > 0:
		settings.rehearsal_boss_id = rehearsal_id
		settings.path_steps_per_break = 0
	return settings


func show_status(message: String) -> void:
	_status_label.text = message


## Used by launch args; same as filling in the fields and clicking.
func host_on(port: int) -> void:
	_port_edit.text = str(port)
	_on_host_pressed()


func join_at(address: String, port: int) -> void:
	_ip_edit.text = address
	_port_edit.text = str(port)
	_on_join_pressed()


func _on_host_pressed() -> void:
	_use_name()
	var port: int = _read_port()
	var err: Error = NetworkManager.host(port)
	if err != OK:
		show_status("Could not host on port %d (%s)." % [port, error_string(err)])


func _on_join_pressed() -> void:
	_use_name()
	var address: String = _ip_edit.text.strip_edges()
	if address.is_empty():
		address = DEFAULT_ADDRESS
	var port: int = _read_port()
	var err: Error = NetworkManager.join(address, port)
	if err != OK:
		show_status("Could not join %s:%d (%s)." % [address, port, error_string(err)])
		return
	_set_joining(true)
	show_status("Connecting to %s:%d..." % [address, port])


func _use_name() -> void:
	GameSettings.set_player_name(_name_edit.text)
	NetworkManager.set_local_name(GameSettings.player_name)


## Shows the bot row for modes with bots, starting at the mode's own bot_fill_to (Waves 0).
func _on_mode_selected(index: int) -> void:
	var mode: Dictionary = MODES[maxi(index, 0)]
	_fill_maps(mode)
	%BotsRow.visible = mode["bots"]
	if mode["bots"]:
		_bots_spin.value = (load(mode["match"]) as MatchSettings).bot_fill_to


## Offers the mode's maps. Keeps the picked map if this mode has it too, else the mode's own
## (or the first offered one when the mode's own map is hidden from the menu).
func _fill_maps(mode: Dictionary) -> void:
	var wanted: MapData = (load(mode["match"]) as MatchSettings).map
	var maps: Array[MapData] = maps_for(mode["maps"])
	if _map_select.selected >= 0:
		var picked := _map_select.get_selected_metadata() as MapData
		if maps.has(picked):
			wanted = picked
	if not maps.has(wanted) and not maps.is_empty():
		wanted = maps[0]
	_map_select.clear()
	for map in maps:
		_map_select.add_item("Map: " + map.display_name)
		_map_select.set_item_metadata(_map_select.item_count - 1, map)
	_map_select.select(maps.find(wanted))


func _set_joining(joining: bool) -> void:
	_host_button.disabled = joining
	_join_button.disabled = joining
	_cancel_button.visible = joining


func _read_port() -> int:
	var text: String = _port_edit.text.strip_edges()
	if text.is_valid_int() and text.to_int() > 0 and text.to_int() <= 65535:
		return text.to_int()
	_port_edit.text = str(NetworkManager.config.default_port)
	return NetworkManager.config.default_port
