class_name WaveMode
extends GameMode
## Co-op waves: players fight escalating waves; clearing the last wins.
## Host ticks WaveFlow, spawns waves via WavePlanner/WaveSpawner, handles revives and late
## joiners, replicates MatchNetState, and delegates economy, shop, and voting to helpers.

## Client request topic: [shop item kind, index].
const REQUEST_BUY: int = 2
## Client request topic: [1 = vote to call the next wave early, 0 = take it back].
const REQUEST_CALL: int = 3
## Client request topic: [op, ...] — see WavePath.OP_* sub-ops.
const REQUEST_PATH: int = 4
## Bots buy at most one thing this often while the shop is open (ticks).
const BOT_SHOP_TICKS: int = WaveShopHandler.BOT_SHOP_TICKS

## This peer's own vote (the HUD shows it).
var local_call_vote: bool = false

var _flow := WaveFlow.new()
var _planner := WavePlanner.new()
var _shop := WaveShopHandler.new()
var _votes := WaveVotes.new()
var _downed: DownedPlayers = null
## Host: the pets' abilities and Path runtime procs/regen.
var _powers: PetPowers = null
var _path_runtime: WavePathRuntime = null
var _boss_controller: BossMatchController = null

@onready var _spawner: WaveSpawner = $WaveSpawner


func _ready() -> void:
	super()
	set_physics_process(multiplayer.is_server())
	EventBus.shop_purchase_requested.connect(_on_shop_purchase_requested)
	EventBus.path_step_requested.connect(_on_path_step_requested)
	_boss_controller = BossMatchController.new(level)
	_boss_controller.rehearsal_boss_id = settings.rehearsal_boss_id if settings != null else 0
	add_child(_boss_controller)
	if multiplayer.is_server():
		EventBus.enemy_killed.connect(_on_enemy_killed)
		_powers = PetPowers.new(level)
		add_child(_powers)
		_path_runtime = WavePathRuntime.new(level)
		add_child(_path_runtime)


## The shop is open in the lobby and in breaks.
func shop_open() -> bool:
	return can_ready_up()


func _physics_process(delta: float) -> void:
	var players: Array[Player] = level.players()
	_downed.update(players, delta)
	var living: int = WaveVotes.count_living(players)
	var wave_done: bool = _spawner.is_finished() and level.enemy_count() == 0
	var ready: int = _votes.count_ready(players)
	_handle(_flow.update(NetworkManager.clock.tick, players.size(), living, ready, wave_done))
	if _votes.early_call_passes(players, call_open()):
		_handle(_flow.call_early())
	_shop.step_bots_shop(players, level, shop_open(), _flow.phase == GameMode.Phase.BREAK, settings)
	var waiting: bool = _flow.phase in [GameMode.Phase.LOBBY, GameMode.Phase.BREAK]
	_planner.keep_forecast_current(settings.wave_schedule, waiting, players.size())
	_refresh_state(players.size(), living, ready)


## Host: back to the lobby with everyone alive and no enemies.
func restart() -> void:
	if not multiplayer.is_server():
		return
	level.clear_enemies()
	_start()
	_reset_scores()
	_revive(true)
	for player in level.players():
		WaveEconomy.give_starting_kit(player, settings)


## Whether the next wave may be called early right now.
func call_open() -> bool:
	if not multiplayer.is_server():
		return state.call_open
	var active: bool = _flow.phase == GameMode.Phase.ACTIVE
	return WaveVotes.can_call(
		active, _flow.wave, _flow.total_waves, _spawner.is_finished(), settings.early_call_last_wave
	)


## Vote to call the next wave early (or take it back). The host applies it; a client asks.
func set_call_vote(vote: bool) -> void:
	_set_local_call_vote(vote)
	if multiplayer.is_server():
		_votes.set_call(multiplayer.get_unique_id(), vote, call_open())
	else:
		NetworkManager.channel.send_request(REQUEST_CALL, PackedByteArray([1 if vote else 0]))


func _start() -> void:
	var total: int = settings.wave_schedule.total_waves
	var start_wave: int = 0
	if settings.rehearsal_boss_id > 0:
		var preset: Dictionary = BossRehearsal.preset_for(settings.rehearsal_boss_id)
		var target_wave: int = int(preset["wave"])
		total = target_wave
		start_wave = target_wave - 1
	_flow.configure(total, settings.first_break_seconds, settings.break_seconds)
	_flow.reset()
	_flow.wave = start_wave
	if _downed == null:
		_downed = DownedPlayers.new(settings)
	_downed.clear()
	_votes.clear_ready()
	_spawner.stop()
	_planner.reset(settings.wave_schedule, level.players().size())
	if start_wave > 0:
		_planner.forecast_wave(settings.wave_schedule, start_wave + 1, level.players().size())


func _handle(event: WaveFlow.Event) -> void:
	match event:
		WaveFlow.Event.EARLY_CALLED:
			WaveEconomy.pay_early_call(
				level.players(),
				_flow.wave - 1,
				_flow.wave,
				_spawner.alive_count(),
				settings,
				_powers
			)
			_powers.on_wave_cleared(settings, _flow.wave - 1)
			_start_wave()
		WaveFlow.Event.WAVE_STARTED:
			_votes.clear_ready()
			_start_wave()
		WaveFlow.Event.WAVE_CLEARED:
			_votes.clear_ready()
			_downed.clear()
			WaveEconomy.pay_wave_bonus(level.players(), _flow.wave, settings, _powers)
			_powers.on_wave_cleared(settings, _flow.wave)
			_planner.forecast_wave(settings.wave_schedule, _flow.wave + 1, level.players().size())
			if settings.revive_at_break:
				_revive(false)
		WaveFlow.Event.VICTORY, WaveFlow.Event.DEFEAT:
			_spawner.stop()


