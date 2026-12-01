# native/: the C++ extension (GDExtension)

C++ for the few loops that run thousands of times per tick, where GDScript is too slow. Game
rules stay in GDScript. Only move a loop here after a profile shows it matters, and keep a
GDScript version or a test that compares both.

## What's here
| Path | What |
|---|---|
| `native/gunmo.gdextension` | Tells Godot which `.dll` to load (found automatically, no `project.godot` entry) |
| `native/bin/` | The compiled `.dll` files (Git LFS) and `native/bin/STAMP.txt`. **Committed**: the game runs without a compiler |
| `native/cpp/src/` | The C++ source. `register_types.cpp` registers every class |
| `native/cpp/SConstruct` | The SCons build. `native/cpp/.gdignore` keeps Godot out of this folder |
| `native/cpp/godot-cpp/` | Godot's C++ bindings: a git submodule pinned to `godot-4.5-stable` (Godot 4.7 loads extensions built for 4.5) |

## Using C++ from GDScript
A class registered in C++ (e.g. `GunmoNative`) is a normal Godot class: `GunmoNative.add(2, 3)`.
`tests/native/test_native_loads.gd` checks that it loads.

## Changing C++ (needs a compiler)
1. Once per machine: Visual Studio Build Tools with the "Desktop development with C++" workload
   (2019 or newer), `python -m pip install scons`, and `git submodule update --init`.
2. Edit `native/cpp/src/`. New class: add a `.h`/`.cpp` pair and `GDREGISTER_CLASS` it in
   `register_types.cpp`.
3. `.\tools\build_native.ps1` builds both `.dll` files (debug for the editor and tests, release
   for the exported game) and writes `native/bin/STAMP.txt`. **Close the Godot editor first**:
   it locks the loaded `.dll`.
4. Commit the source **and** `native/bin/` together.

`tools/native_stamp.py` (run by `.\tools\check.ps1`, also `-Fast`) fails while the stamp doesn't
match the C++ source, the pinned godot-cpp commit or the `.dll` files: that means someone
changed C++ without rebuilding, or edited a `.dll` by hand. On a pull request that touches
`native/`, CI also checks the source compiles with MSVC (`.github/workflows/checks.yml`).

## Rules
- Host-authoritative and deterministic like everything else: no randomness or clocks in C++
  unless passed in from GDScript.
- C++ mistakes crash the whole game without a GDScript error. Keep functions small and pure
  (arrays in, arrays out), and cover each with a GUT test that compares against GDScript.
- Windows x86_64 only for now (`native/gunmo.gdextension`). Another platform needs its own build.
- The exported game gets the release `.dll` next to `gunmo.exe` automatically; send both files.
