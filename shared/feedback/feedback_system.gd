class_name FeedbackSystem
extends Node
## The level's "game feel" effects and world sounds, on every peer. Looks and sounds only.
## - Damage numbers: any HitFeedback asks through EventBus.damage_seen.
## - Our own hits (EventBus.hit_predicted, when the mode's latency policy allows): the target
##   flashes and the hit sound plays the moment our bullet lands on our screen; the host's
##   number for it follows without a second sound.
## - Death bursts: the host sees EventBus.enemy_killed, shows the burst and tells every client
##   where (EVENT_DEATH). Clients never guess from an enemy disappearing, because a match reset
##   removes enemies too.
## - Gunshots: EventBus.shot_shown, once per trigger pull, the shooter's gun's fire_sound.

## NetChannel event topic (ProjectileSystem uses 1).
const TOPIC: int = 2
const EVENT_DEATH: int = 1
## A burst bigger than this is a bad packet, not an enemy.
const MAX_BURST_SCALE: float = 10.0

## Where numbers and bursts are added (world space, above the floor).
@export var effects_root: Node2D
@export var data: FeedbackData
@export var sounds: SoundData

var _sound := SoundPlayback.new()


static func encode_death(
	at: Vector2, color: Color, size_scale: float, boss: bool
) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.put_u8(EVENT_DEATH)
	NetCodec.put_vector2(buffer, at)
	buffer.put_u32(color.to_rgba32())
	buffer.put_float(size_scale)
	buffer.put_u8(1 if boss else 0)
	return buffer.data_array


## Decodes an EVENT_DEATH payload (after its kind byte) into [at, color, scale, boss], or [] if
## bad.
static func decode_death(buffer: StreamPeerBuffer) -> Array:
	if buffer.get_available_bytes() < 17:
		return []
	var at: Vector2 = NetCodec.get_vector2(buffer)
	var color := Color.hex(buffer.get_u32())
	var size_scale: float = buffer.get_float()
	var boss: bool = buffer.get_u8() == 1
	if not at.is_finite() or not is_finite(size_scale) or size_scale <= 0.0:
		return []
	return [at, color, minf(size_scale, MAX_BURST_SCALE), boss]


## Whether a shot is the first bullet of its trigger pull (a shotgun fires several pellets but
## should bang once). Enemies' shots make no gun sound.
static func plays_gunshot(shooter_id: int, shot_id: int) -> bool:
	return not Shot.is_enemy_shooter(shooter_id) and shot_id % Shot.MAX_PELLETS == 0


func _ready() -> void:
	if data == null:
		data = FeedbackData.load_default()
	if sounds == null:
		sounds = SoundData.load_default()
	add_child(_sound)
	EventBus.damage_seen.connect(_show_number)
	EventBus.hit_predicted.connect(_on_hit_predicted)
	EventBus.blast_shown.connect(_on_blast_shown)
	EventBus.shot_shown.connect(_on_shot_shown)
	EventBus.local_player_hurt.connect(_on_local_player_hurt.unbind(1))
	if multiplayer.is_server():
		EventBus.enemy_killed.connect(_on_enemy_killed)
	else:
		NetworkManager.channel.event_received.connect(_on_event_received)


func _show_number(at: Vector2, amount: int, big: bool, predicted: bool) -> void:
	var number := DamageNumber.new()
	number.data = data
	number.amount = amount
	number.big = big
	number.position = at + Vector2(randf_range(-1.0, 1.0) * data.number_spread, -16.0)
	effects_root.add_child(number)
	if not predicted:
		_sound.play_at(sounds.enemy_big_hit if big else sounds.enemy_hit, at)


## Our own bullet landed on `target` on our screen: flash it and, for targets that show
## numbers (enemies), play the hit sound now. Whether it was a big hit is only known once the
## host's number arrives, so this is always the normal hit sound.
func _on_hit_predicted(_shot: RefCounted, at: Vector2, target: Node2D) -> void:
	var feedback := target.get_node_or_null("HitFeedback") as HitFeedback
	if feedback == null:
		return
	feedback.flash()
	if feedback.show_numbers:
		_sound.play_at(sounds.enemy_hit, at)


func _show_burst(at: Vector2, color: Color, size_scale: float, boss: bool) -> void:
	var burst := DeathBurst.new()
	burst.data = data
	burst.color = color
	burst.size_scale = size_scale
	burst.position = at
	effects_root.add_child(burst)
	_sound.play_at(sounds.boss_death if boss else sounds.enemy_death, at)


func _on_blast_shown(at: Vector2, _radius: float) -> void:
	_sound.play_at(sounds.blast, at)


func _on_shot_shown(shot_ref: RefCounted) -> void:
	var shot := shot_ref as Shot
	if shot == null or not plays_gunshot(shot.shooter_id, shot.shot_id):
		return
	var shooter: Player = Player.find_by_id(get_tree(), shot.shooter_id)
	if shooter != null:
		_sound.play_at(shooter.get_loadout().arsenal.current_weapon().fire_sound, shot.origin)


func _on_local_player_hurt() -> void:
	_sound.play(sounds.player_hurt)


## Host: show it here and tell every client.
func _on_enemy_killed(enemy: Node2D, _killer_peer_id: int) -> void:
	var dying := enemy as ChaserEnemy
	if dying == null:
		return
	var at: Vector2 = dying.drawn_position()
	var boss: bool = dying.enemy_data.is_boss()
	var scale_now: float = dying.enemy_data.body_scale
	_show_burst(at, dying.burst_color(), scale_now, boss)
	var payload: PackedByteArray = encode_death(at, dying.burst_color(), scale_now, boss)
	for peer_id in multiplayer.get_peers():
		NetworkManager.channel.send_event(peer_id, TOPIC, payload)


func _on_event_received(topic: int, payload: PackedByteArray) -> void:
	if topic != TOPIC or payload.is_empty():
		return
	var buffer: StreamPeerBuffer = NetCodec.buffer_from(payload)
	if buffer.get_u8() != EVENT_DEATH:
		return
	var death: Array = decode_death(buffer)
	if not death.is_empty():
		_show_burst(death[0], death[1], death[2], death[3])
