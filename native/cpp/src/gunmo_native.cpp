#include "gunmo_native.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

void GunmoNative::_bind_methods() {
	ClassDB::bind_static_method("GunmoNative", D_METHOD("version"), &GunmoNative::version);
	ClassDB::bind_static_method("GunmoNative", D_METHOD("add", "a", "b"), &GunmoNative::add);
}

int GunmoNative::version() {
	return 1;
}

int GunmoNative::add(int a, int b) {
	return a + b;
}
