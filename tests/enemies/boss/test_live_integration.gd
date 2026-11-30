extends GutTest
## Live integration tests: BossMatchController, BossStage.current, BossBar, Rehearsal kit.

const LevelScene: PackedScene = preload("res://levels/test_arena.tscn")
const ChaserScene: PackedScene = preload("res://enemies/chaser.tscn")
const BossData: EnemyData = preload("res://enemies/data/bosses/brood_mother.tres")
const DefaultMatch: MatchSettings = preload("res://modes/data/default_match.tres")


func test_rehearsal_starting_kit_grants_preset_credits_and_cores() -> void:
	var level: Level = LevelScene.instantiate()
	add_child_autofree(level)
	var player: Player = level.spawn_player(1, "Alex")
	var settings: MatchSettings = DefaultMatch.duplicate()
	settings.rehearsal_boss_id = 3
	WaveEconomy.give_starting_kit(player, settings)
	assert_eq(player.get_wallet().credits, 8800)
	assert_eq(player.get_loadout().path.cores, 31)


func test_boss_match_controller_attaches_foster_look_and_revamped_hp() -> void:
	var level: Level = LevelScene.instantiate()
	add_child_autofree(level)
	level.spawn_player(1, "Alex")
	level.spawn_player(2, "Yusuf")

	var ctrl := BossMatchController.new(level)
	ctrl.current_wave = 10
	add_child_autofree(ctrl)

	var boss: ChaserEnemy = ChaserScene.instantiate()
	boss.enemy_data = BossData
	level.add_enemy(boss)

	ctrl._physics_process(1.0 / 60.0)
	assert_true(ctrl.stage.active)
	assert_eq(ctrl.stage.boss_name, "The Foster")
	assert_eq(ctrl.stage.act_name, "Welcome")
	assert_eq(boss.max_health(), 9000, "duo Foster gets revamped 9,000 HP")
	assert_true(ctrl.fx_hub.active_look is FosterLook)
	assert_eq(BossStage.current, ctrl.stage)
