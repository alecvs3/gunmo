extends GutTest
## Boss Path Cores still pay out to remaining players even if the killer disconnected.

const LevelScene: PackedScene = preload("res://levels/test_arena.tscn")
const ChaserScene: PackedScene = preload("res://enemies/chaser.tscn")
const BossData: EnemyData = preload("res://enemies/data/bosses/brood_mother.tres")
const DefaultMatch: MatchSettings = preload("res://modes/data/default_match.tres")


func test_boss_cores_pay_when_killer_has_left() -> void:
	var level: Level = LevelScene.instantiate()
	add_child_autofree(level)
	var survivor: Player = level.spawn_player(1, "Survivor")
	var cores_before: int = survivor.get_loadout().path.cores

	var boss: ChaserEnemy = ChaserScene.instantiate()
	boss.enemy_data = BossData
	add_child_autofree(boss)

	# Peer 99 is not in the level (disconnected before the killing shot resolved).
	WaveEconomy.on_enemy_killed(level, boss, 99, DefaultMatch)
	assert_gt(
		survivor.get_loadout().path.cores,
		cores_before,
		"boss Cores still pay when killer_peer_id is missing"
	)
