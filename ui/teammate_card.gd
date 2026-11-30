class_name TeammateCard
extends PanelContainer
## One teammate's compact bottom-left HUD card: player sprite portrait on the left (spanning
## both rows), name + health bar in the middle, and pet (or muted default silhouette) + weapon
## stacked on the right.

const PANEL_NORMAL := Color(0.08, 0.09, 0.12, 0.80)
const BORDER_NORMAL := Color(1.0, 1.0, 1.0, 0.14)
const PANEL_DOWNED := Color(0.15, 0.08, 0.08, 0.85)
const BORDER_DOWNED := Color(0.95, 0.42, 0.32, 0.72)
const PANEL_OUT := Color(0.06, 0.06, 0.08, 0.65)
const BORDER_OUT := Color(1.0, 1.0, 1.0, 0.08)
const SLOT_FILL := Color(0.04, 0.05, 0.07, 0.72)
const SLOT_BORDER := Color(1.0, 1.0, 1.0, 0.10)
const BAR_BACK := Color(0.06, 0.07, 0.09, 0.88)
const HP_HIGH := Color(0.35, 0.85, 0.42, 1.0)
const HP_MID := Color(0.95, 0.72, 0.25, 1.0)
const HP_LOW := Color(0.90, 0.28, 0.30, 1.0)
const HP_REVIVE := Color(0.35, 0.95, 0.62, 1.0)
const HP_BLEED := Color(0.85, 0.26, 0.26, 1.0)


## Grayed-out, low-opacity default pet silhouette shown when a teammate has no pet.
class EmptyPetIcon:
	extends Control

	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.28
		var c: Vector2 = size * 0.5
		draw_circle(c, r * 1.12, Color(0.14, 0.16, 0.20, 0.48))
		draw_circle(c, r, Color(0.54, 0.57, 0.63, 0.42))
		draw_arc(c, r * 0.72, PI * 1.1, PI * 1.65, 10, Color(0.82, 0.85, 0.90, 0.26), 1.4)
		var eye_y: float = c.y - r * 0.12
		var eye_dx: float = r * 0.32
		draw_circle(Vector2(c.x - eye_dx, eye_y), r * 0.16, Color(0.18, 0.20, 0.24, 0.55))
		draw_circle(Vector2(c.x + eye_dx, eye_y), r * 0.16, Color(0.18, 0.20, 0.24, 0.55))


var _sprite := TextureRect.new()
var _name_label := Label.new()
var _health_bar := ProgressBar.new()
var _health_text := Label.new()
var _pet_portrait := PetPortrait.new()
var _empty_pet := EmptyPetIcon.new()
var _weapon_pic := ShopGunPicture.new()
var _panel_style: StyleBoxFlat
var _bar_fill: StyleBoxFlat


## Health bar text for a teammate: HP (with shield), downed bleed/revive status, or OUT.
static func status_text(
	hp: int, max_hp: int, shield: int, alive: bool, down_left: int, revive_progress: int
) -> String:
	if alive:
		if shield > 0:
			return "%d/%d +%d" % [hp, max_hp, shield]
		return "%d/%d" % [hp, max_hp]
	if down_left > 0:
		if revive_progress > 0:
			return "REV %d%%" % roundi(revive_progress / 2.55)
		return "DOWN %d%%" % roundi(down_left / 2.55)
	return "OUT"


## Health bar colour based on alive HP ratio or downed bleed/revive state.
static func bar_color(ratio: float, alive: bool, down_left: int, revive_progress: int) -> Color:
	if not alive:
		if down_left > 0:
			return HP_REVIVE if revive_progress > 0 else HP_BLEED
		return HP_LOW
	if ratio >= 0.5:
		return HP_HIGH
	if ratio >= 0.25:
		return HP_MID
	return HP_LOW


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_style = _card_style(PANEL_NORMAL, BORDER_NORMAL)
	add_theme_stylebox_override("panel", _panel_style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)
	row.add_child(_build_sprite_slot())
	row.add_child(_build_center_col())
	row.add_child(_build_right_col())


func _build_sprite_slot() -> PanelContainer:
	var frame := _slot_frame(Vector2(48, 48), 6, 3.0)
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sprite.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_sprite)
	return frame


func _build_center_col() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.custom_minimum_size = Vector2(118, 48)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	_name_label.custom_minimum_size = Vector2(0, 22)
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.clip_text = true
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.add_theme_font_size_override("font_size", 13)
	_name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_name_label.add_theme_constant_override("outline_size", 3)
	col.add_child(_name_label)
	col.add_child(_build_health_row())
	return col


