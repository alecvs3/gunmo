extends "res://tests/net/smoke_script.gd"
## Smoke scenario H, fairness under lag (Yusuf's case: 160 ms round trip): a host and a client with
## simulated latency (the role's "latency,jitter,loss%" argument, 80 ms each way by default) play
## Gun Game against 2 hard bots. Nobody can die: the two humans can't be hurt (hits still count as
## hits), and every hit on a bot deals 1 damage and the host tops them up. The host's own player
## can't be hit and both bots are on one team, so they only go for the client. The client
## alternates walking (changing direction, as if dodging) and standing while it shoots at the
## nearest bot, and records where its own screen had its player at every tick of its own
## timeline. Every time the host says a bot's bullet hit the client, the client checks where that
## was: on its own player at that moment (fair: what it saw is what counted), or somewhere it no
## longer was (a hit from a bullet that missed on its screen). Fails below MIN_FAIR_SHARE. Two
## ranged test enemies (test_spitter) also hunt the client and are judged the same way, on their
## own count. It also checks that the client's own hits on bots show within about a frame
## (hit_feedback_ms, tests/net/hit_feedback_meter.gd) and that the host confirms nearly all of
## them.
## Usage: -s res://tests/net/fairness.gd -- <fairhost|fairclient> <port> [latency,jitter,loss%]
## It runs before the autoloads exist, so it names no project classes directly.
## tests/net/waves_fairness.gd (scenario I) extends this file.

const HitFeedbackMeter = preload("res://tests/net/hit_feedback_meter.gd")
const IncomingHitJudge = preload("res://tests/net/incoming_hit_judge.gd")

const WATCHDOG_SECONDS: float = 90.0
const MATCH_PATH: String = "res://tests/net/data/quick_gun_game.tres"
const PLAY_SECONDS: float = 20.0
const MIN_HITS: int = 5
const MIN_FAIR_SHARE: float = 0.85
const MIN_ENEMY_HITS: int = 3
const MIN_PREDICTED_HITS: int = 5
## Own hit feedback budgets (latency plan step 3: about one frame).
const MAX_HIT_FEEDBACK_P50_MS: float = 20.0
const MAX_HIT_FEEDBACK_P95_MS: float = 35.0
const MIN_CONFIRM_SHARE: float = 0.9
## Hits on us (latency plan step 4): the bullet was drawn on us when it hit, and the hurt sound
## played in the same rendered frame it visibly touched us (counted in frames: a headless client
## sleeps ~6.9 ms a frame, so a ms budget would only see frame-sized steps).
const MIN_VISIBLE_SHARE: float = 0.85
const MAX_HURT_FEEDBACK_P50_FRAMES: float = 0.0
const SPITTER_PATH: String = "res://tests/net/data/test_spitter.tres"
const CHASER_SCENE_PATH: String = "res://enemies/chaser.tscn"
const SPITTERS: int = 2
## The client's simulated connection when the role names none: latency, jitter, loss %.
const DEFAULT_SIM: String = "80,0,0"
## Groups.LIVING_PLAYERS: who enemies hunt.
const LIVING_GROUP: StringName = &"living_players"
## Shot.ENEMY_SHOOTER_BASE: enemy shooter ids are at or below it.
const ENEMY_SHOOTER_BASE: int = -(1 << 20)
## Both bots share this team, so they leave each other alone and go for the client.
const BOT_TEAM: int = -100
## Damage taken multiplier for test targets: every hit deals the minimum of 1.
const TEST_DAMAGE_TAKEN: float = 0.0001
## Test targets are topped up below this share of their health. Low, so a top-up (which hides
## that frame's drop from the hit feedback timing) is rare; never below 3, so two hits in one
## frame can't kill.
const TOP_UP_SHARE: float = 0.1
## ProjectileSystem's event topic and kinds.
const TOPIC: int = 1
const EVENT_ENDED: int = 2
const EVENT_HURT: int = 4
## ProjectileSystem.HURT_CONTACT: an EVENT_HURT about an enemy's touch, not a bullet.
const HURT_CONTACT: int = 1

## Client: tick of its own timeline -> where its player was.
var _own_positions: Dictionary = {}
## Host: enemy bolts fired (shooter ids at or below ENEMY_SHOOTER_BASE).
var _enemy_bolts: int = 0
## Client: how it moves and whether it fires (at the nearest of _aim_targets()).
var _move: Vector2 = Vector2.ZERO
var _firing: bool = false
var _meter: HitFeedbackMeter = null
var _incoming: IncomingHitJudge = null
## Client: the tick the host files our latest input under (PlayerTimeline's rule: our stamp, or
## one past the previous one when a slow frame ran several ticks on one stamp; -1 = none yet).
var _stamp: int = -1
## Client: rendered frames and physics ticks while watching (a slow machine runs several ticks
## per frame).
var _frames: int = 0
var _ticks: int = 0
## Host: bot shots fired (shooter ids below 0, above ENEMY_SHOOTER_BASE).
var _bot_shots: int = 0
## How long the client plays (scenario I plays longer for steadier numbers).
var _play_seconds: float = PLAY_SECONDS


