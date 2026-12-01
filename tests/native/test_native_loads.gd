extends GutTest
## The C++ extension (native/gunmo.gdextension) is loaded and callable. If this fails, the
## committed .dll is missing, built for another Godot, or Godot didn't pick up the
## .gdextension (see native/CLAUDE.md).


func test_the_native_class_is_registered() -> void:
	assert_true(ClassDB.class_exists(&"GunmoNative"), "native/bin/*.dll loaded")


func test_a_call_crosses_into_cpp_and_back() -> void:
	assert_eq(ClassDB.class_call_static(&"GunmoNative", &"add", 2, 40), 42)


func test_the_native_version_is_set() -> void:
	assert_gt(ClassDB.class_call_static(&"GunmoNative", &"version"), 0)
