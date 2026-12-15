class_name PlayerInputSource
extends Node
## Owner only: turns keys and mouse into one InputCommand per physics tick, and points the gun
## at the mouse every rendered frame, so aiming never waits for the network.
## Set `scripted` to drive the player without live input (the smoke test does; bots can too).

## Closer than this to the player, the mouse doesn't change the aim (avoids spinning).
const MIN_AIM_DISTANCE: float = 4.0

@export var pivot: Node2D
## The character picture: its barrel is turned to point at the mouse, not its head.
@export var look: PlayerLook

## When set, used instead of the keyboard and mouse (its sequence and view tick are ignored).
var scripted: InputCommand = null

var _sequence: int = 0
var _commands := CommandQueue.new()
## A mouse-wheel turn waiting for the next command (InputCommand.NEXT_SLOT / PREVIOUS_SLOT).
var _wheel_request: int = InputCommand.NO_SLOT


func _process(_delta: float) -> void:
	pivot.rotation = current_aim()


## Only reaches here when no menu took the event, so scrolling a menu doesn't switch guns.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("slot_next"):
		_wheel_request = InputCommand.NEXT_SLOT
	elif event.is_action_pressed("slot_previous"):
		_wheel_request = InputCommand.PREVIOUS_SLOT


func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED:
		_commands.on_resumed()


func configure_queue(config: NetworkConfig) -> void:
	_commands.configure(config)


func receive_commands(data: PackedByteArray) -> void:
	_commands.push(InputCommand.decode_batch(data), Time.get_ticks_usec() / 1000000.0)


func take_host_commands(player: Player, is_local_host: bool) -> Array[InputCommand]:
	if player.bot != null:
		_commands.push([player.bot.next_command()])
	elif is_local_host:
		_commands.push([next_command()])
	var taken: Array[InputCommand] = _commands.take_for_tick()
	if player.bot == null and not is_local_host:
		clamp_client_ticks(taken, NetworkManager.lag_compensator)
	return taken


## Host: a remote player's `client_tick` comes from the client, and simulate() uses it for boss
## Pull fields (ForceFields). Never in the future, never further back than max_rewind (the
## limit shots use), so a stale stamp can't dodge a pull. Honest stamps are always inside it.
static func clamp_client_ticks(commands: Array[InputCommand], lag: LagCompensator) -> void:
	for command in commands:
		command.client_tick = lag.clamped_tick(command.client_tick)


func report_remote_stats(peer_id: int, display_name: String) -> void:
	NetworkManager.stats.report_inputs(peer_id, display_name, _commands)


func current_aim() -> float:
	if scripted != null:
		return scripted.aim
	var offset: Vector2 = _mouse_world_position() - pivot.global_position
	if offset.length() <= MIN_AIM_DISTANCE:
		return pivot.rotation
	var side: float = look.muzzle_for(look.pose).y if look != null else 0.0
	return offset.angle() - barrel_correction(side, offset.length())


## How far to turn so a barrel `side` px beside the aim line passes through a point `distance`
## away (radians, subtracted from the angle to that point).
static func barrel_correction(side: float, distance: float) -> float:
	return asin(clampf(side / distance, -1.0, 1.0))


## The command for this tick, numbered and stamped with the tick we are looking at.
func next_command() -> InputCommand:
	var command := InputCommand.new()
	if scripted != null:
		command.move = scripted.move
		command.aim = scripted.aim
		command.buttons = scripted.buttons
	else:
		_read_live_input(command)
	_sequence += 1
	command.sequence = _sequence
	command.view_tick = NetworkManager.clock.render_tick()
	command.client_tick = NetworkManager.clock.server_tick_now()
	return command.sanitized()


func _read_live_input(command: InputCommand) -> void:
	command.move = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	command.aim = current_aim()
	var over_menu: bool = get_viewport().gui_get_hovered_control() != null
	if Input.is_action_pressed("fire") and not over_menu:
		command.buttons |= InputCommand.FIRE
	if Input.is_action_pressed("reload"):
		command.buttons |= InputCommand.RELOAD
	if Input.is_action_pressed("revive"):
		command.buttons |= InputCommand.REVIVE
	command.request_slot(_wheel_request)
	_wheel_request = InputCommand.NO_SLOT
	for slot in WeaponSlots.COUNT:
		if Input.is_action_pressed("slot_%d" % (slot + 1)):
			command.request_slot(slot)


func _mouse_world_position() -> Vector2:
	var viewport: Viewport = get_viewport()
	return viewport.get_canvas_transform().affine_inverse() * viewport.get_mouse_position()
