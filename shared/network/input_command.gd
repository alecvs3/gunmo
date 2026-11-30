class_name InputCommand
extends RefCounted
## One tick of a player's input. The owner makes one per physics tick and sends the latest
## few to the host; the host simulates the player with exactly these, and the owner replays
## the unconfirmed ones after each correction (prediction). Bots will produce them too.

const FIRE: int = 1
const RELOAD: int = 2
## Held next to a downed teammate: revive them (co-op).
const REVIVE: int = 4
## Bits 3..5 of `buttons`: which weapon slot the player asks for this tick (see slot_request).
const SLOT_SHIFT: int = 3
const SLOT_MASK: int = 7 << SLOT_SHIFT
## slot_request() values besides a slot number: nothing, or the next/previous filled slot.
const NO_SLOT: int = -1
const NEXT_SLOT: int = 3
const PREVIOUS_SLOT: int = 4
const ALL_BUTTONS: int = FIRE | RELOAD | REVIVE | SLOT_MASK
## u32 sequence, 2 x f32 move, f64 aim, u8 buttons, f64 view tick, f64 client tick.
const ENCODED_SIZE: int = 37
const MAX_PER_PACKET: int = 16
## Aims further than this from 0 (radians) are garbage, not a real mouse angle.
const MAX_RAW_AIM: float = 1000.0

var sequence: int = 0
## Movement direction, length 0..1.
var move: Vector2 = Vector2.ZERO
## Aim angle in radians.
var aim: float = 0.0
var buttons: int = 0
## The server tick the owner was drawing when it made this command (for lag compensation).
var view_tick: float = 0.0
## The owner's estimate of the host's current tick when it made this command: where on the
## owner's own timeline this input happened (fair dodging, see TimelineHits).
var client_tick: float = 0.0


func has(button: int) -> bool:
	return buttons & button != 0


## The weapon slot asked for (0..2, a WeaponData.Slot), NEXT_SLOT, PREVIOUS_SLOT or NO_SLOT.
## Unknown values (a client can send anything) are NO_SLOT.
func slot_request() -> int:
	var value: int = ((buttons & SLOT_MASK) >> SLOT_SHIFT) - 1
	return value if value <= PREVIOUS_SLOT else NO_SLOT


## Ask for a slot (a slot_request() value).
func request_slot(request: int) -> void:
	buttons = (buttons & ~SLOT_MASK) | ((clampi(request, NO_SLOT, PREVIOUS_SLOT) + 1) << SLOT_SHIFT)


## A copy that is safe to simulate: finite numbers, move at most length 1, known buttons only.
## Commands come from clients, so the host never trusts them as they are.
func sanitized() -> InputCommand:
	var clean := InputCommand.new()
	clean.sequence = sequence
	clean.move = move.limit_length(1.0) if move.is_finite() else Vector2.ZERO
	# wrapf loses all precision on huge numbers, so those (never sent by a real client) become 0.
	clean.aim = wrapf(aim, -PI, PI) if is_finite(aim) and absf(aim) < MAX_RAW_AIM else 0.0
	clean.buttons = buttons & ALL_BUTTONS
	clean.view_tick = view_tick if is_finite(view_tick) else 0.0
	clean.client_tick = client_tick if is_finite(client_tick) else 0.0
	return clean


static func encode_batch(commands: Array[InputCommand]) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	var count: int = mini(commands.size(), MAX_PER_PACKET)
	buffer.put_u8(count)
	for command in commands.slice(commands.size() - count):
		buffer.put_u32(command.sequence)
		buffer.put_float(command.move.x)
		buffer.put_float(command.move.y)
		buffer.put_double(command.aim)
		buffer.put_u8(command.buttons)
		buffer.put_double(command.view_tick)
		buffer.put_double(command.client_tick)
	return buffer.data_array


## Returns [] for anything malformed instead of reading garbage.
static func decode_batch(data: PackedByteArray) -> Array[InputCommand]:
	var commands: Array[InputCommand] = []
	if data.is_empty() or data.size() != 1 + data[0] * ENCODED_SIZE or data[0] > MAX_PER_PACKET:
		return commands
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = data
	for i in buffer.get_u8():
		var command := InputCommand.new()
		command.sequence = buffer.get_u32()
		command.move = Vector2(buffer.get_float(), buffer.get_float())
		command.aim = buffer.get_double()
		command.buttons = buffer.get_u8()
		command.view_tick = buffer.get_double()
		command.client_tick = buffer.get_double()
		commands.append(command)
	return commands
