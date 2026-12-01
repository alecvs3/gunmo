"""1-hop TDAD test impact selector and smart Godot import fingerprint calculator.

Given changed files vs a git base ref (default: origin/main), computes:
  - changed_gd: modified/new .gd files (for incremental gdlint/gdformat)
  - test_dirs: minimal GUT -gdir targets via 1-hop dependency graph + mirrored dir
  - root_tests: specific root tests/test_*.gd files (e.g. test_guides.gd)
  - import_needed: True only when .tscn/.tres/project.godot/class_name/assets changed
                   or .godot cache is missing.
"""

from __future__ import annotations

import collections
import hashlib
import json
import os
import re
import subprocess
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXCLUDE_DIRS = {".git", ".godot", ".claude", "addons", "assets", "node_modules", "godot-cpp"}


def get_changed_files(root: str, base: str = "origin/main") -> list[str]:
    files: set[str] = set()
    try:
        since = subprocess.check_output(
            ["git", "-C", root, "merge-base", base, "HEAD"],
            text=True,
            stderr=subprocess.DEVNULL,
        ).strip()
        if since:
            out = subprocess.check_output(
                ["git", "-C", root, "diff", "--name-only", since],
                text=True,
                stderr=subprocess.DEVNULL,
            )
            files.update(line.strip() for line in out.splitlines() if line.strip())
    except subprocess.CalledProcessError:
        out = subprocess.check_output(
            ["git", "-C", root, "diff", "--name-only", "HEAD"],
            text=True,
            stderr=subprocess.DEVNULL,
        )
        files.update(line.strip() for line in out.splitlines() if line.strip())

    try:
        untracked = subprocess.check_output(
            ["git", "-C", root, "ls-files", "--others", "--exclude-standard"],
            text=True,
            stderr=subprocess.DEVNULL,
        )
        files.update(line.strip() for line in untracked.splitlines() if line.strip())
    except subprocess.CalledProcessError:
        pass

    return sorted(f.replace("\\", "/") for f in files if os.path.exists(os.path.join(root, f)))


def compute_import_fingerprint(root: str) -> str:
    """Fast SHA-256 fingerprint of files that require `godot --headless --import`."""
    h = hashlib.sha256()
    proj = os.path.join(root, "project.godot")
    if os.path.isfile(proj):
        st = os.stat(proj)
        h.update(f"project.godot:{st.st_size}:{int(st.st_mtime_ns)}\n".encode())

    for dp, dn, fns in os.walk(root):
        dn[:] = sorted(d for d in dn if d not in EXCLUDE_DIRS)
        for f in sorted(fns):
            full = os.path.join(dp, f)
            rel = os.path.relpath(full, root).replace("\\", "/")
            if f.endswith((".tscn", ".tres", ".import", ".uid")):
                st = os.stat(full)
                h.update(f"{rel}:{st.st_size}:{int(st.st_mtime_ns)}\n".encode())
            elif f.endswith(".gd"):
                # Only class_name / extends headers affect Godot's global script class cache.
                with open(full, "r", encoding="utf-8", errors="ignore") as fh:
                    head = "".join(fh.readline() for _ in range(12))
                cls = re.search(r"^class_name\s+(\w+)", head, re.M)
                ext = re.search(r"^extends\s+(\w+)", head, re.M)
                h.update(f"{rel}:{cls.group(1) if cls else ''}:{ext.group(1) if ext else ''}\n".encode())
    return h.hexdigest()


def is_import_needed(root: str, stamp_file: str) -> tuple[bool, str]:
    fp = compute_import_fingerprint(root)
    cache_cfg = os.path.join(root, ".godot", "global_script_class_cache.cfg")
    if not os.path.isfile(cache_cfg):
        return True, fp
    if not os.path.isfile(stamp_file):
        return True, fp
    try:
        old = open(stamp_file, "r", encoding="utf-8").read().strip()
        return old != fp, fp
    except OSError:
        return True, fp


def write_import_stamp(stamp_file: str, fp: str) -> None:
    os.makedirs(os.path.dirname(stamp_file), exist_ok=True)
    with open(stamp_file, "w", encoding="utf-8") as fh:
        fh.write(fp + "\n")