func _initialize() -> void:
	_metric_label = "FAIRNESS"
	_boot("fairhost", 7799, WATCHDOG_SECONDS)


func _run() -> void:
	if _role == "fairhost":
		await _run_host()
	else:
		await _run_client()
	_finish("")


func _run_host() -> void:
	var net: Node = root.get_node("NetworkManager")
	root.get_node("Main").call("_load_match_settings", MATCH_PATH)
	_check(net.host(_port) == OK, "host() failed")
	await _wait_until(func() -> bool: return net.peers.size() >= 2, 20.0)
	_check(net.peers.size() == 2, "client never joined")
	await create_timer(3.0).timeout
	root.get_node("EventBus").shot_fired.connect(_count_shot)
	_spawn_enemies(SPITTER_PATH, SPITTERS)
	while net.peers.size() >= 2:
		_hold_host_frame()
		await process_frame
	_info(
		(
			"spitters alive %d, enemy bolts fired %d, bot shots fired %d"
			% [_enemies().size(), _enemy_bolts, _bot_shots]
		)
	)
	net.leave()
	await create_timer(0.5).timeout


## Host, every frame: the humans can't be hurt, the bots take 1 per hit and are topped up, and
## only the client is hunted.
func _hold_host_frame() -> void:
	var own: Node = root.get_node_or_null(_level_path() + "/Players/1")
	if own != null:
		own.get_node("HitboxComponent").monitorable = false
	for player: Node in _players():
		var health: Node = player.get_node("HealthComponent")
		health.invulnerable = not player.get("is_bot")
		if player.get("is_bot"):
			player.set("team_id", BOT_TEAM)
			_top_up(health)
		# Enemies chase the nearest living player: only the client counts as one here.
		if player.get("is_bot") or player.name == "1":
			player.remove_from_group(LIVING_GROUP)
	for enemy: Node in _enemies():
		enemy.get_node("HealthComponent").invulnerable = true
		# On the bots' team, so the bots keep hunting the client instead of the spitters.
		enemy.get_node("HitboxComponent").team = StringName("team_%d" % BOT_TEAM)


## Host: every hit on `health` deals 1, and it never runs low enough to die.
func _top_up(health: Node) -> void:
	health.damage_taken_multiplier = TEST_DAMAGE_TAKEN
	if _needs_top_up(health):
		health.call("set_health", health.max_health)


## Host: whether a test target is low enough to top up.
func _needs_top_up(health: Node) -> bool:
	return health.current_health <= maxi(roundi(health.max_health * TOP_UP_SHARE), 3)


func _count_shot(shot: RefCounted) -> void:
	var shooter_id: int = shot.get("shooter_id")
	if shooter_id <= ENEMY_SHOOTER_BASE:
		_enemy_bolts += 1
	elif shooter_id < 0:
		_bot_shots += 1


func _run_client() -> void:
	var net: Node = root.get_node("NetworkManager")
	_configure_simulator(net)
	await create_timer(1.0).timeout
	_check(net.join("127.0.0.1", _port) == OK, "join() failed")
	await _wait_until(func() -> bool: return _own_player() != null, 15.0)
	_start_watching(net)
	await create_timer(3.0).timeout
	await _play()
	_report()
	net.leave()
	await create_timer(0.5).timeout


## The client's simulated connection, from the role's "latency,jitter,loss%" argument.
func _configure_simulator(net: Node) -> void:
	var sim: String = _args[2] if _args.size() > 2 else DEFAULT_SIM
	var parts: PackedStringArray = sim.split(",")
	var jitter: int = parts[1].to_int() if parts.size() > 1 else 0
	var loss: float = parts[2].to_float() / 100.0 if parts.size() > 2 else 0.0
	net.configure_simulator(parts[0].to_int(), jitter, loss)
	_info("client simulator %s (latency, jitter, loss %%)" % sim)


func _start_watching(net: Node) -> void:
	net.channel.event_received.connect(_on_event)
	physics_frame.connect(_on_physics_frame)
	var level: Node = root.get_node(_level_path())
	_meter = HitFeedbackMeter.new(_feedback_targets, _add)
	_meter.watch(
		level.get_node("Projectiles"), level.get_node("ProjectileSystem"), root.get_node("EventBus")
	)
	process_frame.connect(_meter.poll)
	_incoming = IncomingHitJudge.new(_own_positions, _add)
	_incoming.watch(level.get_node("Projectiles"))
	process_frame.connect(_on_process_frame)


