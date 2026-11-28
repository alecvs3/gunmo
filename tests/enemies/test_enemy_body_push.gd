extends GutTest
## A player walking into an enemy shoves it aside (EnemyData.body_push), so walking through
## enemies doesn't feel like walking through air. The enemy moves, never the player.

const PLAYER_HITBOX_LAYER: int = 8


## A standing Grunt with `push` whose own hit does nothing (nothing pushes the player).
func _enemy(at: Vector2, push: float) -> ChaserEnemy:
	var enemy: ChaserEnemy = (load("res://enemies/chaser.tscn") as PackedScene).instantiate()
	var data: EnemyData = (load("res://enemies/data/grunt.tres") as EnemyData).duplicate()
	data.body_push = push
	data.move_speed = 0.0
	var harmless := MeleeAttack.new()
	harmless.damage = 0
	harmless.knockback = 0.0
	data.attack = harmless
	enemy.enemy_data = data
	enemy.position = at
	add_child_autofree(enemy)
	return enemy


## A player-like hitbox (the layer an enemy's touch area sees) with a knockback component.
func _player_at(at: Vector2) -> KnockbackComponent:
	var knockback := KnockbackComponent.new()
	var hitbox := HitboxComponent.new()
	hitbox.knockback = knockback
	hitbox.team = &"players"
	hitbox.collision_layer = PLAYER_HITBOX_LAYER
	hitbox.collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	(shape.shape as CircleShape2D).radius = 12.0
	hitbox.add_child(shape)
	hitbox.position = at
	add_child_autofree(knockback)
	add_child_autofree(hitbox)
	return knockback


func test_a_player_inside_shoves_the_enemy_away_and_is_not_moved() -> void:
	var enemy: ChaserEnemy = _enemy(Vector2(200, 200), 150.0)
	var player: KnockbackComponent = _player_at(Vector2(190, 200))
	await wait_physics_frames(4)
	assert_gt(enemy.position.x, 203.0, "4 ticks at 150 px/s: about 10 px away from the player")
	assert_almost_eq(enemy.position.y, 200.0, 0.01, "straight away")
	assert_eq(player.velocity, Vector2.ZERO, "the player's own movement stays predicted exactly")


func test_only_its_body_counts_and_zero_turns_it_off() -> void:
	var reach: ChaserEnemy = _enemy(Vector2(200, 200), 150.0)
	_player_at(Vector2(228, 200))
	var off: ChaserEnemy = _enemy(Vector2(600, 200), 0.0)
	_player_at(Vector2(610, 200))
	await wait_physics_frames(4)
	var near: KnockbackComponent = reach.get_node("KnockbackComponent")
	assert_eq(
		near.velocity, Vector2.ZERO, "in its touch area but not its body: melee still reaches"
	)
	var still: KnockbackComponent = off.get_node("KnockbackComponent")
	assert_eq(still.velocity, Vector2.ZERO, "body_push 0 = walk through freely")
