class_name PathPanel
extends HudMenu
## The Path window (O, Waves): Enshrouded-style radial constellation board (PathBoard) with
## real-time search, collapsible Build Stats drawer (PathStatsDrawer), goal bookmarking with
## 1-click Quick-Step bar, node detail card (PathDetail), and host-confirmed unlock VFX/SFX.

const PIP_GAP: float = 8.0
const PIP_RADIUS: float = 2.5

var _tree: PathTree = PathTree.load_default()
var _selected: int = 0
var _bookmarked: int = -1
var _wave: int = 0
var _total_waves: int = 0
var _last_progress := PathProgress.new()
var _last_in_break: bool = false
## The match's steps per break (MatchNetState.path_steps, 0 = no limit), and this player's own
## limit with their pet's extra steps (PathRules.steps_limit).
var _match_steps: int = 1
var _steps: int = 1
var _quick_next: int = -1

var _board := PathBoard.new()
var _detail := PathDetail.new()
var _stats := PathStatsDrawer.new()
var _search := LineEdit.new()
var _stats_btn := Button.new()
var _fit_btn := Button.new()
var _cores := HudMenu.label("", 18, HudMenu.GOLD)
var _wave_label := HudMenu.label("", 13, HudMenu.GOLD)
var _quick_bar := HBoxContainer.new()
var _quick_label := HudMenu.label("", 12, PathTokenArt.SELECTED)
var _quick_btn := Button.new()
var _pips := Control.new()


## What this break's step looks like: outside breaks, used, or still free.
static func step_text(in_break: bool, stepped: bool) -> String:
	if not in_break:
		return "The Path opens between waves: one step per break."
	if stepped:
		return "You took this break's step. The next one comes after the next wave."
	return "One step this break. Steps are permanent for the run."


func _action() -> StringName:
	return &"path"


func _hint_text() -> String:
	return "O: Path"


func _hint_slot() -> int:
	return 2


func _input(event: InputEvent) -> void:
	if _open and event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_ESCAPE and (_search.has_focus() or not _search.text.is_empty()):
			_search.text = ""
			_search.release_focus()
			_board.set_filters("", &"", false)
			get_viewport().set_input_as_handled()
			return
		if key.keycode == KEY_SLASH and not _search.has_focus():
			_search.grab_focus()
			get_viewport().set_input_as_handled()
			return
	super(event)


func _build_content(into: PanelContainer) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	into.add_child(column)
	column.add_child(_build_header())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	column.add_child(body)
	body.add_child(_stats)
	_board.setup(_tree)
	_board.node_selected.connect(_select)
	_board.node_take_triggered.connect(_take_index)
	_board.node_bookmarked.connect(_toggle_bookmark)
	body.add_child(_board)
	_detail.take_pressed.connect(_take_pressed)
	_detail.bookmark_pressed.connect(_toggle_bookmark_selected)
	body.add_child(_detail)
	column.add_child(_build_quick_bar())
	column.add_child(_build_footer())
	_show(PathProgress.new(), false, {})


func _refresh(player: Player) -> void:
	var in_break: bool = _phase == GameMode.Phase.BREAK
	var progress: PathProgress = player.get_loadout().path
	_steps = PathRules.steps_limit(_match_steps, player.get_loadout().pet_mods.extra_path_steps)
	if _board.sync_unlock_vfx(progress.owned_mask) > 0:
		_sound.play(_sounds.bought)
	_show(progress, in_break, _team_owners(player), player)


func _on_match_state_changed(state: RefCounted) -> void:
	super(state)
	var match_state := state as MatchNetState
	_match_steps = match_state.path_steps
	if match_state.wave != _wave or match_state.total_waves != _total_waves:
		_wave = match_state.wave
		_total_waves = match_state.total_waves
		_wave_label.text = "Wave %d / %d" % [_wave, _total_waves]
		_pips.custom_minimum_size = Vector2(_total_waves * PIP_GAP, PIP_GAP * 2.0)
		_pips.queue_redraw()


func _select(index: int) -> void:
	_selected = index
	_sound.play(_sounds.click)
	_show_detail(_last_progress, _last_in_break)


func _take_pressed() -> void:
	_take_index(_selected)


func _take_index(index: int) -> void:
	_sound.play(_sounds.click)
	EventBus.path_step_requested.emit(index)


func _toggle_bookmark_selected() -> void:
	_toggle_bookmark(_selected)


func _toggle_bookmark(index: int) -> void:
	_bookmarked = -1 if _bookmarked == index else index
	_board.set_bookmarked(_bookmarked)
	_sound.play(_sounds.click)
	_update_quick_bar(_last_progress, _last_in_break)
	_show_detail(_last_progress, _last_in_break)