## Strafes (half a second walking, half a second standing) and fires for _play_seconds, then
## waits a second so the last hits are confirmed and shown.
func _play() -> void:
	var end_msec: int = Time.get_ticks_msec() + roundi(_play_seconds * 1000.0)
	var direction: float = 1.0
	_firing = true
	while Time.get_ticks_msec() < end_msec:
		direction = -direction
		_move = Vector2(direction, 0.4 * direction).normalized()
		await create_timer(0.5).timeout
		_move = Vector2.ZERO
		await create_timer(0.5).timeout
	_firing = false
	await create_timer(1.0).timeout


## Runs before this tick's prediction.
func _on_physics_frame() -> void:
	_ticks += 1
	_record_own_position()
	_steer()


## Runs before this frame's _process, so the clock still has the present the last frame drew
## remote bullets at: every drawn frame is filed under it (a bullet fired point-blank is first
## drawn in the frame right after its tick, often before the next physics tick).
func _on_process_frame() -> void:
	_frames += 1
	var projectiles: Node = root.get_node_or_null(_level_path() + "/Projectiles")
	if projectiles != null:
		var player: Node2D = _own_player()
		var hitbox: Node = player.get_node("HitboxComponent") if player != null else null
		_incoming.record(_present(), projectiles, hitbox)


## Our view of the host's present tick (what our inputs are stamped with).
func _present() -> int:
	return roundi(root.get_node("NetworkManager").clock.server_tick_now())


## Where our own player is after the last input, filed under the tick the host files that input
## under (_stamp), then the stamp for the input this tick makes. A frame that runs several ticks
## stamps them all with one present; the host gives them the next free ticks, so this does too.
func _record_own_position() -> void:
	var player: Node2D = _own_player()
	if player == null:
		return
	if _stamp >= 0:
		_own_positions[_stamp] = player.get_node("HitboxComponent").call("center")
	_stamp = maxi(_present(), _stamp + 1)


## Moves as _play() says and aims at (and, while firing, shoots) the nearest target.
func _steer() -> void:
	var player: Node2D = _own_player()
	if player == null:
		return
	var command: RefCounted = _input_command_script.new()
	command.move = _move
	var target: Node2D = _nearest(_aim_targets(), player.global_position)
	if target != null:
		command.aim = (target.global_position - player.global_position).angle()
		command.buttons = _fire_button if _firing else 0
	player.get_node("PlayerInputSource").scripted = command


## What the client shoots at: the bots.
func _aim_targets() -> Array[Node]:
	return _bots()


## Whose health drops count as feedback for the client's hits: the bots.
func _feedback_targets() -> Array[Node]:
	return _bots()


func _bots() -> Array[Node]:
	var bots: Array[Node] = []
	for player: Node in _players():
		if player.get("is_bot"):
			bots.append(player)
	return bots


func _nearest(candidates: Array[Node], from: Vector2) -> Node2D:
	var best: Node2D = null
	for candidate: Node2D in candidates:
		if (
			best == null
			or from.distance_to(candidate.global_position) < from.distance_to(best.global_position)
		):
			best = candidate
	return best


func _on_event(topic: int, data: PackedByteArray) -> void:
	if topic != TOPIC or data.is_empty():
		return
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = data
	match buffer.get_u8():
		EVENT_HURT:
			if buffer.get_u8() == HURT_CONTACT:
				_on_contact_hurt(buffer)
			else:
				_incoming.on_hurt(buffer)

		EVENT_ENDED:
			_incoming.on_ended(buffer)


## An enemy's touch hurt us (scenario I judges these; H has no melee enemies).
func _on_contact_hurt(_buffer: StreamPeerBuffer) -> void:
	pass


func _report() -> void:
	_report_counts()
	var hits: int = _incoming.bot_hits()
	var share: float = IncomingHitJudge.share(_incoming.bot_fair, _incoming.bot_unfair)
	print("FAIRNESS METRIC bot_hits_on_client %d" % hits)
	print("FAIRNESS METRIC fair_share %.2f" % share)
	_check(hits >= MIN_HITS, "only %d bot hits on the client to judge" % hits)
	_check(share >= MIN_FAIR_SHARE, "only %.0f%% of bot hits were where we were" % (share * 100))
	var enemy_hits: int = _incoming.enemy_hits()
	var enemy_share: float = IncomingHitJudge.share(_incoming.enemy_fair, _incoming.enemy_unfair)
	print("FAIRNESS METRIC enemy_hits_on_client %d" % enemy_hits)
	print("FAIRNESS METRIC enemy_fair_share %.2f" % enemy_share)
	_check(enemy_hits >= MIN_ENEMY_HITS, "only %d enemy hits on the client to judge" % enemy_hits)
	_check(
		enemy_share >= MIN_FAIR_SHARE,
		"only %.0f%% of enemy hits were where we were" % (enemy_share * 100)
	)
	_report_incoming()
	_report_hit_feedback()


