extends GutTest
## Anchored enemies resist rune displacement, knockback, and movement.

const ChaserScene: PackedScene = preload("res://enemies/chaser.tscn")
const GruntData: EnemyData = preload("res://enemies/data/grunt.tres")


func test_displace_moves_normal_enemy_and_blocks_anchored_enemy() -> void:
	var enemy: ChaserEnemy = ChaserScene.instantiate()
	enemy.enemy_data = GruntData
	add_child_autofree(enemy)
	enemy.global_position = Vector2(100, 100)

	enemy.displace(Vector2(24, 0))
	assert_almost_eq(enemy.global_position.x, 124.0, 0.01)

	enemy.anchored = true
	enemy.displace(Vector2(24, 0))
	assert_almost_eq(enemy.global_position.x, 124.0, 0.01, "anchored enemy ignores displace")


func test_motion_step_holds_anchored_enemy_despite_knockback_and_crowd() -> void:
	var enemy: ChaserEnemy = ChaserScene.instantiate()
	enemy.enemy_data = GruntData
	add_child_autofree(enemy)
	enemy.global_position = Vector2(200, 200)
	enemy.anchored = true

	var motion := EnemyMotion.new()
	motion.configure(GruntData, 0)
	var kb := KnockbackComponent.new()
	kb.velocity = Vector2(400, -250)
	var agent: NavigationAgent2D = enemy.get_node("NavigationAgent2D")

	motion.step(enemy, agent, kb, null, 200.0, Vector2(120, 80), true, Vector2.RIGHT, 1.0 / 60.0)
	assert_eq(enemy.velocity, Vector2.ZERO)
	assert_eq(kb.velocity, Vector2.ZERO)
	assert_almost_eq(enemy.global_position.x, 200.0, 0.01)
	assert_almost_eq(enemy.global_position.y, 200.0, 0.01)
