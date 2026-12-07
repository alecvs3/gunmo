extends GutTest

const TYPES: Array[String] = [
	"grunt",
	"runner",
	"brute",
	"shooter",
	"tank",
	"swarmer",
	"splitter",
	"support",
	"charger",
	"bomber",
	"shielder",
	"gunner",
	"flanker",
	"hive",
]
const DEFAULT_SCHEDULE: String = "res://modes/waves/data/default_waves.tres"
## Types the waves never buy directly (they come from others).
const SPAWNED_ONLY: Array[String] = ["splitling", "drone"]


func _load(type_name: String) -> EnemyData:
	return load("res://enemies/data/%s.tres" % type_name)


func test_every_type_is_complete() -> void:
	for type_name in TYPES + SPAWNED_ONLY:
		var data: EnemyData = _load(type_name)
		assert_false(data.display_name.is_empty(), type_name)
		assert_gt(data.max_health, 0, type_name)
		assert_gt(data.move_speed, 0.0, type_name)
		assert_gt(data.spawn_weight, 0.0, type_name)
		assert_gt(data.bounty, 0, type_name)


func test_types_play_differently() -> void:
	var grunt: EnemyData = _load("grunt")
	var runner: EnemyData = _load("runner")
	var brute: EnemyData = _load("brute")
	assert_gt(runner.move_speed, grunt.move_speed, "runner is faster")
	assert_lt(runner.max_health, grunt.max_health, "runner is fragile")
	assert_gt(brute.max_health, grunt.max_health, "brute is tougher")
	assert_lt(brute.knockback_taken, grunt.knockback_taken, "brute is hard to push")
	var model: DifficultyModel = DifficultyModel.load_default()
	assert_gt(model.solo(brute), model.solo(runner), "brute counts for more")
	assert_eq(grunt.first_wave, 1)
	assert_gt(brute.first_wave, runner.first_wave)
	assert_gt(brute.bounty, runner.bounty, "tougher enemies pay more")
	assert_gt(runner.bounty, grunt.bounty)


func test_roles() -> void:
	var grunt: EnemyData = _load("grunt")
	var shooter: EnemyData = _load("shooter")
	var tank: EnemyData = _load("tank")
	var swarmer: EnemyData = _load("swarmer")
	assert_true(shooter.attack is RangedAttack, "shooter fires")
	assert_true(shooter.movement is KeepDistanceMovement, "shooter keeps its distance")
	assert_lt(tank.move_speed, grunt.move_speed, "tank is slow")
	assert_lt(tank.taken(DamageType.Type.KINETIC), 1.0, "tank is armored")
	assert_gt(tank.taken(DamageType.Type.PIERCE), 1.0, "pierce beats the tank's armor")
	assert_gt(swarmer.taken(DamageType.Type.BLAST), 1.0, "blast beats a swarm")
	assert_lt(tank.knockback_taken, 0.1, "tank barely moves when shot")
	assert_gt(swarmer.group_size, 1, "swarmers come in groups")
	var model: DifficultyModel = DifficultyModel.load_default()
	assert_lt(model.solo(swarmer), model.solo(grunt), "one swarmer counts for little")
	assert_gt(swarmer.move_speed, grunt.move_speed, "swarmers are fast")


func test_every_type_is_in_the_default_schedule() -> void:
	var schedule: WaveSchedule = load(DEFAULT_SCHEDULE)
	for type_name in TYPES:
		assert_has(schedule.enemy_types, _load(type_name), type_name)


func test_splitter_and_support() -> void:
	var splitter: EnemyData = _load("splitter")
	assert_eq(splitter.split_into, _load("splitling"))
	assert_eq(splitter.split_count, 2, "dies into two small ones")
	assert_lt(splitter.split_into.max_health, splitter.max_health)
	assert_null(splitter.split_into.split_into, "splitlings don't split again")
	var support: EnemyData = _load("support")
	assert_true(support.attack is HealPulseAttack, "support heals")
	assert_true(support.movement is KeepDistanceMovement, "support hangs back")