func _start_wave() -> void:
	_votes.clear_call()
	_set_local_call_vote(false)
	if _boss_controller != null:
		_boss_controller.current_wave = _flow.wave
	_planner.launch_wave(_spawner, level, settings.wave_schedule, _flow.wave)
	_powers.on_wave_started(_spawner.planned_health, _flow.wave)
	if _path_runtime != null:
		_path_runtime.on_wave_started()


func _set_local_call_vote(vote: bool) -> void:
	local_call_vote = vote
	EventBus.local_call_vote_changed.emit(vote)


func _on_input(event: InputEvent) -> bool:
	if event.is_action_pressed("call_wave") and call_open():
		set_call_vote(not local_call_vote)
		return true
	return false


## Brings back the players who are down (or, with `everyone`, resets all of them).
func _revive(everyone: bool) -> void:
	var players: Array[Player] = level.players()
	for i in players.size():
		if everyone or not players[i].is_alive:
			players[i].respawn(level.player_spawn_position(i))


## Co-op: at 0 health a player goes down during a wave (a teammate can revive them) instead of
## being out at once.
func _on_player_killed(victim: Node2D, killer_id: int) -> Player:
	var killer: Player = super(victim, killer_id)
	var player := victim as Player
	if player != null and _downed.enabled() and _flow.phase == GameMode.Phase.ACTIVE:
		if not _powers.save_from_going_down(player):
			_downed.start(player)
	return killer


func _on_ready_changed(peer_id: int, is_ready: bool) -> void:
	_votes.set_ready(peer_id, is_ready)


## Joining during a wave: spectate until the break, when everyone down comes back.
func _on_peer_joined(peer_id: int) -> void:
	super(peer_id)
	var joined: Player = level.player(peer_id)
	if joined != null:
		WaveEconomy.give_starting_kit(joined, settings)
		if _flow.phase == GameMode.Phase.ACTIVE and settings.late_joiners_spectate:
			joined.make_spectator()
	_sync_bots()


func _prepare_new_bot(bot: Player) -> void:
	WaveEconomy.give_starting_kit(bot, settings)
	if _flow.phase == GameMode.Phase.ACTIVE and settings.late_joiners_spectate:
		bot.make_spectator()


func _on_bot_removed(peer_id: int) -> void:
	if _downed != null:
		_downed.forget(peer_id)


func _on_enemy_killed(enemy: Node2D, killer_peer_id: int) -> void:
	WaveEconomy.on_enemy_killed(level, enemy, killer_peer_id, settings, _powers)


## This peer's shop asked to buy: the host applies it, a client asks the host.
func _on_shop_purchase_requested(kind: int, index: int) -> void:
	if multiplayer.is_server():
		_shop.buy(level, multiplayer.get_unique_id(), kind, index, shop_open())
	else:
		NetworkManager.channel.send_request(REQUEST_BUY, PackedByteArray([kind, index]))


func _on_request(peer_id: int, topic: int, data: PackedByteArray) -> void:
	if topic == REQUEST_BUY and data.size() == 2:
		_shop.buy(level, peer_id, data[0], data[1], shop_open())
	elif topic == REQUEST_CALL and data.size() == 1:
		_votes.set_call(peer_id, data[0] == 1, call_open())
	elif topic == REQUEST_PATH and not data.is_empty():
		_shop.handle_path_request(
			level, peer_id, data, _flow.phase == GameMode.Phase.BREAK, settings
		)


## This peer's Path window asked for a step: the host applies it, a client asks the host.
func _on_path_step_requested(index: int) -> void:
	if WaveShopHandler.is_valid_path_index(index):
		_send_path_request(WavePath.encode_take(index))


func _send_path_request(payload: PackedByteArray) -> void:
	var in_break: bool = _flow.phase == GameMode.Phase.BREAK
	if multiplayer.is_server():
		_shop.handle_path_request(level, multiplayer.get_unique_id(), payload, in_break, settings)
	else:
		NetworkManager.channel.send_request(REQUEST_PATH, payload)


func _on_peer_left(peer_id: int) -> void:
	super(peer_id)
	_votes.forget(peer_id)
	_sync_bots()
	if _downed != null:
		_downed.forget(peer_id)


func _refresh_state(player_count: int, living: int, ready: int) -> void:
	state.mode_kind = MatchNetState.ModeKind.WAVES
	state.shop_open = shop_open()
	state.phase = _flow.phase
	state.wave = _flow.wave
	state.total_waves = _flow.total_waves
	state.phase_end_tick = _flow.phase_end_tick
	state.enemies_left = _spawner.remaining() + level.enemy_count()
	state.player_count = player_count
	state.living_count = living
	state.ready_count = ready
	state.modifier_mask = _planner.modifier_mask if _flow.phase == GameMode.Phase.ACTIVE else 0
	var waiting: bool = _flow.phase in [GameMode.Phase.LOBBY, GameMode.Phase.BREAK]
	state.set_forecast(_planner.forecast if waiting else null)
	state.call_open = call_open()
	state.call_votes = _votes.count_call(level.players()) if state.call_open else 0
	state.path_steps = settings.path_steps_per_break
	publish_state()
