"""Remediation-injecting GDScript architecture linter for gun-game-wave-thing.

Mechanically enforces the architecture rules from docs/ARCHITECTURE.md / CLAUDE.md
in ~25-35 ms across the entire production codebase. Every violation prints:
  1. Rule ID and exact file:line
  2. Why the invariant exists
  3. Step-by-step remediation instructions + canonical reference file

Grandfathered legacy violations live in tools/arch_lint_baseline.json and operate
as a strict ratchet: existing hubs may shrink, never grow, and no new file may
cross the threshold.

Usage:
  python tools/arch_lint.py                 # full repo check (default)
  python tools/arch_lint.py --json          # machine-readable output
  python tools/arch_lint.py --ratchet-info  # report grandfathered items ready to tighten
"""

from __future__ import annotations

import argparse
import collections
import json
import os
import re
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASELINE_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "arch_lint_baseline.json")
EXCLUDE_DIRS = {".git", ".godot", ".claude", "addons", "assets", "node_modules", "godot-cpp"}

MAX_FILE_LOC = 350
MAX_FUNC_LOC = 40
MAX_FAN_OUT = 15

# Deterministic gameplay simulation paths where unseeded global RNG is forbidden.
DETERMINISTIC_SIM_PREFIXES = ("player/",)
DETERMINISTIC_SIM_FILES = {
    "weapons/bullet.gd",
    "shared/components/weapon_component.gd",
}
# Visual-only scripts allowed to use non-deterministic RNG (e.g., screen shake).
RNG_VISUAL_ALLOWLIST = {
    "player/player_camera.gd",
}

SHARED_PREFIXES = ("shared/", "weapons/", "enemies/", "player/", "autoloads/")

REMEDIATIONS = {
    "MAX_FILE_LOC": (
        "Keep production scripts <= 350 LOC (LLM attention & edit sweet spot).",
        "1. Extract cohesive sub-responsibilities into pure helper classes or component modules.\n"
        "  2. Keep the coordinator node focused on scene wiring and lifecycle hooks.\n"
        "  3. Canonical reference: enemies/enemy_facing.gd, player/player_motor.gd.",
    ),
    "MAX_FUNC_LOC": (
        "Keep functions <= 40 LOC for readability and reliable targeted edits.",
        "1. Split logical phases into small private helper methods (_step_*, _apply_*).\n"
        "  2. Move pure math/state transitions into a unit-tested pure class.\n"
        "  3. Canonical reference: modes/waves/wave_flow.gd.",
    ),
    "MAX_FAN_OUT": (
        "Keep static fan-out <= 15 dependencies to avoid God-Hub context & test-blast explosions.",
        "1. Replace direct concrete type references with narrow interfaces, Resources, or EventBus signals.\n"
        "  2. Delegate subsystem logic to self-contained plugin/module classes.\n"
        "  3. Canonical reference: enemies/behaviours/enemy_attack.gd.",
    ),
    "NO_CROSS_SCENE_NODE_PATH": (
        "Systems must talk through EventBus signals, never get_node() paths reaching into another scene.",
        "1. Replace get_node('../...') or get_parent().get_parent() with an EventBus signal or injected dependency.\n"
        "  2. Emit past-tense signals from the source and connect in _ready() on the consumer.\n"
        "  3. Canonical reference: autoloads/event_bus.gd.",
    ),
    "NO_MODE_LEAK_IN_SHARED": (
        "Mode logic stays inside modes/. Shared systems must never check which mode is running.",
        "1. Remove WaveMode / GunGameMode references from shared/weapons/enemies/player/autoloads.\n"
        "  2. Pass mode-specific behaviour via MatchSettings, LatencyPolicy, or EventBus signals.\n"
        "  3. Canonical reference: modes/game_mode.gd (latency_policy injection).",
    ),
    "DETERMINISTIC_SIM_ONLY": (
        "Simulated gameplay must be deterministic across host and predicted clients (no global RNG).",
        "1. Replace randf()/randi() with a seeded RandomNumberGenerator (e.g., WeaponComponent.shot_seed).\n"
        "  2. If this RNG is strictly visual-only (camera shake/particles), move it to shared/feedback/.\n"
        "  3. Canonical reference: shared/components/weapon_component.gd.",
    ),
    "NO_UNLINKED_TODO": (
        "Every TODO must link to a tracked GitHub issue: `# TODO(#42): ...`.",
        "1. Either finish the work now or file an issue and write `# TODO(#<issue>): <description>`.\n"
        "  2. Never leave orphaned TODO comments in production scripts.",
    ),
    "NO_MULTIPLAYER_SYNCHRONIZER": (
        "Continuous networked state must go through NetEntity snapshots, never MultiplayerSynchronizer.",
        "1. Represent continuous state as a NetState subclass replicated by Replicator.\n"
        "  2. Canonical reference: shared/network/states/enemy_net_state.gd and docs/NETCODE.md.",
    ),
}


