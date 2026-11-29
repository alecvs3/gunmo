extends GutTest


func test_discovers_bosses_and_weapons_deterministically() -> void:
	var bosses: PackedStringArray = ContentRegistry.resource_paths("res://enemies/data/bosses")
	assert_gte(bosses.size(), 3, "finds all boss .tres files")
	var sorted_copy: Array[String] = []
	sorted_copy.assign(bosses)
	sorted_copy.sort()
	assert_eq(Array(bosses), Array(sorted_copy), "paths are deterministically sorted")
	var loaded: Array[Resource] = ContentRegistry.load_all("res://weapons/data")
	assert_gte(loaded.size(), 4, "loads all weapon .tres files")
	for res in loaded:
		assert_true(res is WeaponData)


func test_recursive_discovery_finds_nested_enemy_resources() -> void:
	var flat: PackedStringArray = ContentRegistry.resource_paths("res://enemies/data", false)
	var deep: PackedStringArray = ContentRegistry.resource_paths("res://enemies/data", true)
	assert_gt(deep.size(), flat.size(), "recursive includes bosses/ and traits/")
