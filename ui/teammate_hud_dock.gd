class_name TeammateHudDock
extends VBoxContainer
## Bottom-left Waves-mode HUD stack showing one TeammateCard per co-op teammate (excluding
## the local player). Hidden when playing solo or outside co-op Waves mode.

const EDGE: float = 16.0
const CARD_WIDTH: float = 242.0
const CARD_GAP: int = 6

var _cards: Dictionary = {}  ## peer_id: int -> TeammateCard


## Co-op teammates on the same team as `local_player`, humans first then by peer_id.
static func collect_teammates(tree: SceneTree, local_player: Player) -> Array[Player]:
	var found: Array[Player] = []
	if local_player == null:
		return found
	for node in tree.get_nodes_in_group(Groups.PLAYERS):
		var teammate := node as Player
		if teammate == null or teammate == local_player:
			continue
		if teammate.team_id != local_player.team_id:
			continue
		found.append(teammate)
	found.sort_custom(_comes_before)
	return found


static func _comes_before(a: Player, b: Player) -> bool:
	if a.is_bot != b.is_bot:
		return not a.is_bot
	return a.peer_id < b.peer_id


func _ready() -> void:
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = EDGE
	offset_right = EDGE + CARD_WIDTH
	offset_top = -EDGE
	offset_bottom = -EDGE
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", CARD_GAP)
	hide()


func refresh(tree: SceneTree, local_player: Player, is_waves: bool) -> void:
	if not is_waves or local_player == null:
		hide()
		return
	var teammates: Array[Player] = collect_teammates(tree, local_player)
	visible = not teammates.is_empty()
	if not visible:
		return
	_sync_cards(teammates)


func _sync_cards(teammates: Array[Player]) -> void:
	var seen: Dictionary = {}
	for teammate in teammates:
		seen[teammate.peer_id] = true
	for peer_id: int in _cards.keys():
		if not seen.has(peer_id):
			(_cards[peer_id] as Control).queue_free()
			_cards.erase(peer_id)
	for i in teammates.size():
		var teammate: Player = teammates[i]
		var card: TeammateCard = _cards.get(teammate.peer_id)
		if card == null:
			card = TeammateCard.new()
			add_child(card)
			_cards[teammate.peer_id] = card
		if card.get_index() != i:
			move_child(card, i)
		card.refresh(teammate)