func test_charger_dashes_and_wears_horns() -> void:
	var charger: EnemyData = _load("charger")
	var charge := charger.attack as ChargeAttack
	assert_not_null(charge, "charger dashes")
	if charge != null:
		assert_gt(charge.windup, 0.3, "long enough to sidestep")
		assert_gt(charge.dash_speed, charger.move_speed * 3.0, "a dash is much faster than walking")
		assert_gt(charge.stun_seconds, 0.0, "walls punish it")
	assert_true(charger.look is HornsLook, "it has its own look")
	assert_true(charger.movement is ChaseMovement)
	assert_gt(charger.first_wave, _load("runner").first_wave)
	assert_lt(charger.first_wave, _load("brute").first_wave)


func test_bomber_blows_up_and_carries_a_bomb() -> void:
	var bomber: EnemyData = _load("bomber")
	var bomb := bomber.attack as BlastAttack
	assert_not_null(bomb, "bomber explodes")
	if bomb != null:
		assert_gt(bomb.windup, 0.3, "long enough to back off")
		assert_gt(bomb.radius, bomb.trigger_range, "standing where it lit up isn't safe")
		assert_gte(bomb.enemy_damage, _load("grunt").max_health, "a blast kills a grunt")
	assert_true(bomber.look is BombLook, "it has its own look")
	assert_gt(bomber.move_speed, _load("grunt").move_speed, "fast")
	assert_lt(bomber.max_health, _load("grunt").max_health, "fragile")


func test_shielder_blocks_from_the_front_and_turns_slowly() -> void:
	var shielder: EnemyData = _load("shielder")
	assert_not_null(shielder.shield, "it carries a shield")
	var look := shielder.look as ShieldLook
	assert_not_null(look, "it has its own look")
	if shielder.shield != null and look != null:
		assert_eq(look.arc_degrees, shielder.shield.arc_degrees, "the plate shows the real arc")
		assert_lt(shielder.shield.arc_degrees, 180.0, "its sides and back are open")
		assert_lt(shielder.shield.turn_speed_degrees, 180.0, "slow enough to get around")
	assert_eq(shielder.flinch_degrees, 0.0, "a flinch would swing the shield aside")
	for type: int in DamageType.Type.values():
		assert_almost_eq(shielder.taken(type), 1.0, 0.001, "no damage type counters it")


func test_hive_hangs_back_and_calls_drones() -> void:
	var hive: EnemyData = _load("hive")
	var drone: EnemyData = _load("drone")
	var summon := hive.attack as SummonAttack
	assert_not_null(summon, "hive summons")
	if summon != null:
		assert_eq(summon.into, drone, "it calls drones")
		assert_gt(summon.windup, 0.3, "every peer sees it charge up first")
		assert_true(summon.has_room(100), "bigger waves don't stop it")
		assert_false(summon.has_room(summon.max_alive), "a safety cap stops a flood")
	assert_true(hive.movement is KeepDistanceMovement, "players have to push in")
	assert_lt(hive.move_speed, _load("grunt").move_speed, "slow")
	assert_gt(hive.max_health, _load("brute").max_health, "tough")
	assert_gt(hive.first_wave, 10, "after the Brood Mother shows how summoning works")
	assert_gt(drone.taken(DamageType.Type.BLAST), 1.0, "blast beats drones")
	assert_lt(drone.bounty, _load("swarmer").bounty, "leaving a hive alive is no credit farm")
	assert_null(drone.attack as SummonAttack, "drones don't summon")


