class_name BossStage
extends Node
## Every peer: listens to topic-5 BossEvents from the host and exposes the active boss fight
## state to presenters, arena dimming, audio, and HUD.

signal event_received(ev: BossEvents.EventData)
signal fight_started(ev: BossEvents.EventData)
signal act_changed(ev: BossEvents.EventData)
signal cast_started(ev: BossEvents.EventData)
signal cast_ended(ev: BossEvents.EventData)
signal shield_updated(ev: BossEvents.EventData)
signal vulnerable_updated(ev: BossEvents.EventData)
signal fight_ended(ev: BossEvents.EventData)

static var current: BossStage = null

var active: bool = false
var boss_id: int = 0
var boss_name: String = ""
var act_name: String = ""
var act_index: int = 0
var active_ability: int = BossEvents.AbilityWire.NONE
var shield_hp: int = 0
var shield_max_hp: int = 0
var vulnerable_left: float = 0.0
var last_event: BossEvents.EventData


func _ready() -> void:
	current = self
	if NetworkManager.channel != null:
		NetworkManager.channel.event_received.connect(_on_net_event)


func _exit_tree() -> void:
	if current == self:
		current = null
	if (
		NetworkManager.channel != null
		and NetworkManager.channel.event_received.is_connected(_on_net_event)
	):
		NetworkManager.channel.event_received.disconnect(_on_net_event)


func _process(delta: float) -> void:
	if vulnerable_left > 0.0:
		vulnerable_left = maxf(vulnerable_left - delta, 0.0)


func apply_event(ev: BossEvents.EventData) -> void:
	if ev == null:
		return
	last_event = ev
	_update_state(ev)
	event_received.emit(ev)
	_emit_typed(ev)


func _on_net_event(topic: int, payload: PackedByteArray) -> void:
	if topic != BossEvents.TOPIC:
		return
	var ev: BossEvents.EventData = BossEvents.decode(payload)
	if ev != null:
		apply_event(ev)


func _update_state(ev: BossEvents.EventData) -> void:
	match ev.kind:
		BossEvents.Kind.FIGHT_START, BossEvents.Kind.SNAPSHOT:
			active = true
			boss_id = ev.boss_id
			act_index = ev.act_index
			active_ability = ev.ability_id
			shield_hp = ev.value_a
			shield_max_hp = ev.value_b
		BossEvents.Kind.ACT_CHANGED:
			act_index = ev.act_index
		BossEvents.Kind.CAST_START:
			active_ability = ev.ability_id
		BossEvents.Kind.CAST_END:
			active_ability = BossEvents.AbilityWire.NONE
		BossEvents.Kind.SHIELD_STATE:
			shield_hp = ev.value_a
			shield_max_hp = ev.value_b
		BossEvents.Kind.VULNERABLE:
			vulnerable_left = ev.duration
		BossEvents.Kind.FIGHT_END:
			active = false
			active_ability = BossEvents.AbilityWire.NONE
			shield_hp = 0
			shield_max_hp = 0
			vulnerable_left = 0.0


func _emit_typed(ev: BossEvents.EventData) -> void:
	match ev.kind:
		BossEvents.Kind.FIGHT_START, BossEvents.Kind.SNAPSHOT:
			fight_started.emit(ev)
		BossEvents.Kind.ACT_CHANGED:
			act_changed.emit(ev)
		BossEvents.Kind.CAST_START:
			cast_started.emit(ev)
		BossEvents.Kind.CAST_END:
			cast_ended.emit(ev)
		BossEvents.Kind.SHIELD_STATE:
			shield_updated.emit(ev)
		BossEvents.Kind.VULNERABLE:
			vulnerable_updated.emit(ev)
		BossEvents.Kind.FIGHT_END:
			fight_ended.emit(ev)