def select_impacted_tests(root: str, changed_files: list[str]) -> dict:
    """Compute minimal 1-hop TDAD GUT targets for changed_files."""
    gd_files: dict[str, str] = {}
    all_tests: set[str] = set()
    for dp, dn, fns in os.walk(root):
        dn[:] = [d for d in dn if d not in EXCLUDE_DIRS]
        for f in fns:
            if not f.endswith(".gd"):
                continue
            full = os.path.join(dp, f)
            rel = os.path.relpath(full, root).replace("\\", "/")
            with open(full, "r", encoding="utf-8", errors="ignore") as fh:
                gd_files[rel] = fh.read()
            if rel.startswith("tests/") and os.path.basename(rel).startswith("test_"):
                all_tests.add(rel)

    class_to_file: dict[str, str] = {}
    for rel, txt in gd_files.items():
        m = re.search(r"^class_name\s+(\w+)", txt, re.M)
        if m:
            class_to_file[m.group(1)] = rel

    rev = collections.defaultdict(set)
    for rel, txt in gd_files.items():
        refs: set[str] = set()
        for m in re.finditer(r"res://([\w/\-\.]+\.gd)", txt):
            t = m.group(1)
            if t in gd_files and t != rel:
                refs.add(t)
        for tok in set(re.findall(r"\b([A-Z][A-Za-z0-9_]+)\b", txt)):
            if tok in class_to_file and class_to_file[tok] != rel:
                refs.add(class_to_file[tok])
        for r in refs:
            rev[r].add(rel)

    changed_gd = [f for f in changed_files if f.endswith(".gd") and f in gd_files]
    selected_tests: set[str] = set()
    run_all_tests = False

    for cf in changed_files:
        if cf.endswith("CLAUDE.md") or cf.startswith(".claude/skills/"):
            selected_tests.add("tests/test_guides.gd")
        elif cf.startswith("tools/check_scope"):
            selected_tests.add("tests/tools/test_check_scope.gd")
        elif cf.endswith((".tres", ".tscn")):
            selected_tests.add("tests/test_project_consistency.gd")
            mdir = "tests/" + os.path.dirname(cf).split("/data")[0]
            for t in all_tests:
                if t.startswith(mdir + "/"):
                    selected_tests.add(t)
        elif cf == "project.godot" or cf.startswith("autoloads/"):
            run_all_tests = True

    for cf in changed_gd:
        if cf in all_tests:
            selected_tests.add(cf)
        for dep in rev.get(cf, ()):
            if dep in all_tests:
                selected_tests.add(dep)
        if not cf.startswith("tests/"):
            mdir = "tests/" + os.path.dirname(cf)
            for t in all_tests:
                if t.startswith(mdir + "/"):
                    selected_tests.add(t)

    # Collapse selected tests into subdirectory targets vs root tests/test_*.gd targets
    root_tests = sorted(t for t in selected_tests if os.path.dirname(t) == "tests")
    sub_dirs = sorted(set(os.path.dirname(t) for t in selected_tests if os.path.dirname(t) != "tests"))

    # Prune child dirs if parent dir is already included
    pruned_dirs: list[str] = []
    for d in sub_dirs:
        if not any(d.startswith(p + "/") for p in pruned_dirs):
            pruned_dirs.append(d)

    if len(pruned_dirs) > 5 or len(selected_tests) > len(all_tests) * 0.55:
        run_all_tests = True

    return {
        "changed_files": changed_files,
        "changed_gd": changed_gd,
        "run_all_tests": run_all_tests,
        "test_dirs": ["tests"] if run_all_tests else pruned_dirs,
        "root_tests": [] if run_all_tests else root_tests,
        "selected_test_count": len(all_tests) if run_all_tests else len(selected_tests),
        "total_test_count": len(all_tests),
    }


def main() -> int:
    base = sys.argv[1] if len(sys.argv) > 1 else "origin/main"
    stamp = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.environ.get("TEMP", "."), "gunmo_check", "import_fingerprint.sha256")
    changed = get_changed_files(REPO_ROOT, base)
    plan = select_impacted_tests(REPO_ROOT, changed)
    imp_needed, fp = is_import_needed(REPO_ROOT, stamp)
    plan["import_needed"] = imp_needed
    plan["import_fingerprint"] = fp
    print(json.dumps(plan, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