## What explains a low hit count: how slow our frames were, and hits that couldn't be judged.
func _report_counts() -> void:
	_info(
		(
			"%d frames for %d ticks; %d bullet hits on us, %d judged, %d without an own position"
			% [_frames, _ticks, _incoming.hurt_count, _incoming.judged(), _incoming.no_sample]
		)
	)


## Bullets that hit us: drawn on us when they hit (those we could draw in time), and the hurt
## sound right then. Point-blank hits before the bullet reached us (step 6 announces wind-up
## shots early) and hits while a knockback had moved us without our screen knowing yet are
## reported, not budgeted.
func _report_incoming() -> void:
	var share: float = IncomingHitJudge.share(_incoming.visible, _incoming.hidden)
	var hurt_p50: float = _percentile("hurt_feedback_frames", 0.5)
	_metric("bullet_hits_on_client", _incoming.bullet_hits())
	_metric("bullet_visible_share", share)
	_metric("bullet_hits_before_drawn", _incoming.never_drawn)
	_metric("bullet_hits_while_displaced", _incoming.displaced)
	_metric("hurt_feedback_frames_p50", hurt_p50)
	_metric("hurt_feedback_frames_p95", _percentile("hurt_feedback_frames", 0.95))
	_check(share >= MIN_VISIBLE_SHARE, "only %.0f%% of hits on us were drawn on us" % (share * 100))
	_check(
		hurt_p50 <= MAX_HURT_FEEDBACK_P50_FRAMES,
		"hurt sound %.0f frames after the bullet touched us (p50)" % hurt_p50
	)


## The client's own hit feedback: it must play within a frame of the bullet landing, and the host
## must agree with nearly every hit our screen showed.
func _report_hit_feedback() -> void:
	var p50: float = _percentile("hit_feedback_ms", 0.5)
	var p95: float = _percentile("hit_feedback_ms", 0.95)
	_metric("predicted_hits", _meter.predicted_hits())
	_metric("hit_feedback_ms_p50", p50)
	_metric("hit_feedback_ms_p95", p95)
	_metric("hit_feedback_unanswered", _meter.unanswered)
	_metric("hit_feedback_ambiguous", _meter.ambiguous)
	_metric("predicted_confirm_share", _meter.confirm_share())
	_check(
		_meter.predicted_hits() >= MIN_PREDICTED_HITS,
		"only %d predicted hits to time" % _meter.predicted_hits()
	)
	_check(p50 <= MAX_HIT_FEEDBACK_P50_MS, "own hits show after %.0f ms (p50)" % p50)
	_check(p95 <= MAX_HIT_FEEDBACK_P95_MS, "own hits show after %.0f ms (p95)" % p95)
	_check(
		_meter.confirm_share() >= MIN_CONFIRM_SHARE,
		"the host confirmed only %.0f%% of our shown hits" % (_meter.confirm_share() * 100)
	)


## Host: `count` enemies of `data_path` at the level's enemy spawn points nearest the client.
func _spawn_enemies(data_path: String, count: int) -> Array[Node]:
	var level: Node = root.get_node(_level_path())
	var client: Node2D = _client_on_host()
	var points: Array = level.call("enemy_spawn_positions")
	if client != null:
		points.sort_custom(
			func(a: Vector2, b: Vector2) -> bool:
				return (
					a.distance_squared_to(client.global_position)
					< b.distance_squared_to(client.global_position)
				)
		)
	var spawned: Array[Node] = []
	for i in count:
		var enemy: Node2D = (load(CHASER_SCENE_PATH) as PackedScene).instantiate()
		enemy.set("enemy_data", load(data_path))
		enemy.position = points[i % points.size()]
		level.call("add_enemy", enemy)
		spawned.append(enemy)
	return spawned


## Host: the client's player (the human that isn't the host).
func _client_on_host() -> Node2D:
	for player: Node in _players():
		if not player.get("is_bot") and player.name != "1":
			return player
	return null


func _enemies() -> Array[Node]:
	var enemies_root: Node = root.get_node_or_null(_level_path() + "/Enemies")
	return enemies_root.get_children() if enemies_root != null else []


func _players() -> Array[Node]:
	var players_root: Node = root.get_node_or_null(_level_path() + "/Players")
	return players_root.get_children() if players_root != null else []
