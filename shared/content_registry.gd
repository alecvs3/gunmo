class_name ContentRegistry
extends RefCounted
## Convention-over-configuration discovery for `.tres` content packs.
## Paths are sorted deterministically so every peer and test sees the exact same order
## without maintaining manual lists in code or tests.


## Sorted `res://` paths of every `.tres` file in `folder` (optionally recursing).
## Strips Godot's `.remap` suffix so exported builds discover the same paths as the editor.
static func resource_paths(folder: String, recursive: bool = false) -> PackedStringArray:
	var found: Array[String] = []
	_collect(folder.trim_suffix("/"), recursive, found)
	found.sort()
	return PackedStringArray(found)


## Loads every `.tres` in `folder` in deterministic sorted path order.
static func load_all(folder: String, recursive: bool = false) -> Array[Resource]:
	var loaded: Array[Resource] = []
	for path in resource_paths(folder, recursive):
		var res: Resource = load(path)
		if res != null:
			loaded.append(res)
	return loaded


static func _collect(folder: String, recursive: bool, out: Array[String]) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file_name in dir.get_files():
		var clean: String = file_name.trim_suffix(".remap")
		if clean.ends_with(".tres"):
			var full: String = folder.path_join(clean)
			if not out.has(full):
				out.append(full)
	if not recursive:
		return
	for sub_dir in dir.get_directories():
		if not sub_dir.begins_with("."):
			_collect(folder.path_join(sub_dir), true, out)