def load_baseline() -> dict:
    if not os.path.isfile(BASELINE_PATH):
        return {"file_loc": {}, "func_loc": {}, "fan_out": {}}
    with open(BASELINE_PATH, "r", encoding="utf-8") as fh:
        return json.load(fh)


def collect_prod_scripts(root: str) -> dict[str, str]:
    files: dict[str, str] = {}
    for dp, dn, fns in os.walk(root):
        dn[:] = [d for d in dn if d not in EXCLUDE_DIRS]
        for f in fns:
            if not f.endswith(".gd"):
                continue
            full = os.path.join(dp, f)
            rel = os.path.relpath(full, root).replace("\\", "/")
            if rel.startswith("tests/"):
                continue
            with open(full, "r", encoding="utf-8", errors="ignore") as fh:
                files[rel] = fh.read()
    return files


def build_fan_out(prod_files: dict[str, str]) -> dict[str, int]:
    class_to_file: dict[str, str] = {}
    for rel, txt in prod_files.items():
        m = re.search(r"^class_name\s+(\w+)", txt, re.M)
        if m:
            class_to_file[m.group(1)] = rel

    fan_out: dict[str, int] = {}
    for rel, txt in prod_files.items():
        refs: set[str] = set()
        for m in re.finditer(r"res://([\w/\-\.]+\.gd)", txt):
            target = m.group(1)
            if target != rel:
                refs.add(target)
        for tok in set(re.findall(r"\b([A-Z][A-Za-z0-9_]+)\b", txt)):
            if tok in class_to_file and class_to_file[tok] != rel:
                refs.add(class_to_file[tok])
        fan_out[rel] = len(refs)
    return fan_out


