extends GutTest
## The arena's navigation is baked from its walls and pillars, so enemies path around them.

const ARENA: PackedScene = preload("res://levels/test_arena.tscn")
## The left pillar in test_arena.tscn (centre 600,600, size 120).
const PILLAR := Rect2(540, 540, 120, 120)
const CHASER: PackedScene = preload("res://enemies/chaser.tscn")
const GRUNT: EnemyData = preload("res://enemies/data/grunt.tres")
const BROOD_MOTHER: EnemyData = preload("res://enemies/data/bosses/brood_mother.tres")

var arena: Level


## The baked polygon reaches the navigation server a few syncs after the level starts.
func before_each() -> void:
	arena = ARENA.instantiate()
	add_child_autofree(arena)
	for i in 30:
		await wait_physics_frames(1)
		var map: RID = arena.navigation_region.get_navigation_map()
		var large: RID = arena.large_body_region.get_navigation_map()
		if _path_exists(map) and _path_exists(large):
			return


func _path_exists(map: RID) -> bool:
	if NavigationServer2D.map_get_iteration_id(map) == 0:
		return false
	return (
		NavigationServer2D.map_get_path(map, Vector2(900, 300), Vector2(1100, 300), true).size() > 0
	)


func _path(from: Vector2, to: Vector2, large_body: bool = false) -> PackedVector2Array:
	var region: NavigationRegion2D = arena.navigation_region
	if large_body:
		region = arena.large_body_region
	return NavigationServer2D.map_get_path(region.get_navigation_map(), from, to, true)


## The closest any point along the path comes to `rect` (sampled every 2 px).
func _closest_approach(path: PackedVector2Array, rect: Rect2) -> float:
	var closest: float = INF
	for i in path.size() - 1:
		var steps: int = maxi(ceili(path[i].distance_to(path[i + 1]) / 2.0), 1)
		for step in steps + 1:
			var at: Vector2 = path[i].lerp(path[i + 1], float(step) / steps)
			var nearest: Vector2 = at.clamp(rect.position, rect.end)
			closest = minf(closest, at.distance_to(nearest))
	return closest


func test_navigation_is_baked_with_walkable_area() -> void:
	var polygon: NavigationPolygon = arena.navigation_region.navigation_polygon
	assert_gt(polygon.get_polygon_count(), 0, "bake produced walkable polygons")
	var map: RID = arena.navigation_region.get_navigation_map()
	assert_gt(NavigationServer2D.map_get_iteration_id(map), 0, "map synced")


func test_path_goes_around_the_pillar() -> void:
	var path: PackedVector2Array = _path(Vector2(450, 600), Vector2(750, 600))
	assert_gt(path.size(), 2, "a straight line would cross the pillar, so the path bends")
	for i in path.size() - 1:
		var crosses: bool = HitGeometry.segment_rect(path[i], path[i + 1], PILLAR) >= 0.0
		assert_false(crosses, "segment %d stays clear of the pillar" % i)


func test_open_floor_path_is_direct() -> void:
	var path: PackedVector2Array = _path(Vector2(900, 300), Vector2(1100, 300))
	assert_eq(path.size(), 2)


func test_large_body_map_is_baked_on_its_own_map() -> void:
	var region: NavigationRegion2D = arena.large_body_region
	assert_not_null(region, "the host adds the big-body walking map")
	assert_ne(region.get_navigation_map(), arena.navigation_region.get_navigation_map())
	assert_eq(region.navigation_polygon.agent_radius, arena.large_body_clearance)
	assert_gt(region.navigation_polygon.get_polygon_count(), 0, "bake produced walkable polygons")


## #211: a big body's path keeps enough room from a pillar's corners for its body to get round.
func test_large_body_path_keeps_its_body_clear_of_the_pillar() -> void:
	var path: PackedVector2Array = _path(Vector2(450, 720), Vector2(750, 480), true)
	assert_gt(path.size(), 2, "the path bends round the pillar")
	var reach: float = ChaserEnemy.body_reach(BROOD_MOTHER)
	assert_gte(_closest_approach(path, PILLAR), reach - 1.0, "the boss's corners clear the pillar")
	var normal: PackedVector2Array = _path(Vector2(450, 720), Vector2(750, 480))
	assert_lt(_closest_approach(normal, PILLAR), reach, "the normal map hugs closer")


func test_only_bigger_bodies_path_on_the_large_body_map() -> void:
	assert_false(ChaserEnemy.needs_large_navigation(GRUNT))
	assert_true(ChaserEnemy.needs_large_navigation(BROOD_MOTHER))
	var boss: ChaserEnemy = CHASER.instantiate()
	boss.enemy_data = BROOD_MOTHER
	var grunt: ChaserEnemy = CHASER.instantiate()
	grunt.enemy_data = GRUNT
	arena.add_enemy(boss)
	arena.add_enemy(grunt)
	var agent: NavigationAgent2D = boss.get_node("NavigationAgent2D")
	assert_eq(agent.get_navigation_map(), arena.large_body_region.get_navigation_map())
	agent = grunt.get_node("NavigationAgent2D")
	assert_eq(agent.get_navigation_map(), arena.navigation_region.get_navigation_map())
