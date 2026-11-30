class_name MatchPause
extends Node
## The host's pause: stops the match on every peer (SceneTree.paused) while the connection
## keeps running. Only a host that plays can pause; clients have no request for it, and hear
## about it through an event. NetClock and LagCompensator are pausable, so no host tick passes
## and every countdown stops too. A peer that joins meanwhile starts paused.

signal changed(paused: bool)

const TOPIC: int = 6

var _channel: NetChannel


func setup(channel: NetChannel) -> void:
	_channel = channel
	_channel.event_received.connect(_on_event_received)
	NetworkManager.peer_joined.connect(_on_peer_joined)


## Whether this peer may pause the match. A dedicated server has nobody at its keyboard.
static func may_pause(is_host: bool, is_dedicated: bool) -> bool:
	return is_host and not is_dedicated


func can_pause() -> bool:
	return may_pause(NetworkManager.is_host(), NetworkManager.is_dedicated)


func is_paused() -> bool:
	return get_tree().paused


## Host: pauses or resumes the match for everyone. Ignored on any other peer.
func set_paused(on: bool) -> void:
	if not can_pause() or on == is_paused():
		return
	_apply(on)
	NetLog.write("match %s by the host" % ("paused" if on else "resumed"))
	for peer_id in multiplayer.get_peers():
		_channel.send_event(peer_id, TOPIC, encode(on))


## The session is over: the menus must work again.
func reset() -> void:
	_apply(false)


static func encode(on: bool) -> PackedByteArray:
	return PackedByteArray([1 if on else 0])


func _apply(on: bool) -> void:
	if on == is_paused():
		return
	get_tree().paused = on
	changed.emit(on)


func _on_peer_joined(peer_id: int) -> void:
	if can_pause() and is_paused():
		_channel.send_event(peer_id, TOPIC, encode(true))


func _on_event_received(topic: int, data: PackedByteArray) -> void:
	if topic != TOPIC or data.size() != 1:
		return
	if NetworkManager.state == NetworkManager.State.CONNECTED:
		_apply(data[0] == 1)
