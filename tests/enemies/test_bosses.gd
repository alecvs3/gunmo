extends GutTest

## The worst healing the waves can give a boss: this many supports beside it, in a wave at the
## catalog's regeneration and health caps.
const SUPPORTS_BESIDE: int = 2
## Most of its max health a boss may heal a second in that worst case (2.5% of the Warden's
## 7000 is 175 HP/s, about one player's damage). Before heal_received it was 19%.
const MOST_HEALED_SHARE: float = 0.025


func _phase(below: float, name: String = "") -> BossPhase:
	var phase := BossPhase.new()
	phase.health_below = below
	phase.display_name = name
	return phase


func _all_bosses() -> Array[EnemyData]:
	var found: Array[EnemyData] = []
	for res in ContentRegistry.load_all("res://enemies/data/bosses"):
		if res is EnemyData:
			found.append(res as EnemyData)
	return found


func _boss(boss_name: String) -> EnemyData:
	return load("res://enemies/data/bosses/%s.tres" % boss_name)


func _modifier_index(catalog: ModifierCatalog, display_name: String) -> int:
	for index in catalog.modifiers.size():
		if catalog.modifiers[index].display_name == display_name:
			return index
	return -1


func test_phase_follows_health() -> void:
	var phases: Array[BossPhase] = [_phase(1.0), _phase(0.6), _phase(0.25)]
	assert_eq(BossPhase.index_for(phases, 1.0), 0)
	assert_eq(BossPhase.index_for(phases, 0.61), 0)
	assert_eq(BossPhase.index_for(phases, 0.6), 1, "at the threshold it changes")
	assert_eq(BossPhase.index_for(phases, 0.3), 1)
	assert_eq(BossPhase.index_for(phases, 0.1), 2)
	assert_eq(BossPhase.index_for([] as Array[BossPhase], 0.5), 0, "not a boss")


func test_a_phase_replaces_movement_attack_and_speed() -> void:
	var data := EnemyData.new()
	data.movement = ChaseMovement.new()
	data.attack = MeleeAttack.new()
	var second: BossPhase = _phase(0.5)
	second.movement = KeepDistanceMovement.new()
	second.speed_multiplier = 1.5
	data.phases.assign([_phase(1.0), second])
	assert_eq(data.movement_in(0), data.movement, "a phase without parts keeps the plain ones")
	assert_eq(data.attack_in(1), data.attack)
	assert_eq(data.movement_in(1), second.movement)
	assert_eq(data.speed_in(1), 1.5)
	assert_eq(data.speed_in(9), 1.0)
	assert_true(data.is_boss())
	assert_false(EnemyData.new().is_boss())


func test_ring_volley_spreads_evenly_and_fires_unseen() -> void:
	var ring := VolleyAttack.new()
	ring.shots = 8
	ring.spread_degrees = 360.0
	var directions: Array[Vector2] = ring.directions(Vector2.RIGHT)
	assert_eq(directions.size(), 8)
	assert_almost_eq(directions[2].angle(), PI / 2.0, 1e-4)
	assert_true(ring.wants_to_attack(0.0, INF, false), "a ring needs no target in sight")
	assert_false(ring.needs_line_of_sight())


func test_fan_volley_is_centred_on_the_aim() -> void:
	var fan := VolleyAttack.new()
	fan.shots = 5
	fan.spread_degrees = 40.0
	fan.attack_range = 600.0
	var directions: Array[Vector2] = fan.directions(Vector2.UP)
	assert_almost_eq(directions[2].angle(), Vector2.UP.angle(), 1e-4, "middle shot at the aim")
	assert_almost_eq(directions[0].angle_to(directions[4]), deg_to_rad(40.0), 1e-4)
	assert_false(fan.wants_to_attack(0.0, 500.0, false), "aimed: needs to see")
	assert_false(fan.wants_to_attack(0.0, 700.0, true), "aimed: in range")
	assert_true(fan.wants_to_attack(0.0, 500.0, true))


func test_summon_waits_for_room() -> void:
	var summon := SummonAttack.new()
	summon.count = 4
	summon.max_alive = 30
	assert_true(summon.has_room(26))
	assert_false(summon.has_room(27))


func test_telegraph_byte_fills_over_the_windup() -> void:
	assert_eq(EnemyNetState.to_telegraph(0.0, 1.0), 0, "not winding up")
	assert_eq(EnemyNetState.to_telegraph(1.0, 1.0), 1, "just started")
	assert_eq(EnemyNetState.to_telegraph(0.5, 1.0), 16)
	assert_eq(EnemyNetState.to_telegraph(0.001, 1.0), 31, "about to fire")
	assert_eq(EnemyNetState.to_telegraph(0.5, 0.0), 0, "no windup")


func test_every_boss_has_telegraphed_phases() -> void:
	var all_bosses: Array[EnemyData] = _all_bosses()
	assert_gte(all_bosses.size(), 3, "discovers every boss .tres automatically")
	for boss in all_bosses:
		var boss_name: String = boss.display_name
		assert_gte(boss.phases.size(), 2, boss_name + " has at least 2 phases")
		assert_eq(boss.phases[0].health_below, 1.0, boss_name + " starts in phase 1")
		var telegraphed: int = 0
		for i in boss.phases.size():
			if i > 0:
				assert_lt(boss.phases[i].health_below, boss.phases[i - 1].health_below, boss_name)
			assert_false(boss.phases[i].display_name.is_empty(), boss_name + " phase names")
			if boss.attack_in(i).windup > 0.0:
				telegraphed += 1
		assert_gt(telegraphed, 0, boss_name + " telegraphs an attack")
		assert_gt(boss.body_scale, 1.5, boss_name + " is big")
		assert_true(boss.resource_path.begins_with(ChaserEnemy.DATA_FOLDER), "clients load it")


