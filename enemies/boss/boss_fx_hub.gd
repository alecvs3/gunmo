class_name BossFxHub
extends Node
## Client/all-peer boss VFX & audio presenter hub: owns Layer 8 DangerOverlay, Layer 5
## ScreenFxLayer, BossAudio, StrikeFx, ShieldFx, ActTransitionFx, BossIntroCard, and the active
## procedural boss look.

var level: Node
var active_look: Node2D = null
var active_profile: BossProfile = null

var _danger_overlay := DangerOverlay.new()
var _screen_fx := ScreenFxLayer.new()
var _boss_audio := BossAudio.new()
var _strike_fx := StrikeFx.new()
var _shield_fx := ShieldFx.new()
var _act_fx := ActTransitionFx.new()
var _intro_card := BossIntroCard.new()


func _init(target_level: Node = null) -> void:
	level = target_level


func _ready() -> void:
	add_child(_danger_overlay)
	add_child(_screen_fx)
	add_child(_boss_audio)
	_strike_fx.danger_overlay = _danger_overlay
	_strike_fx.boss_audio = _boss_audio
	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 20
	ui_layer.add_child(_intro_card)
	add_child(ui_layer)
	if level != null:
		level.add_child(_strike_fx)
		level.add_child(_act_fx)


func _exit_tree() -> void:
	cleanup()


func on_fight_started(ev: BossEvents.EventData, profile: BossProfile) -> void:
	active_profile = profile
	_intro_card.show_intro(profile.display_name, profile.subtitle, false)
	var boss := get_tree().get_first_node_in_group(Groups.BOSSES) as Node2D
	if boss == null or not is_instance_valid(boss):
		return
	var body: CanvasItem = boss.get_node_or_null("Body") as CanvasItem
	if body != null:
		body.visible = false
	var look: Node2D = BossRoster.create_look(ev.boss_id)
	boss.add_child(look)
	active_look = look


func on_act_changed(ev: BossEvents.EventData) -> void:
	if active_look != null and is_instance_valid(active_look) and "act_index" in active_look:
		active_look.set("act_index", ev.act_index)
	if active_profile != null and is_instance_valid(_act_fx):
		_act_fx.global_position = ev.origin
		_act_fx.play_act_transition(active_profile.accent_color, _screen_fx.state.flash_budget)


func on_cast_started(ev: BossEvents.EventData) -> void:
	if ev.ability_id == BossEvents.AbilityWire.STRIKE and is_instance_valid(_strike_fx):
		_strike_fx.start_strike(ev.origin, ev.radius, ev.start_tick + 7)
	elif ev.ability_id == BossEvents.AbilityWire.SHIELD:
		_attach_shield_fx()
		if is_instance_valid(_shield_fx):
			_shield_fx.open_shield(68.0)


func on_cast_ended(ev: BossEvents.EventData) -> void:
	if ev.ability_id == BossEvents.AbilityWire.SHIELD and is_instance_valid(_shield_fx):
		_shield_fx.shatter()


func on_shield_updated(ev: BossEvents.EventData) -> void:
	if ev.value_b > 0 and is_instance_valid(_shield_fx):
		_shield_fx.update_ratio(float(ev.value_a) / float(ev.value_b))


func on_vulnerable_updated(ev: BossEvents.EventData) -> void:
	if active_look != null and is_instance_valid(active_look) and "vulnerable" in active_look:
		active_look.set("vulnerable", ev.duration > 0.0)


func on_fight_ended(ev: BossEvents.EventData) -> void:
	if active_profile != null and is_instance_valid(_act_fx):
		_act_fx.global_position = ev.origin
		_act_fx.play_death(ev.boss_id, active_profile.accent_color, _screen_fx.state.flash_budget)
	cleanup()


func cleanup() -> void:
	if is_instance_valid(_strike_fx):
		_strike_fx.cancel()
	if is_instance_valid(_danger_overlay):
		_danger_overlay.clear_all()
	if active_look != null and is_instance_valid(active_look):
		active_look.queue_free()
	active_look = null


func _attach_shield_fx() -> void:
	if not is_instance_valid(_shield_fx):
		return
	var boss := get_tree().get_first_node_in_group(Groups.BOSSES) as Node2D
	if boss == null or not is_instance_valid(boss):
		return
	if _shield_fx.get_parent() != boss:
		if _shield_fx.get_parent() != null:
			_shield_fx.get_parent().remove_child(_shield_fx)
		boss.add_child(_shield_fx)
