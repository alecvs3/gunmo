class_name BlackoutAbility
extends BossAbility
## Listener darkens the arena for 12.0 s and hunts the loudest shooter.
## Bite deals 40 damage + Dread (3.0 s); warnings remain fully lit above darkness.

const BLACKOUT_SECONDS: float = 12.0
const BITE_DAMAGE: int = 40
const DREAD_SECONDS: float = 3.0
const NOISE_DECAY_PER_SEC: float = 1.5

var _elapsed: float = 0.0
var _active: bool = false
var _noise_by_peer: Dictionary[int, float] = {}


func _init() -> void:
	id = &"blackout"
	wire_id = BossEvents.AbilityWire.BLACKOUT
	duration = BLACKOUT_SECONDS
	cooldown = 20.0
	roots_boss = false


func start(ctx: Dictionary) -> BossEvents.EventData:
	var boss: Node2D = ctx.get("boss") as Node2D
	_elapsed = 0.0
	_active = true
	_noise_by_peer.clear()
	var ev := BossEvents.EventData.new()
	ev.origin = boss.global_position if boss != null else Vector2.ZERO
	ev.duration = BLACKOUT_SECONDS
	return ev


func record_shot_noise(peer_id: int, loudness: float = 1.0) -> void:
	if not _active or peer_id <= 0:
		return
	_noise_by_peer[peer_id] = _noise_by_peer.get(peer_id, 0.0) + maxf(loudness, 0.1)


func loudest_peer_id() -> int:
	var best_peer: int = 0
	var best_noise: float = 0.0
	for peer_id in _noise_by_peer:
		if _noise_by_peer[peer_id] > best_noise:
			best_noise = _noise_by_peer[peer_id]
			best_peer = peer_id
	return best_peer


func step(_ctx: Dictionary, delta: float) -> bool:
	if not _active:
		return false
	_elapsed += delta
	for peer_id in _noise_by_peer.keys():
		var next_val: float = _noise_by_peer[peer_id] - NOISE_DECAY_PER_SEC * delta
		if next_val <= 0.0:
			_noise_by_peer.erase(peer_id)
		else:
			_noise_by_peer[peer_id] = next_val
	if _elapsed >= BLACKOUT_SECONDS:
		_active = false
		return false
	return true


func cancel(_ctx: Dictionary) -> void:
	_active = false
