class_name PathStatsDrawer
extends PanelContainer
## Collapsible left-side Build Stats & Synergies summary drawer showing compiled PathModifiers
## bonuses and owned Capstone/Notable highlights. Hidden by default.

const DRAWER_WIDTH: float = 228.0
const STAT_LABELS: Array[String] = [
	"Damage",
	"Fire Rate",
	"Magazine",
	"Reload Speed",
	"Move Speed",
	"Max Health",
	"Knockback",
]

var _summary := HudMenu.label("", 12, Color(0.92, 0.94, 0.98, 0.95))
var _highlights := HudMenu.label("", 12, HudMenu.GOLD)


func _ready() -> void:
	visible = false
	custom_minimum_size.x = DRAWER_WIDTH
	add_theme_stylebox_override("panel", PathPalette.glass_box(PathPalette.GLASS_BORDER, 1, 6))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	scroll.add_child(col)
	var heading := HudMenu.label("BUILD STATS", 14, HudMenu.GOLD)
	col.add_child(heading)
	col.add_child(_summary)
	var sep := HSeparator.new()
	col.add_child(sep)
	col.add_child(HudMenu.label("OWNED KEY NODES", 12, HudMenu.MUTED))
	col.add_child(_highlights)


func update_stats(
	tree: PathTree, progress: PathProgress, weapon: WeaponData = null, pet: PetData = null
) -> void:
	var mods: PathModifiers = PathModifiers.compile(tree, progress.owned_mask, weapon, pet)
	_summary.text = format_modifiers(mods)
	_highlights.text = format_key_nodes(tree, progress.owned_mask)


static func format_modifiers(mods: PathModifiers) -> String:
	var lines: PackedStringArray = []
	for i in mini(mods.stat_bonuses.size(), STAT_LABELS.size()):
		if absf(mods.stat_bonuses[i]) > 0.0001:
			lines.append("%s: +%d%%" % [STAT_LABELS[i], roundi(mods.stat_bonuses[i] * 100.0)])
	if mods.shop_price_multiplier < 0.999:
		lines.append("Shop Discount: -%d%%" % roundi((1.0 - mods.shop_price_multiplier) * 100.0))
	if mods.extra_boss_cores > 0:
		lines.append("Boss Cores: +%d" % mods.extra_boss_cores)
	if mods.damage_taken_multiplier < 0.999:
		lines.append("Damage Taken: -%d%%" % roundi((1.0 - mods.damage_taken_multiplier) * 100.0))
	if mods.crit_chance > 0.001:
		lines.append("Crit Chance: +%d%%" % roundi(mods.crit_chance * 100.0))
	if mods.extra_pellets > 0:
		lines.append("Extra Pellets: +%d" % mods.extra_pellets)
	if mods.extra_pierce > 0:
		lines.append("Extra Pierce: +%d" % mods.extra_pierce)
	if mods.pet_cooldown_multiplier < 0.999:
		lines.append("Pet Cooldowns: -%d%%" % roundi((1.0 - mods.pet_cooldown_multiplier) * 100.0))
	return "\n".join(lines) if not lines.is_empty() else "No active Path bonuses yet."


static func format_key_nodes(tree: PathTree, owned_mask: PackedByteArray) -> String:
	var names: PackedStringArray = []
	for idx in PathMask.indices(owned_mask):
		var n: PathNode = tree.node(idx)
		if (
			n != null
			and n.kind in [PathNode.Kind.CAPSTONE, PathNode.Kind.BRIDGE, PathNode.Kind.NOTABLE]
		):
			names.append("• " + n.display_name)
	return "\n".join(names) if not names.is_empty() else "None unlocked yet."
