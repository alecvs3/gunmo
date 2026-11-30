class_name PetHudDock
extends PanelContainer
## Compact Waves-mode HUD dock showing the local player's active pet (mini animated PetPortrait),
## tier + live stat readout, and active teammate aura pills from PlayerLoadout.aura_flags.

var _portrait := PetPortrait.new()
var _title := Label.new()
var _stat := Label.new()
var _auras := HBoxContainer.new()
var _aura_pills: Dictionary = {}


func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -246.0
	offset_right = -16.0
	offset_top = -142.0
	offset_bottom = -64.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override(
		"panel", HudMenu.box(Color(0.08, 0.09, 0.12, 0.78), Color(1, 1, 1, 0.12), 1)
	)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	add_child(root)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	root.add_child(row)
	_portrait.custom_minimum_size = Vector2(44, 44)
	_portrait.show_pips = false
	row.add_child(_portrait)
	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text_col)
	_title.add_theme_font_size_override("font_size", 14)
	text_col.add_child(_title)
	_stat.add_theme_font_size_override("font_size", 12)
	_stat.add_theme_color_override("font_color", Color(0.78, 0.84, 0.9))
	text_col.add_child(_stat)
	_auras.add_theme_constant_override("separation", 4)
	root.add_child(_auras)
	_build_aura_pills()
	hide()


func _build_aura_pills() -> void:
	var specs: Array[Array] = [
		[PetAuraSystem.AURA_BANKER, "+$ Div", Color(1.0, 0.84, 0.25)],
		[PetAuraSystem.AURA_VANGUARD, "Rally", Color(1.0, 0.65, 0.3)],
		[PetAuraSystem.AURA_WARDEN, "Aegis", Color(0.42, 1.0, 0.65)],
		[PetAuraSystem.AURA_ARCANIST, "Hex", Color(0.55, 0.78, 1.0)],
	]
	for spec in specs:
		var lbl := Label.new()
		lbl.text = String(spec[1])
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", Color(spec[2]))
		lbl.add_theme_stylebox_override(
			"normal", HudMenu.box(Color(spec[2], 0.16), Color(spec[2], 0.55), 1, 4)
		)
		lbl.hide()
		_auras.add_child(lbl)
		_aura_pills[int(spec[0])] = lbl


func refresh(player: Player, is_waves: bool) -> void:
	if not is_waves or player == null:
		hide()
		return
	var loadout: PlayerLoadout = player.get_loadout()
	var pet: PetData = loadout.pet()
	var flags: int = loadout.aura_flags
	visible = pet != null or flags != 0
	if not visible:
		return
	_portrait.pet = pet
	_portrait.tier = loadout.pet_tier
	if pet != null:
		var num: String = PetTierRow.NUMERALS[clampi(loadout.pet_tier - 1, 0, 4)]
		_title.text = "%s · %s" % [pet.display_name, num]
		_title.add_theme_color_override("font_color", pet.color)
		_stat.text = _stat_line(pet, loadout, player.get_wallet().credits)
	else:
		_title.text = "Team Auras"
		_title.add_theme_color_override("font_color", Color.WHITE)
		_stat.text = "Press P to adopt a pet"
	for bit: int in _aura_pills.keys():
		(_aura_pills[bit] as Control).visible = (flags & bit) != 0


static func _stat_line(pet: PetData, loadout: PlayerLoadout, credits: int) -> String:
	var pm: PetModifiers = loadout.pet_mods
	if pet.kind == PetData.Kind.BANKER:
		var rate: int = 10 + pm.interest_rate_bonus
		var cap: int = 50 + loadout.path_mods.extra_interest_cap + pm.interest_cap_bonus
		var proj: int = mini((credits / 100) * rate, cap)
		return "+%d/w int · cap %d" % [proj, cap]
	if pet.kind == PetData.Kind.HEALER:
		return "Aegis +%d · HP ×%.2f" % [loadout.health.shield, pm.max_health_mult]
	return "Dmg ×%.2f · RoF ×%.2f" % [pm.damage_mult, pm.fire_rate_mult]
