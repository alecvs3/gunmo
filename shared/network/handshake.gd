class_name Handshake
extends RefCounted
## The messages exchanged before a peer may enter the game, and the host's rules for them.
## Pure logic with no networking, so it can be unit-tested; JoinGate does the sending.
## The protocol id is auto-hashed from the wire-format scripts (PROTOCOL_SOURCES) so network
## format changes never require manual version bumps or cause merge conflicts.

## Wire-format files whose contents define the network protocol. Changing any of these
## automatically produces a new protocol id on every peer.
const PROTOCOL_SOURCES: PackedStringArray = [
	"res://shared/network/handshake.gd",
	"res://shared/network/input_command.gd",
	"res://shared/network/net_channel.gd",
	"res://shared/network/snapshot_codec.gd",
	"res://shared/network/states/enemy_net_state.gd",
	"res://shared/network/states/match_net_state.gd",
	"res://shared/network/states/player_net_state.gd",
	"res://weapons/projectile_system.gd",
]
## bytes_to_var needs at least a 4-byte type header.
const MIN_PAYLOAD_SIZE: int = 4
## A hello or reply is a few short strings; anything bigger is dropped unread.
const MAX_PAYLOAD_SIZE: int = 1024
const MAX_NAME_LENGTH: int = 16

static var _cached_protocol: int = 0


## Deterministic positive 31-bit protocol id derived from the wire-format scripts.
## Cached after the first call so joining costs nothing.
static func protocol() -> int:
	if _cached_protocol == 0:
		_cached_protocol = protocol_for_files(PROTOCOL_SOURCES)
	return _cached_protocol


## Pure: computes a positive 31-bit protocol id from the contents of `paths`.
static func protocol_for_files(paths: PackedStringArray) -> int:
	var hex: String = BuildInfo.hash_files(paths)
	var value: int = hex.left(8).hex_to_int() & 0x7FFFFFFF
	return value if value > 0 else 1


static func make_hello(version: String, build: String, player_name: String = "") -> Dictionary:
	return {"protocol": protocol(), "version": version, "build": build, "name": player_name}


## A display name that is safe to show: printable characters only, trimmed, at most
## MAX_NAME_LENGTH long. "" when nothing usable is left (callers pick a fallback).
static func clean_name(raw: Variant) -> String:
	if not raw is String:
		return ""
	var kept: String = ""
	for character in raw as String:
		if character.unicode_at(0) >= 32 and character.unicode_at(0) != 127:
			kept += character
	return kept.strip_edges().left(MAX_NAME_LENGTH).strip_edges()


static func accept() -> Dictionary:
	return {"ok": true}


static func reject(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


static func encode(message: Dictionary) -> PackedByteArray:
	return var_to_bytes(message)


## Never decodes objects, so a malicious peer can't make us instantiate anything.
## Payloads that are too short, too big or don't start with a plain Dictionary's type header are
## dropped before Godot decodes them (and logs errors for garbage).
static func decode(data: PackedByteArray) -> Dictionary:
	if data.size() < MIN_PAYLOAD_SIZE or data.size() > MAX_PAYLOAD_SIZE:
		return {}
	if data.decode_u32(0) != TYPE_DICTIONARY:
		return {}
	var value: Variant = bytes_to_var(data)
	if value is Dictionary:
		return value
	return {}


## Returns "" if the joiner may enter, otherwise the reason shown to them.
static func check_hello(
	hello: Dictionary, host_hello: Dictionary, player_count: int, max_players: int, same_build: bool
) -> String:
	if hello.get("protocol") != protocol():
		return "Incompatible game version. Pull the latest commit."
	if hello.get("version") != host_hello["version"]:
		var versions: Array = [host_hello["version"], hello.get("version")]
		return "Version mismatch: host has %s, you have %s." % versions
	if same_build and _builds_differ(str(hello.get("build")), str(host_hello["build"])):
		return (
			"Your build (%s) differs from the host's (%s). Pull the same commit and save all scenes."
			% [hello.get("build"), host_hello["build"]]
		)
	if player_count >= max_players:
		return "Lobby is full (%d/%d players)." % [player_count, max_players]
	return ""


static func _builds_differ(joiner_build: String, host_build: String) -> bool:
	if joiner_build == BuildInfo.RELEASE or host_build == BuildInfo.RELEASE:
		return false
	return joiner_build != host_build