func _build_health_row() -> CenterContainer:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(118, 22)
	_health_bar.custom_minimum_size = Vector2(118, 16)
	_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_bar.show_percentage = false
	_health_bar.add_theme_stylebox_override("background", _bar_style(BAR_BACK))
	_bar_fill = _bar_style(HP_HIGH)
	_health_bar.add_theme_stylebox_override("fill", _bar_fill)
	_health_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_health_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_health_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_health_text.add_theme_font_size_override("font_size", 10)
	_health_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_health_text.add_theme_constant_override("outline_size", 2)
	_health_bar.add_child(_health_text)
	holder.add_child(_health_bar)
	return holder


func _build_right_col() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.custom_minimum_size = Vector2(44, 48)
	col.add_theme_constant_override("separation", 4)
	var pet_slot := _slot_frame(Vector2(44, 22), 5, 1.0)
	_pet_portrait.show_pips = false
	_pet_portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pet_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pet_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pet_slot.add_child(_pet_portrait)
	_empty_pet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty_pet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty_pet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pet_slot.add_child(_empty_pet)
	col.add_child(pet_slot)
	var weapon_slot := _slot_frame(Vector2(44, 22), 5, 2.0)
	_weapon_pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_weapon_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon_slot.add_child(_weapon_pic)
	col.add_child(weapon_slot)
	return col


func refresh(teammate: Player) -> void:
	var loadout: PlayerLoadout = teammate.get_loadout()
	_name_label.text = teammate.display_name if teammate.display_name != "" else "Teammate"
	_sprite.texture = loadout.look.texture if loadout.look != null else null
	_refresh_health(teammate, loadout)
	_refresh_gear(loadout)
	_refresh_state_style(teammate)


func _refresh_health(teammate: Player, loadout: PlayerLoadout) -> void:
	var hp: int = loadout.health.current_health
	var max_hp: int = maxi(loadout.health.max_health, 1)
	var shield: int = loadout.health.shield
	var ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
	if teammate.is_alive:
		_health_bar.max_value = float(max_hp)
		_health_bar.value = float(hp)
	elif teammate.down_left > 0:
		_health_bar.max_value = 255.0
		_health_bar.value = (
			float(teammate.revive_progress)
			if teammate.revive_progress > 0
			else float(teammate.down_left)
		)
	else:
		_health_bar.max_value = 1.0
		_health_bar.value = 0.0
	_bar_fill.bg_color = bar_color(
		ratio, teammate.is_alive, teammate.down_left, teammate.revive_progress
	)
	_health_text.text = status_text(
		hp, max_hp, shield, teammate.is_alive, teammate.down_left, teammate.revive_progress
	)


func _refresh_gear(loadout: PlayerLoadout) -> void:
	var pet: PetData = loadout.pet()
	_pet_portrait.visible = pet != null
	_empty_pet.visible = pet == null
	if pet != null:
		_pet_portrait.pet = pet
		_pet_portrait.tier = loadout.pet_tier
	var weapon: WeaponData = loadout.arsenal.current_weapon()
	_weapon_pic.model = weapon.held_model if weapon != null else null


func _refresh_state_style(teammate: Player) -> void:
	var downed: bool = not teammate.is_alive and teammate.down_left > 0
	var out: bool = not teammate.is_alive and teammate.down_left <= 0
	if downed:
		_panel_style.bg_color = PANEL_DOWNED
		_panel_style.border_color = BORDER_DOWNED
		_sprite.modulate = Player.DOWNED_TINT
		modulate.a = 1.0
	elif out:
		_panel_style.bg_color = PANEL_OUT
		_panel_style.border_color = BORDER_OUT
		_sprite.modulate = Player.DOWNED_TINT
		modulate.a = 0.62
	else:
		_panel_style.bg_color = PANEL_NORMAL
		_panel_style.border_color = BORDER_NORMAL
		_sprite.modulate = Color.WHITE
		modulate.a = 1.0


static func _slot_frame(min_size: Vector2, radius: int, pad: float) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size = min_size
	var style := StyleBoxFlat.new()
	style.bg_color = SLOT_FILL
	style.border_color = SLOT_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(pad)
	frame.add_theme_stylebox_override("panel", style)
	return frame


static func _card_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


static func _bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	return style