def scan_repo(root: str = REPO_ROOT) -> tuple[list[dict], list[str]]:
    prod_files = collect_prod_scripts(root)
    fan_out = build_fan_out(prod_files)
    baseline = load_baseline()
    base_file_loc: dict[str, int] = baseline.get("file_loc", {})
    base_func_loc: dict[str, int] = baseline.get("func_loc", {})
    base_fan_out: dict[str, int] = baseline.get("fan_out", {})

    violations: list[dict] = []
    ratchet_ready: list[str] = []

    def add_v(rule: str, path: str, line: int, detail: str) -> None:
        violations.append({"rule": rule, "file": path, "line": line, "detail": detail})

    for rel in sorted(prod_files.keys()):
        txt = prod_files[rel]
        lines = txt.splitlines()
        loc = len(lines)

        # 1. File LOC (with ratchet)
        limit_loc = max(MAX_FILE_LOC, base_file_loc.get(rel, MAX_FILE_LOC))
        if loc > limit_loc:
            add_v("MAX_FILE_LOC", rel, 1, f"{loc} LOC exceeds limit {limit_loc} (target <= {MAX_FILE_LOC})")
        elif rel in base_file_loc and loc < base_file_loc[rel]:
            ratchet_ready.append(f"file_loc[{rel}]: {base_file_loc[rel]} -> {loc}")

        # 2. Function LOC (with ratchet; strips trailing blank/comment lines before next func)
        func_spans: list[tuple[str, int, int]] = []
        f_start: int | None = None
        f_name = ""

        def _finish_func(name: str, start_ln: int, raw_end_ln: int) -> None:
            end_ln = raw_end_ln
            while end_ln > start_ln and (
                not lines[end_ln - 1].strip() or lines[end_ln - 1].strip().startswith("#")
            ):
                end_ln -= 1
            func_spans.append((name, start_ln, end_ln - start_ln + 1))

        for idx, line in enumerate(lines, 1):
            m = re.match(r"^(?:static\s+)?func\s+(\w+)", line)
            if m:
                if f_start is not None:
                    _finish_func(f_name, f_start, idx - 1)
                f_start = idx
                f_name = m.group(1)
        if f_start is not None:
            _finish_func(f_name, f_start, loc)

        for name, start_line, flen in func_spans:
            key = f"{rel}::{name}"
            flimit = max(MAX_FUNC_LOC, base_func_loc.get(key, MAX_FUNC_LOC))
            if flen > flimit:
                add_v("MAX_FUNC_LOC", rel, start_line, f"{name}() is {flen} LOC (limit {flimit}, target <= {MAX_FUNC_LOC})")
            elif key in base_func_loc and flen < base_func_loc[key]:
                ratchet_ready.append(f"func_loc[{key}]: {base_func_loc[key]} -> {flen}")

        # 3. Static fan-out (with ratchet)
        fo = fan_out.get(rel, 0)
        fo_limit = max(MAX_FAN_OUT, base_fan_out.get(rel, MAX_FAN_OUT))
        if fo > fo_limit:
            add_v("MAX_FAN_OUT", rel, 1, f"fan_out={fo} exceeds limit {fo_limit} (target <= {MAX_FAN_OUT})")
        elif rel in base_fan_out and fo < base_fan_out[rel]:
            ratchet_ready.append(f"fan_out[{rel}]: {base_fan_out[rel]} -> {fo}")

        # 4. Cross-scene node traversal
        for idx, line in enumerate(lines, 1):
            code = line.split("#", 1)[0]
            if re.search(r"get_node\s*\(\s*[\"']\.\./|get_parent\(\)\.get_parent\(\)|\$\.\./", code):
                add_v("NO_CROSS_SCENE_NODE_PATH", rel, idx, f"Cross-scene node path: `{code.strip()}`")

        # 5. Mode leakage into shared layers
        if rel.startswith(SHARED_PREFIXES):
            for idx, line in enumerate(lines, 1):
                code = line.split("#", 1)[0]
                if re.search(r"\b(WaveMode|GunGameMode)\b", code):
                    add_v("NO_MODE_LEAK_IN_SHARED", rel, idx, f"Mode reference in shared layer: `{code.strip()}`")

        # 6. Non-deterministic global RNG in deterministic sim files
        is_sim = (rel.startswith(DETERMINISTIC_SIM_PREFIXES) or rel in DETERMINISTIC_SIM_FILES) and rel not in RNG_VISUAL_ALLOWLIST
        if is_sim:
            for idx, line in enumerate(lines, 1):
                code = line.split("#", 1)[0]
                if re.search(r"(?<!\.)\b(randf|randi|randf_range|randi_range|randfn)\s*\(", code):
                    add_v("DETERMINISTIC_SIM_ONLY", rel, idx, f"Global RNG in simulation script: `{code.strip()}`")

        # 7. Unlinked TODO comments
        for idx, line in enumerate(lines, 1):
            if re.search(r"#\s*TODO(?!\(#\d+\))", line, re.I):
                add_v("NO_UNLINKED_TODO", rel, idx, f"Unlinked TODO: `{line.strip()}`")

        # 8. MultiplayerSynchronizer ban
        for idx, line in enumerate(lines, 1):
            code = line.split("#", 1)[0]
            if re.search(r"\bMultiplayerSynchronizer\b", code):
                add_v("NO_MULTIPLAYER_SYNCHRONIZER", rel, idx, "MultiplayerSynchronizer is banned; use NetEntity snapshots.")

    return violations, ratchet_ready


def format_remediation(violations: list[dict]) -> str:
    by_rule = collections.defaultdict(list)
    for v in violations:
        by_rule[v["rule"]].append(v)

    out: list[str] = []
    for rule, items in by_rule.items():
        why, steps = REMEDIATIONS.get(rule, ("Architecture rule violated.", "1. Fix the violation."))
        out.append(f"[{rule}] {why}")
        for item in items:
            out.append(f"  - {item['file']}:{item['line']}: {item['detail']}")
        out.append(f"  How to fix:\n  {steps}")
    return "\n".join(out)


def main() -> int:
    parser = argparse.ArgumentParser(description="Remediation-injecting GDScript architecture linter")
    parser.add_argument("--json", action="store_true", help="Emit JSON report")
    parser.add_argument("--ratchet-info", action="store_true", help="Print baseline items ready to tighten")
    args = parser.parse_args()

    violations, ratchet_ready = scan_repo(REPO_ROOT)

    if args.json:
        print(json.dumps({"ok": len(violations) == 0, "violations": violations, "ratchet_ready": ratchet_ready}, indent=2))
        return 0 if not violations else 1

    if violations:
        print(format_remediation(violations))
        return 1

    if args.ratchet_info and ratchet_ready:
        print("Ratchet items ready to tighten in tools/arch_lint_baseline.json:")
        for r in ratchet_ready:
            print(f"  - {r}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
