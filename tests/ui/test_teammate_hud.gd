extends GutTest
## Teammate HUD dock & card: status formatting, bar colours, teammate ordering, pet placeholder
## vs live pet, weapon display, and bottom-left layout fit at the smallest canvas.

const PLAYER_SCENE: PackedScene = preload("res://player/player.tscn")


func _spawn_player(id: int, label: String, bot_flag: bool = false, team: int = 0) -> Player:
	var p := PLAYER_SCENE.instantiate() as Player
	p.name = str(id)
	p.display_name = label
	p.is_bot = bot_flag
	p.team_id = team
	add_child_autofree(p)
	return p


func test_status_text_covers_alive_shield_downed_and_out() -> void:
	assert_eq(TeammateCard.status_text(80, 100, 0, true, 0, 0), "80/100")
	assert_eq(TeammateCard.status_text(80, 100, 25, true, 0, 0), "80/100 +25")
	assert_eq(TeammateCard.status_text(0, 100, 0, false, 128, 0), "DOWN 50%")
	assert_eq(TeammateCard.status_text(0, 100, 0, false, 128, 255), "REV 100%")
	assert_eq(TeammateCard.status_text(0, 100, 0, false, 0, 0), "OUT")


func test_bar_color_tracks_health_and_downed_states() -> void:
	assert_eq(TeammateCard.bar_color(0.75, true, 0, 0), TeammateCard.HP_HIGH)
	assert_eq(TeammateCard.bar_color(0.35, true, 0, 0), TeammateCard.HP_MID)
	assert_eq(TeammateCard.bar_color(0.15, true, 0, 0), TeammateCard.HP_LOW)
	assert_eq(TeammateCard.bar_color(0.0, false, 100, 0), TeammateCard.HP_BLEED)
	assert_eq(TeammateCard.bar_color(0.0, false, 100, 80), TeammateCard.HP_REVIVE)


func test_collect_teammates_filters_and_orders_humans_before_bots() -> void:
	var local: Player = _spawn_player(1, "Host", false, 0)
	var bot: Player = _spawn_player(-1, "Bot 1", true, 0)
	var p3: Player = _spawn_player(3, "Yusuf", false, 0)
	var p2: Player = _spawn_player(2, "Alex", false, 0)
	var enemy_team: Player = _spawn_player(4, "Rival", false, 2)
	var found: Array[Player] = TeammateHudDock.collect_teammates(get_tree(), local)
	assert_eq(found, [p2, p3, bot] as Array[Player])
	assert_false(found.has(local))
	assert_false(found.has(enemy_team))


func test_card_shows_empty_pet_then_live_pet_and_weapon() -> void:
	var mate: Player = _spawn_player(2, "Alex")
	var card := TeammateCard.new()
	add_child_autofree(card)
	card.refresh(mate)
	assert_false(card._pet_portrait.visible, "no pet yet hides live portrait")
	assert_true(card._empty_pet.visible, "no pet shows grayed placeholder")
	assert_not_null(card._weapon_pic.model, "equipped weapon model is shown")
	assert_not_null(card._sprite.texture, "player sprite texture is shown")
	mate.get_loadout().buy_pet_tier(0)
	card.refresh(mate)
	assert_true(card._pet_portrait.visible, "adopting a pet shows live portrait")
	assert_false(card._empty_pet.visible, "adopting a pet hides placeholder")
	assert_eq(card._pet_portrait.tier, 1)


func test_dock_hides_outside_waves_and_fits_smallest_canvas() -> void:
	var frame := Control.new()
	frame.size = Vector2(768, 432)
	add_child_autofree(frame)
	var dock := TeammateHudDock.new()
	frame.add_child(dock)
	var local: Player = _spawn_player(1, "Host")
	_spawn_player(2, "Alex")
	_spawn_player(3, "Yusuf")
	_spawn_player(-1, "Bot 1", true)
	dock.refresh(get_tree(), local, false)
	assert_false(dock.visible, "hidden outside Waves mode")
	dock.refresh(get_tree(), local, true)
	assert_true(dock.visible, "shown in Waves with teammates")
	for _i in 3:
		await get_tree().process_frame
	var screen := Rect2(Vector2.ZERO, frame.size)
	assert_true(screen.grow(1.0).encloses(dock.get_global_rect()), "dock fits 768x432")
