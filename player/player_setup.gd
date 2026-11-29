class_name PlayerSetup
extends RefCounted
## Wires a player's scene components, ownership flags, and host-side tracking on _ready().
## Keeps scene wiring out of player.gd so the main script stays focused on simulation and state.


static func configure(player: Player, is_owner: bool, is_server: bool) -> Node2D:
	var revive_ring := EnemyTelegraph.new()
	revive_ring.color = player.REVIVE_COLOR
	revive_ring.progress = player.revive_progress / 255.0
	player.add_child(PetFollower.new())
	player.add_child(revive_ring)
	var net_sync := player.get_node("PlayerNetSync") as PlayerNetSync
	_apply_look(player, net_sync)
	var hitbox: HitboxComponent = player.get_hitbox()
	hitbox.owner_id = player.peer_id
	hitbox.team = HitboxComponent.team_for(player.team_id)
	var net_entity := player.get_node("NetEntity") as NetEntity
	net_entity.owner_peer = player.peer_id
	net_sync.loadout.configure(player.player_data)
	net_sync.knockback.configure(
		player.player_data.knockback_friction,
		player.player_data.knockback_bounce,
		player.player_data.knockback_taken
	)
	_configure_ownership(player, net_entity, is_owner, is_server)
	player.add_to_group(Groups.PLAYERS)
	return revive_ring


static func configure_host(player: Player, on_died: Callable, on_commands: Callable) -> void:
	var net_sync := player.get_node("PlayerNetSync") as PlayerNetSync
	net_sync.health.reset()
	net_sync.health.died.connect(on_died)
	NetworkManager.channel.commands_received.connect(on_commands)
	if player.bot == null and player.peer_id != player.multiplayer.get_unique_id():
		var lag: LagCompensator = NetworkManager.lag_compensator
		player.timeline = PlayerTimeline.new(lag.max_rewind_ticks(), lag.victim_rewind_ticks())
	player.add_to_group(Groups.LIVING_PLAYERS)


static func find_by_id(tree: SceneTree, id: int) -> Player:
	for node in tree.get_nodes_in_group(Groups.PLAYERS):
		var player := node as Player
		if player != null and player.peer_id == id:
			return player
	return null


static func set_living(player: Player, alive: bool) -> void:
	if alive:
		player.add_to_group(Groups.LIVING_PLAYERS)
	else:
		player.remove_from_group(Groups.LIVING_PLAYERS)


static func set_revive_progress(ring: Node2D, progress_byte: int) -> void:
	var telegraph := ring as EnemyTelegraph
	if telegraph != null:
		telegraph.progress = progress_byte / 255.0


static func snap_display(player: Player) -> void:
	var delay := player.get_node("DisplayDelay") as DisplayDelay
	delay.snap()


static func _apply_look(player: Player, net_sync: PlayerNetSync) -> void:
	var looks: Array[CharacterLook] = player.player_data.all_looks()
	if player.look_index >= 0 and player.look_index < looks.size():
		net_sync.loadout.look.character = looks[player.look_index]
	else:
		net_sync.loadout.look.character = player.player_data.look_for(player.peer_id)


static func _configure_ownership(
	player: Player, net_entity: NetEntity, is_owner: bool, is_server: bool
) -> void:
	var spectate := player.get_node("PlayerSpectate") as PlayerSpectate
	spectate.configure(is_owner)
	var drawing := player.get_node("OwnPlayerDrawing") as OwnPlayerDrawing
	drawing.configure(is_owner, is_server)
	drawing.prediction.input_source.configure_queue(NetworkManager.config)
	var name_label := player.get_node("Visual/NameLabel") as Label
	name_label.text = player.display_name
	name_label.visible = not is_owner
	var delay := player.get_node("DisplayDelay") as DisplayDelay
	delay.enabled = not is_owner
	if is_owner and not is_server:
		net_entity.use_latest_states()
	player.set_physics_process(is_server or is_owner)
