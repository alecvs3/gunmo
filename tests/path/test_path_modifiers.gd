extends GutTest
## PR 3: PathModifiers compilation, weapon-tag & pet-kind filtering, PlayerStats weapon mods,
## PathDamage deterministic resolution, and WavePathRuntime procs/buffs.

const PLAYER_SCENE: PackedScene = preload("res://player/player.tscn")
const SHOTGUN_DATA: WeaponData = preload("res://weapons/data/shotgun.tres")
const RIFLE_DATA: WeaponData = preload("res://weapons/data/rifle.tres")


func test_weapon_tag_and_pet_kind_filtering() -> void:
	var wizard := WizardData.new()
	var soldier := SoldierData.new()

	var node := PathNode.new()
	var stat := StatEffect.new()
	stat.stat = UpgradeData.Stat.RELOAD_SPEED
	stat.amount = 0.25
	stat.weapon_tags.assign([&"shotgun"])

	var wmod := WeaponModEffect.new()
	wmod.weapon_tags.assign([&"shotgun"])
	wmod.extra_pellets = 2
	wmod.spread_multiplier = 0.7

	var pmod := PetModEffect.new()
	pmod.pet_kind = PetModEffect.PetKind.WIZARD
	pmod.arc_cooldown_multiplier = 0.25
	pmod.extra_arc_jumps = 2

	node.effects.assign([stat, wmod, pmod])
	var tree := PathTree.new()
	tree.nodes.assign([node])
	var owned: PackedByteArray = PathMask.with_bit(PathMask.empty(), 0)

	var matching: PathModifiers = PathModifiers.compile(tree, owned, SHOTGUN_DATA, wizard)
	assert_almost_eq(matching.stat_bonuses[UpgradeData.Stat.RELOAD_SPEED], 0.25, 1e-6)
	assert_eq(matching.extra_pellets, 2)
	assert_almost_eq(matching.spread_multiplier, 0.7, 1e-6)
	assert_almost_eq(matching.arc_cooldown_multiplier, 0.25, 1e-6)
	assert_eq(matching.extra_arc_jumps, 2)

	var non_matching: PathModifiers = PathModifiers.compile(tree, owned, RIFLE_DATA, soldier)
	assert_eq(non_matching.stat_bonuses[UpgradeData.Stat.RELOAD_SPEED], 0.0)
	assert_eq(non_matching.extra_pellets, 0)
	assert_almost_eq(non_matching.arc_cooldown_multiplier, 1.0, 1e-6)
	assert_eq(non_matching.extra_arc_jumps, 0)


func test_effective_weapon_applies_mods_and_clamps_pellets() -> void:
	var catalog: ShopCatalog = ShopCatalog.load_default()
	var levels := PackedByteArray()
	levels.resize(ShopCatalog.MAX_UPGRADES)

	var mods := PathModifiers.new()
	mods.extra_pellets = 20  # 6 + 20 = 26 -> must clamp to Shot.MAX_PELLETS (16)
	mods.extra_pierce = 2
	mods.spread_multiplier = 0.5
	mods.damage_type_override = DamageType.Type.PIERCE

	var eff: WeaponData = PlayerStats.effective_weapon(
		SHOTGUN_DATA, catalog, levels, mods.stat_bonuses, mods
	)
	assert_eq(eff.pellets, Shot.MAX_PELLETS)
	assert_eq(eff.pierce, 2)
	assert_almost_eq(eff.spread, SHOTGUN_DATA.spread * 0.5, 1e-6)
	assert_eq(eff.damage_type, DamageType.Type.PIERCE)


func test_path_damage_deterministic_crit_and_bonuses() -> void:
	var shot := Shot.new()
	shot.damage = 100
	var mods := PathModifiers.new()
	mods.crit_chance = 1.0
	mods.crit_multiplier = 2.0
	assert_eq(PathDamage.resolve(shot, null, mods, 42, 10), 200)

	mods.crit_chance = 0.5
	var first: int = PathDamage.resolve(shot, null, mods, 99, 123)
	var second: int = PathDamage.resolve(shot, null, mods, 99, 123)
	assert_eq(first, second, "seeded crit is deterministic")


func test_wave_path_runtime_triggers_temp_buff_and_credits() -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	var loadout: PlayerLoadout = player.get_loadout()
	var buff_proc := CombatProcEffect.new()
	buff_proc.trigger = CombatProcEffect.Trigger.ON_KILL
	buff_proc.action = CombatProcEffect.Action.TEMP_BUFF_FIRE_RATE
	buff_proc.magnitude = 0.25
	buff_proc.duration_seconds = 2.0
	buff_proc.cooldown_seconds = 5.0

	var credit_proc := CombatProcEffect.new()
	credit_proc.trigger = CombatProcEffect.Trigger.ON_KILL
	credit_proc.action = CombatProcEffect.Action.GRANT_CREDITS
	credit_proc.magnitude = 15.0

	var node := PathNode.new()
	node.effects.assign([buff_proc, credit_proc])
	var tree := PathTree.new()
	tree.nodes.assign([node])
	loadout.path_tree = tree
	loadout.load_path(PathMask.with_bit(PathMask.empty(), 0), 0, 0)
	loadout.set_buff_source(&"soldier", 0.10, 0.0, 0.0)

	var runtime := WavePathRuntime.new(null)
	add_child_autofree(runtime)
	runtime.trigger_procs(player, CombatProcEffect.Trigger.ON_KILL, Vector2.ZERO, 100)
	assert_almost_eq(loadout.fire_rate_bonus, 0.35, 1e-6, "composes with soldier buff")
	assert_eq(player.get_wallet().credits, 15)

	# Second trigger during 5s cooldown must NOT stack buff_proc again.
	runtime.trigger_procs(player, CombatProcEffect.Trigger.ON_KILL, Vector2.ZERO, 110)
	assert_almost_eq(loadout.fire_rate_bonus, 0.35, 1e-6, "cooldown prevents double-stack")
	assert_eq(player.get_wallet().credits, 30)
