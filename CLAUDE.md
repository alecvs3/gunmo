# Game Project Guide (Hot-Memory Constitution)

2D top-down multiplayer shooter in **Godot 4.7.2** (GDScript, strict static typing, host-authoritative ENet listen server, GUT 9.7.1, `gdlint`/`gdformat`) by Alex and Yusuf. Two modes: **Waves** (25-wave co-op) and **Gun Game** (FFA weapon ladder).

## Hard Invariants (Always Apply)
1. **Godot 4.7.2 only** — verify APIs; static typing everywhere (`var hp: int`, `func f(x: float) -> void`).
2. **Host-authoritative multiplayer from day one** — host decides damage, kills, spawns, AI, waves, upgrades; clients send inputs/requests only. Never edit `project.godot`, `.import`, or `export_presets.cfg` or add addons/autoloads without asking.
3. **Architecture rules are mechanically linted** (`tools/arch_lint.py`, ~26 ms): `<= 350 LOC` files, `<= 40 LOC` functions, `<= 15` fan-out, no cross-scene `get_node()`, no mode checks in shared code, deterministic simulation RNG, no `MultiplayerSynchronizer`, no unlinked `TODO`. Follow any remediation message it prints.
4. **Plan & scope small:** for anything bigger than a small fix, list touched files and approach before editing. One GitHub issue per branch (`Closes #N`). End PR descriptions with a plain-English "How it works" summary.
5. **Changelog without merge conflicts:** never edit `docs/PROGRESS.md` by hand; add a small JSON fragment in `docs/changelog.d/` (see `docs/changelog.d/README.md`). Keep guides/paths accurate (`tests/test_guides.gd` verifies every backticked path).

## Commands
- **Fast inner loop (~3–6 s while iterating):** `.\tools\check.ps1 -Fast` (parallel changed-file lint/format + `arch_lint` + 1-hop scoped GUT; skips unchanged `--import`). Add `-Fix` to auto-format.
- **Pre-PR verification:** `.\tools\check.ps1 -Changed` (full GUT, lint, format, arch + scoped smoke from `tools/check_scope.json`). Use `-Smoke` + `full-checks` label for big/netcode/core changes. Timing scenarios `F,G,H,I` are noisy with Godot open.
- **Single steps:** `.\tools\check.ps1 -Only tests|lint|format|arch|smoke|import`
- **Context graph (MCP `godot-graph` or CLI):** `python tools/godot_graph.py repo-map <seeds>`, `callers <symbol>`, `resource-schema <Resource>` (use before reading folders).
- **Balance tools:** `.\tools\wave_report.ps1` (paste before/after in wave-balance PRs), `.\tools\balance_graphs.ps1`

## On-Demand Reference (Read Only When Needed)
- **Full system map, tick order, rules, ownership, glossary:** `docs/ARCHITECTURE.md`
- **Multi-file feature workflow:** `.claude/skills/spec-workflow/SKILL.md`
- **Netcode & wire protocol:** `docs/NETCODE.md` · **Latency plan:** `docs/LATENCY_PLAN.md` · **Roadmap:** `docs/ROADMAP.md`
- **Subsystem guides:** `modes/CLAUDE.md`, `weapons/CLAUDE.md`, `player/CLAUDE.md`, `shared/network/CLAUDE.md`, `ui/CLAUDE.md`, `pets/CLAUDE.md`, `bots/CLAUDE.md`, `path/CLAUDE.md`
- **Step-by-step recipes:** `.claude/skills/` (add weapon, enemy, upgrade, modifier, damage type, Path node, menu, client request, networked field, game mode, tune wave difficulty)
