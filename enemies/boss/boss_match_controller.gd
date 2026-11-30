class_name BossMatchController
extends Node
## Live-match boss sidecar owned by WaveMode on every peer.
## Coordinates BossDirector (host), BossStage (all peers), ForceFields, and BossFxHub.

var level: Level
var current_wave: int = 1
var rehearsal_boss_id: int = 0
var stage := BossStage.new()
var director := BossDirector.new()
var force_fields := ForceFields.new()
var fx_hub: BossFxHub = null

var _tracked_boss: ChaserEnemy = null
var _active_profile: BossProfile = null


func _init(target_level: Level = null) -> void:
	level = target_level


func _ready() -> void:
	ForceFields.active = force_fields
	add_child(stage)
	fx_hub = BossFxHub.new(level)
	add_child(fx_hub)
	if multiplayer.is_server():
		director.stage = stage
		add_child(director)
	stage.fight_started.connect(_on_fight_started)
	stage.act_changed.connect(_on_act_changed)
	stage.cast_started.connect(_on_cast_started)
	stage.cast_ended.connect(fx_hub.on_cast_ended)
	stage.shield_updated.connect(fx_hub.on_shield_updated)
	stage.vulnerable_updated.connect(fx_hub.on_vulnerable_updated)
	stage.fight_ended.connect(fx_hub.on_fight_ended)


func _exit_tree() -> void:
	if ForceFields.active == force_fields:
		ForceFields.active = null


func _physics_process(_delta: float) -> void:
	force_fields.prune(NetworkManager.clock.tick)
	if not multiplayer.is_server() or level == null:
		return
	var boss := get_tree().get_first_node_in_group(Groups.BOSSES) as ChaserEnemy
	if boss != null and boss != _tracked_boss and is_instance_valid(boss):
		_attach_host_boss(boss)
	elif boss == null and _tracked_boss != null:
		_tracked_boss = null
		director.end_fight()


func _attach_host_boss(boss: ChaserEnemy) -> void:
	_tracked_boss = boss
	var boss_id: int = BossRoster.boss_id_for(boss.enemy_data, rehearsal_boss_id)
	if boss_id <= 0:
		return
	var players: int = maxi(level.players().size(), 1)
	var profile: BossProfile = BossRoster.configure_director(
		director, boss_id, players, force_fields
	)
	var health: HealthComponent = boss.get_node_or_null("HealthComponent") as HealthComponent
	if health != null:
		var scale: float = HealthUnits.boss_scale_for(players)
		health.max_health = HealthUnits.scaled_max_health(BossRoster.duo_hp_for(boss_id), scale)
		health.reset()
		health.damaged.connect(_on_boss_damaged)
	director.start_fight(boss, profile, current_wave * 97 + boss_id * 13)


func _on_boss_damaged(_amount: int, _src: int) -> void:
	if fx_hub != null:
		BossRoster.pulse_look_hit(fx_hub.active_look)


func _on_fight_started(ev: BossEvents.EventData) -> void:
	_active_profile = BossRoster.load_profile(ev.boss_id)
	stage.boss_name = _active_profile.display_name
	stage.act_name = _act_name_for(ev.act_index)
	fx_hub.on_fight_started(ev, _active_profile)


func _on_act_changed(ev: BossEvents.EventData) -> void:
	stage.act_name = _act_name_for(ev.act_index)
	fx_hub.on_act_changed(ev)


func _on_cast_started(ev: BossEvents.EventData) -> void:
	fx_hub.on_cast_started(ev)
	if ev.ability_id == BossEvents.AbilityWire.PULL and not multiplayer.is_server():
		_register_client_pull(ev)


func _register_client_pull(ev: BossEvents.EventData) -> void:
	var f := ForceFields.Field.new()
	f.id = ev.start_tick
	f.origin = ev.origin
	f.radius = ev.radius if ev.radius > 0.0 else ForceFields.DEFAULT_RADIUS
	f.strength = maxf(float(ev.value_a) / 100.0, 0.5)
	var inhale_ticks: int = roundi(PullRules.INHALE_SECONDS * NetClock.tick_rate())
	f.start_tick = ev.start_tick + inhale_ticks
	f.end_tick = f.start_tick + roundi(PullRules.PULL_SECONDS * NetClock.tick_rate())
	force_fields.register(f)


func _act_name_for(act_index: int) -> String:
	if _active_profile == null or _active_profile.act_names.is_empty():
		return ""
	return _active_profile.act_names[clampi(act_index, 0, _active_profile.act_names.size() - 1)]
