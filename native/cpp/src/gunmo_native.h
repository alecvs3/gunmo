#pragma once

#include <godot_cpp/classes/ref_counted.hpp>

namespace godot {

// The smallest possible gunmo C++ class: proves the extension builds, loads (in the editor, the
// tests and the exported game) and can be called from GDScript. Hot loops move here later.
class GunmoNative : public RefCounted {
	GDCLASS(GunmoNative, RefCounted)

protected:
	static void _bind_methods();

public:
	// Bump when the C++ side changes in a way GDScript should be able to see.
	static int version();
	// Pure: a + b, so a test can check a real call crosses into C++ and back.
	static int add(int a, int b);
};

} // namespace godot
