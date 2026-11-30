class_name NetCodec
extends RefCounted
## Small helpers for writing common types to network buffers.

## A position in 2 x i16 quarter pixels (4 bytes instead of 8): exact to 0.25 px, within
## +/- POSITION_LIMIT px (clamped beyond). For interpolated things only, never for prediction.
const POSITION_LIMIT: float = 8191.75


static func put_vector2(buffer: StreamPeerBuffer, value: Vector2) -> void:
	buffer.put_float(value.x)
	buffer.put_float(value.y)


static func get_vector2(buffer: StreamPeerBuffer) -> Vector2:
	return Vector2(buffer.get_float(), buffer.get_float())


static func buffer_from(data: PackedByteArray) -> StreamPeerBuffer:
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = data
	return buffer


static func put_quarter_position(buffer: StreamPeerBuffer, value: Vector2) -> void:
	buffer.put_16(roundi(clampf(value.x, -POSITION_LIMIT, POSITION_LIMIT) * 4.0))
	buffer.put_16(roundi(clampf(value.y, -POSITION_LIMIT, POSITION_LIMIT) * 4.0))


static func get_quarter_position(buffer: StreamPeerBuffer) -> Vector2:
	return Vector2(buffer.get_16() / 4.0, buffer.get_16() / 4.0)


## An angle in a u16 (2 bytes instead of 4): within about 0.0055 degrees, read back in -PI..PI.
## For drawing only, never for prediction.
static func put_angle(buffer: StreamPeerBuffer, radians: float) -> void:
	buffer.put_u16(posmod(roundi(radians / TAU * 65536.0), 65536))


static func get_angle(buffer: StreamPeerBuffer) -> float:
	return wrapf(buffer.get_u16() / 65536.0 * TAU, -PI, PI)
