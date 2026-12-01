class_name WeaponSlotsHud
extends HBoxContainer
## Waves HUD strip at the bottom centre of the screen: one small box per weapon slot showing its
## key (1, 2, 3), the gun's name and its ammo on one line. The slot in hand is lit, the others
## dimmed, empty ones say so. Looks only: it reads your own (predicted) player.

const KEYS: Array[String] = ["1", "2", "3"]
const BOX_SIZE: Vector2 = Vector2(118, 0)
## Gap between the strip and the bottom edge (px). The "You're down" line sits just above it.
const BOTTOM_GAP: float = 8.0
const FONT_SIZE: int = 11
const ACTIVE_BORDER: Color = Color(1.0, 0.85, 0.35, 0.9)
const IDLE_BORDER: Color = Color(1, 1, 1, 0.12)
const FILL: Color = Color(0.08, 0.09, 0.12, 0.78)
const IDLE_ALPHA: float = 0.6
const EMPTY_ALPHA: float = 0.35

var _boxes: Array[PanelContainer] = []
var _names: Array[Label] = []
var _ammo: Array[Label] = []


## The ammo line of a holstered gun (`left` from WeaponSlots.ammo; FULL = never fired).
static func holstered_ammo(left: int) -> String:
	return "full" if left == WeaponSlots.FULL else "%d" % left


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -BOTTOM_GAP
	offset_bottom = -BOTTOM_GAP
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	for slot in WeaponSlots.COUNT:
		_add_box(slot)
	hide()


## Shows `player`'s slots (Waves only; Gun Game has one gun at a time).
func refresh(player: Player, is_waves: bool) -> void:
	visible = is_waves and player != null
	if not visible:
		return
	var arsenal: PlayerArsenal = player.get_loadout().arsenal
	var stats: Player.HudStats = player.hud_stats()
	for slot in WeaponSlots.COUNT:
		var index: int = arsenal.slots.weapon(slot)
		var active: bool = slot == arsenal.slots.active
		var empty: bool = index == WeaponSlots.EMPTY
		_names[slot].text = "Empty" if empty else arsenal.catalog.weapon(index).display_name
		if empty:
			_ammo[slot].text = ""
		elif active:
			_ammo[slot].text = "%d / %d" % [stats.ammo, stats.magazine]
		else:
			_ammo[slot].text = holstered_ammo(arsenal.slots.ammo[slot])
		var border: Color = ACTIVE_BORDER if active else IDLE_BORDER
		_boxes[slot].add_theme_stylebox_override("panel", _style(border))
		var alpha: float = EMPTY_ALPHA if empty else (1.0 if active else IDLE_ALPHA)
		_boxes[slot].modulate.a = alpha


func _add_box(slot: int) -> void:
	var box := PanelContainer.new()
	box.custom_minimum_size = BOX_SIZE
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)
	var key := _label(KEYS[slot], ACTIVE_BORDER)
	row.add_child(key)
	var top := _label("", Color.WHITE)
	top.clip_text = true
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(top)
	var ammo := _label("", Color(0.78, 0.84, 0.9))
	row.add_child(ammo)
	_boxes.append(box)
	_names.append(top)
	_ammo.append(ammo)


func _label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", color)
	return label


## A slim box: the menu box with less padding so each slot is one short line.
func _style(border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = HudMenu.box(FILL, border, 1, 5)
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style
