---
name: spec-workflow
description: Structured Explorer -> SPEC.json -> Fresh-Context Implementer -> Early-Exit workflow for multi-file features and bug fixes. Use before starting any non-trivial feature or refactor.
---

# Spec-Driven Context-Reset Workflow

Use this 4-stage workflow before starting any non-trivial feature, cross-subsystem bug fix, or refactor. It keeps orientation compact, prevents context bloat, and eliminates post-solve over-editing.

## Stage 1: Orient via `godot-graph` MCP (Budget: < 15K tokens)

Never brute-force read entire folders to understand the codebase. Query the structural graph first via the `godot-graph` MCP server (or its CLI fallback `python tools/godot_graph.py`):

- **`repo_map`** (`python tools/godot_graph.py repo-map <seeds>`): Get a Hybrid EventBus + vertical-slice PPR outline of relevant scripts, signals, and public APIs.
- **`symbol_callers`** (`python tools/godot_graph.py callers <symbol>`): Trace definitions, callers, EventBus emitters/listeners, `.tscn`/`.tres` references, and covering tests.
- **`resource_schema`** (`python tools/godot_graph.py resource-schema <Resource>`): Inspect `@export` fields, enums, and a canonical `.tres` example in ~200 tokens.
- **`affected_tests`** (`python tools/godot_graph.py affected-tests <files>`): Find 1-hop test targets for the files you plan to change.

Only open full source files for the exact targets identified by the graph. Keep total orientation under ~15K tokens.

## Stage 2: Write a Compact `SPEC.json` Handoff

Before editing code, distill orientation into a compact `SPEC.json` handoff in your scratch/plan workspace (never commit `SPEC.json` to the repo). Include:

- **`goal`**: 1–2 sentence problem statement.
- **`files_create` / `files_modify`**: Exact file paths to touch and why.
- **`contracts`**: Public signatures, signals, `@export` fields, or wire-protocol changes (a wire change means `.\tools\check.ps1 -Fast -Fix` to update `shared/network/protocol_id.gd`).
- **`invariants`**: Host authority, deterministic simulation RNG, architecture limits (`tools/arch_lint.py`), and mode isolation.
- **`acceptance_checks`**: Concrete behavioral assertions and the exact test files / checks that verify them.

For multi-file changes, present the plan and wait for user approval before proceeding. In a fresh-context implementer session, load only `SPEC.json` plus the exact target files rather than re-reading exploratory history.

## Stage 3: Implement with Context Discipline + Sub-6s Inner Loop

Implement strictly what `SPEC.json` specifies—no speculative refactors or drive-by edits.

- After each cohesive edit, run the fast inner loop (~3–6 s):
  - `.\tools\check.ps1 -Fast` (changed-file `gdlint`/`gdformat`, `tools/arch_lint.py`, and 1-hop scoped GUT).
  - Add `-Fix` to auto-format GDScript if needed.
- Read and fix any instant remediation message from `tools/arch_lint.py` immediately (file `<= 350 LOC`, function `<= 40 LOC`, fan-out `<= 15`, no cross-scene `get_node()`, no mode checks in shared code, deterministic RNG, no `MultiplayerSynchronizer`, no unlinked `TODO`).

## Stage 4: Early-Termination Gate

Prevent **Termination Lag** (post-solve over-editing, unnecessary polishing, or chasing extra reads after the task is already green):

1. As soon as `.\tools\check.ps1 -Fast` passes and every acceptance check in `SPEC.json` is satisfied, **stop editing production code immediately**.
2. Run pre-PR verification: `.\tools\check.ps1 -Changed` (use `-Smoke` for big/netcode/core changes).
3. Record the change as a small append-only JSON fragment in `docs/changelog.d/` (see `docs/changelog.d/README.md`)—never edit `docs/PROGRESS.md` by hand.
4. Keep guides and backticked paths accurate (`tests/test_guides.gd` verifies every backticked path).