func test_waves_cap_hives_and_never_plan_drones() -> void:
	var schedule: WaveSchedule = load(DEFAULT_SCHEDULE)
	var model: DifficultyModel = DifficultyModel.load_default()
	var hive: EnemyData = _load("hive")
	var hives_seen: int = 0
	for wave in range(1, schedule.total_waves + 1):
		for seed_value: int in [1, 7]:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var plan: Array[EnemyData] = WaveComposer.plan(
				schedule, model, wave, rng, WaveModifier.new()
			)
			assert_false(plan.has(_load("drone")), "drones only come from hives (wave %d)" % wave)
			var most: int = 2 if wave >= hive.first_wave else 0
			assert_lte(plan.count(hive), most, "wave %d" % wave)
			hives_seen += plan.count(hive)
	assert_gt(hives_seen, 0, "the waves do buy hives")


func test_received_heal_scales_and_rounds() -> void:
	var data := EnemyData.new()
	assert_eq(data.received_heal(714), 714, "heals fully by default")
	data.heal_received = 0.1
	assert_eq(data.received_heal(714), 71)
	assert_eq(data.received_heal(9), 1, "rounds to the nearest point")
	data.heal_received = 0.0
	assert_eq(data.received_heal(714), 0, "0 = never heals")


func test_gunner_fires_a_telegraphed_fan_unlike_the_shooter() -> void:
	var gunner: EnemyData = _load("gunner")
	var shooter: EnemyData = _load("shooter")
	var fan := gunner.attack as VolleyAttack
	assert_not_null(fan, "gunner fires volleys")
	if fan == null:
		return
	assert_false(fan.is_ring(), "a fan towards its target, not a ring")
	assert_gt(fan.shots, 1, "several bullets at once")
	assert_gt(
		fan.windup, LatencyPolicy.new().aim_lock_seconds, "a readable warning, aim sent ahead"
	)
	assert_ne(fan.weapon, (shooter.attack as RangedAttack).weapon, "its own bullet")
	assert_true(gunner.movement is KeepDistanceMovement, "it holds mid range")
	var keep := gunner.movement as KeepDistanceMovement
	var shooter_keep := shooter.movement as KeepDistanceMovement
	assert_lt(keep.max_distance, shooter_keep.max_distance, "closer than the shooter")
	assert_lte(keep.max_distance, fan.attack_range, "it can fire from where it stands")
	assert_gt(gunner.first_wave, shooter.first_wave)


func test_gunner_fan_is_dodged_sideways() -> void:
	var fan := _load("gunner").attack as VolleyAttack
	var aim := Vector2.RIGHT
	var directions: Array[Vector2] = fan.directions(aim)
	assert_eq(directions.size(), fan.shots)
	var gap: float = absf(directions[0].angle_to(directions[1]))
	var distance: float = (_load("gunner").movement as KeepDistanceMovement).max_distance
	var player_radius: float = 21.0  # player hitbox (player/player.tscn)
	var lane: float = 2.0 * (player_radius + fan.weapon.bullet_radius)
	assert_gt(sin(gap) * distance, lane, "at range a player fits between two bullets")
	assert_almost_eq(
		directions[floori(fan.shots / 2.0)].angle(), 0.0, 0.001, "the middle bullet is aimed"
	)


func test_flanker_circles_round_and_hits_in_melee() -> void:
	var flanker: EnemyData = _load("flanker")
	var grunt: EnemyData = _load("grunt")
	var runner: EnemyData = _load("runner")
	var flank := flanker.movement as FlankMovement
	assert_not_null(flank, "it flanks")
	assert_true(flanker.attack is MeleeAttack, "it hits in melee")
	assert_eq(flanker.role, EnemyData.Role.FRONTLINE)
	assert_gt(flanker.move_speed, grunt.move_speed, "fast enough to get round")
	assert_lt(flanker.move_speed, runner.move_speed)
	assert_lt(flanker.max_health, grunt.max_health, "fragile once caught")
	assert_gt(flanker.first_wave, runner.first_wave)
	assert_true(flanker.traits.is_empty(), "no damage type counters it")
	if flank != null:
		assert_gt(flank.ring_radius, flank.strike_distance, "it circles outside its strike range")
		assert_lt(flank.behind_degrees, 90.0, "behind means behind, not beside")