func test_bosses_come_at_10_20_25_30_and_the_titan_is_last() -> void:
	var schedule: WaveSchedule = load("res://modes/waves/data/default_waves.tres")
	assert_eq(schedule.boss_for(10), _boss("brood_mother"))
	assert_eq(schedule.boss_for(20), _boss("warden"))
	assert_eq(schedule.boss_for(25), _boss("overlord"))
	assert_eq(schedule.boss_for(30), _boss("buffalo_titan"))
	assert_eq(schedule.total_waves, 30, "the Titan's wave is the last: beating it wins")
	assert_true(_boss("buffalo_titan").ends_wave_on_death)
	assert_null(schedule.boss_for(11))
	assert_true(_boss("overlord").ends_wave_on_death, "beating it clears wave 25")
	assert_false(_boss("warden").ends_wave_on_death)
	var rng := RandomNumberGenerator.new()
	var model: DifficultyModel = DifficultyModel.load_default()
	var plan: Array[EnemyData] = WaveComposer.plan(schedule, model, 20, rng, WaveModifier.new())
	assert_eq(plan[0], _boss("warden"), "the boss comes first")
	assert_eq(plan.count(_boss("warden")), 1)


## Support pulses and Regenerating heal a share of max health, which a boss has a lot of.
func test_bosses_resist_percentage_healing() -> void:
	var support: EnemyData = load("res://enemies/data/support.tres")
	var pulse := support.attack as HealPulseAttack
	var catalog: ModifierCatalog = ModifierCatalog.load_default()
	for boss in _all_bosses():
		var boss_name: String = boss.display_name
		var health: int = roundi(boss.max_health * catalog.max_health_multiplier)
		var per_pulse: int = boss.received_heal(pulse.heal_amount(health))
		var healed: float = (
			SUPPORTS_BESIDE * per_pulse / pulse.interval
			+ catalog.max_regen_per_second * boss.heal_received * health
		)
		assert_lt(healed / health, MOST_HEALED_SHARE, boss_name + " must not out-heal players")


## The real enemy applies heal_received to both kinds of healing.
func test_a_boss_in_play_heals_slowly() -> void:
	var catalog: ModifierCatalog = ModifierCatalog.load_default()
	var warden: EnemyData = _boss("warden")
	var enemy: ChaserEnemy = (load("res://enemies/chaser.tscn") as PackedScene).instantiate()
	var regenerating: int = _modifier_index(catalog, "Regenerating")
	assert_gte(regenerating, 0, "the catalog has Regenerating")
	enemy.enemy_data = warden
	enemy.modifier_mask = 1 << regenerating
	add_child_autofree(enemy)
	var health: HealthComponent = enemy.get_node("HealthComponent")
	health.take_damage(2000)
	var before: int = health.current_health
	enemy.heal(700)
	assert_eq(health.current_health - before, warden.received_heal(700), "a support pulse")
	before = health.current_health
	await wait_physics_frames(60)
	var regen: float = catalog.combined(enemy.modifier_mask).regen_per_second
	var expected: float = regen * warden.heal_received * health.max_health
	assert_almost_eq(float(health.current_health - before), expected, 2.0, "a second of regen")


func test_boss_bar_title() -> void:
	assert_eq(BossBar.title("Warden", "Lockdown"), "Warden · Lockdown")
	assert_eq(BossBar.title("Warden", ""), "Warden")


## The Buffalo Titan charges (phases 1 and 3) and calls Chargers (phase 2). Its weakness is
## the wall: a head-on charge into one stuns it and it takes more damage, so sidestepping a
## charge near a wall is how players beat it. A classic boss: no revamped fight takes it over.
func test_the_buffalo_titan_charges_calls_the_herd_and_fears_walls() -> void:
	var titan: EnemyData = _boss("buffalo_titan")
	assert_eq(titan.revamp_boss_id, 0, "keeps its own phases")
	var stampede := titan.attack_in(0) as ChargeAttack
	var herd := titan.attack_in(1) as SummonAttack
	var rage := titan.attack_in(2) as ChargeAttack
	assert_not_null(stampede, "phase 1 charges")
	assert_not_null(herd, "phase 2 summons")
	assert_not_null(rage, "phase 3 charges")
	assert_eq(herd.into, load("res://enemies/data/charger.tres"), "the herd is Chargers")
	assert_gt(stampede.stun_damage_bonus, 0.0, "a stunned Titan takes more damage")
	assert_gt(stampede.dash_distance, 420.0, "charges farther than a Charger")
	assert_lt(rage.windup, stampede.windup, "enraged: shorter warnings")
	assert_lt(rage.interval, stampede.interval, "enraged: charges more often")
	assert_gt(titan.speed_in(2), 1.0, "enraged: faster")
	assert_gt(titan.max_health, _boss("overlord").max_health, "the toughest boss")
