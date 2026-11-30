class_name BossEvents
extends RefCounted
## Wire codec for host-to-client boss events on NetChannel topic 5.
## Fixed 32-byte payload so every cast, act change, shield update, and late-joiner snapshot is
## compact, deterministic, and safe against malformed client/network bytes.

enum Kind {
	FIGHT_START,
	ACT_CHANGED,
	CAST_START,
	CAST_END,
	SHIELD_STATE,
	VULNERABLE,
	FIGHT_END,
	SNAPSHOT,
}

enum AbilityWire {
	NONE,
	STRIKE,
	SHIELD,
	PULL,
	THE_CLICK,
	LATE_SELF,
	SHELL_GAME,
	SUPPER,
	RUNAWAY_HEART,
	HOLD_YOUR_FIRE,
	BLACKOUT,
	LIVE_WIRE,
	ENCORE,
	HALO_STRIKE,
}

const TOPIC: int = 5
const PACKET_SIZE: int = 32


class EventData:
	var kind: int = Kind.FIGHT_START
	var boss_id: int = 0
	var act_index: int = 0
	var ability_id: int = AbilityWire.NONE
	var start_tick: int = 0
	var duration: float = 0.0
	var radius: float = 0.0
	var origin: Vector2 = Vector2.ZERO
	var value_a: int = 0
	var value_b: int = 0


static func encode(ev: EventData) -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	buf.put_u8(clampi(ev.kind, 0, Kind.size() - 1))
	buf.put_u8(clampi(ev.boss_id, 0, 255))
	buf.put_u8(clampi(ev.act_index, 0, 255))
	buf.put_u8(clampi(ev.ability_id, 0, AbilityWire.size() - 1))
	buf.put_u32(maxi(ev.start_tick, 0))
	buf.put_float(ev.duration if is_finite(ev.duration) else 0.0)
	buf.put_float(ev.radius if is_finite(ev.radius) else 0.0)
	NetCodec.put_vector2(buf, ev.origin if ev.origin.is_finite() else Vector2.ZERO)
	buf.put_u32(maxi(ev.value_a, 0))
	buf.put_u32(maxi(ev.value_b, 0))
	return buf.data_array


static func decode(data: PackedByteArray) -> EventData:
	if data.size() != PACKET_SIZE:
		return null
	var buf: StreamPeerBuffer = NetCodec.buffer_from(data)
	var ev := EventData.new()
	ev.kind = buf.get_u8()
	ev.boss_id = buf.get_u8()
	ev.act_index = buf.get_u8()
	ev.ability_id = buf.get_u8()
	ev.start_tick = buf.get_u32()
	ev.duration = buf.get_float()
	ev.radius = buf.get_float()
	ev.origin = NetCodec.get_vector2(buf)
	ev.value_a = buf.get_u32()
	ev.value_b = buf.get_u32()
	if ev.kind >= Kind.size() or ev.ability_id >= AbilityWire.size():
		return null
	if not is_finite(ev.duration) or not is_finite(ev.radius) or not ev.origin.is_finite():
		return null
	ev.duration = clampf(ev.duration, 0.0, 120.0)
	ev.radius = clampf(ev.radius, 0.0, 2000.0)
	return ev


static func broadcast(ev: EventData) -> void:
	var payload: PackedByteArray = encode(ev)
	for peer_id in NetworkManager.multiplayer.get_peers():
		NetworkManager.channel.send_event(peer_id, TOPIC, payload)


static func send_to(peer_id: int, ev: EventData) -> void:
	NetworkManager.channel.send_event(peer_id, TOPIC, encode(ev))