func _show_detail(progress: PathProgress, in_break: bool) -> void:
	_detail.show_node(_tree, _selected, progress, in_break, _selected == _bookmarked, _steps)


## Node index -> names of the other players who own it.
func _team_owners(local: Player) -> Dictionary:
	var owners: Dictionary = {}
	for node in get_tree().get_nodes_in_group(Groups.PLAYERS):
		var player := node as Player
		if player == null or player == local:
			continue
		var other_path: PathProgress = player.get_loadout().path
		for i in _tree.nodes.size():
			if other_path.owns(i):
				owners.get_or_add(i, [] as Array[String]).append(player.display_name)
	return owners


func _show(
	progress: PathProgress, in_break: bool, owners: Dictionary, player: Player = null
) -> void:
	_last_progress = progress
	_last_in_break = in_break
	_cores.text = PathDetail.cores_text(progress.cores)
	_board.show_state(progress, in_break, _selected, owners, _steps)
	_show_detail(progress, in_break)
	if _stats.visible:
		if player != null:
			_stats.update_stats(
				_tree,
				progress,
				player.get_loadout().arsenal.current_weapon(),
				player.get_loadout().pet()
			)
		else:
			_stats.update_stats(_tree, progress)
	_update_quick_bar(progress, in_break)


func _update_quick_bar(progress: PathProgress, in_break: bool) -> void:
	var info: Dictionary = _board.quick_step_info(progress, in_break)
	if info.is_empty():
		_quick_next = -1
		_quick_bar.visible = false
		return
	_quick_next = int(info["next"])
	_quick_label.text = String(info["text"])
	_quick_btn.disabled = not bool(info["can_take"])
	_quick_bar.visible = true


func _on_quick_take() -> void:
	if _quick_next >= 0:
		_take_index(_quick_next)


func _on_search_changed(text: String) -> void:
	_board.set_filters(text, &"", false)


func _on_stats_toggled() -> void:
	_stats.visible = not _stats.visible
	if _stats.visible:
		_stats.update_stats(_tree, _last_progress)


func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	var title := label("THE PATH", 22, GOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(title)
	_search.placeholder_text = "Search nodes, guns, pets (/)"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.custom_minimum_size = Vector2(100, 28)
	PathPalette.style_search(_search)
	_search.text_changed.connect(_on_search_changed)
	header.add_child(_search)
	_stats_btn.text = "Stats"
	_stats_btn.custom_minimum_size = Vector2(58, 28)
	PathPalette.style_button(_stats_btn)
	_stats_btn.pressed.connect(_on_stats_toggled)
	header.add_child(_stats_btn)
	_fit_btn.text = "Fit"
	_fit_btn.custom_minimum_size = Vector2(48, 28)
	PathPalette.style_button(_fit_btn)
	_fit_btn.pressed.connect(_board.fit_view)
	header.add_child(_fit_btn)
	_cores.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(_cores)
	return header


func _build_quick_bar() -> Control:
	_quick_bar.visible = false
	_quick_bar.add_theme_constant_override("separation", 8)
	_quick_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick_bar.add_child(_quick_label)
	_quick_btn.text = "Take Next"
	_quick_btn.custom_minimum_size = Vector2(88, 26)
	PathPalette.style_button(_quick_btn, PathPalette.PREVIEW_CYAN)
	_quick_btn.pressed.connect(_on_quick_take)
	_quick_bar.add_child(_quick_btn)
	return _quick_bar


func _build_footer() -> Control:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	for look in PathTokenArt.NAMES.size():
		var key := label("● " + PathTokenArt.NAMES[look], 11, PathTokenArt.COLOURS[look])
		key.autowrap_mode = TextServer.AUTOWRAP_OFF
		footer.add_child(key)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(gap)
	_wave_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	footer.add_child(_wave_label)
	_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pips.draw.connect(_draw_pips)
	footer.add_child(_pips)
	return footer


func _draw_pips() -> void:
	var middle: float = _pips.size.y / 2.0
	for i in _total_waves:
		var wave: int = i + 1
		var colour := Color(GOLD, 0.25)
		if wave < _wave:
			colour = Color(GOLD, 0.7)
		elif wave == _wave:
			colour = Color.WHITE
		var at := Vector2(PIP_GAP * (i + 0.5), middle)
		_pips.draw_circle(
			at, PIP_RADIUS * (1.5 if wave == _wave else 1.0), colour, true, -1.0, true
		)
