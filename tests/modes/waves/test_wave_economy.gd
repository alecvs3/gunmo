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


func test_boss_bounty_is_shared_equally_among_standing_players() -> void:
	var level: Level = LevelScene.instantiate()
	add_child_autofree(level)
	var p1: Player = level.spawn_player(1, "Alex")
	var p2: Player = level.spawn_player(2, "Yusuf")
	p1.get_wallet().set_credits(0)
	p2.get_wallet().set_credits(0)

	var boss: ChaserEnemy = ChaserScene.instantiate()
	boss.enemy_data = BossData
	add_child_autofree(boss)

	WaveEconomy.on_enemy_killed(level, boss, 1, DefaultMatch)
	var expected: int = WaveEconomy.shared_boss_bounty(BossData.bounty, 2)
	assert_eq(p1.get_wallet().credits, expected)
	assert_eq(p2.get_wallet().credits, expected)
