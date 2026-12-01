"""Sub-5-second parallel inner-loop verifier for `tools/check.ps1 -Fast`.

Runs concurrently across threads:
  1. arch      - tools/arch_lint.py (~26 ms)
  2. changelog - tools/build_progress.py --check (~15 ms)
  3. lint      - gdlint on changed .gd files only (~0.6 s)
  4. format    - gdformat [--check] on changed .gd files only (~0.6 s)
  5. tests     - 1-hop TDAD scoped Godot GUT directories (~2.5-5.8 s)

Skips Godot `--import` automatically when project.godot, *.tscn, *.tres, *.uid,
*.import, and class_name headers have not changed since the last clean import.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import os
import re
import shutil
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.dirname(TOOLS_DIR)
sys.path.insert(0, TOOLS_DIR)

import native_stamp  # noqa: E402
import protocol_id  # noqa: E402
import select_tests  # noqa: E402


def run_gdtool(tool: str, args: list[str]) -> tuple[int, list[str]]:
    exe = shutil.which(tool)
    if exe:
        cmd = [exe] + args
    else:
        mod = {"gdlint": "gdtoolkit.linter", "gdformat": "gdtoolkit.formatter"}[tool]
        cmd = [sys.executable, "-m", mod] + args
    proc = subprocess.run(cmd, cwd=REPO_ROOT, capture_output=True, text=True)
    lines = (proc.stdout + "\n" + proc.stderr).splitlines()
    return proc.returncode, lines


def step_import(godot: str, log_dir: str, stamp_file: str, fp: str) -> dict:
    t0 = time.perf_counter()
    log_path = os.path.join(log_dir, "import.log")
    for _ in range(3):
        with open(log_path, "w", encoding="utf-8") as lf:
            proc = subprocess.run(
                [godot, "--headless", "--path", REPO_ROOT, "--import"],
                stdout=lf,
                stderr=subprocess.STDOUT,
            )
        if proc.returncode == 0:
            select_tests.write_import_stamp(stamp_file, fp)
            return {"ok": True, "detail": "imported", "lines": [], "s": time.perf_counter() - t0}
    return {"ok": False, "detail": f"crashed 3 times (log: {log_path})", "lines": [], "s": time.perf_counter() - t0}


def step_arch() -> dict:
    t0 = time.perf_counter()
    proc = subprocess.run(
        [sys.executable, os.path.join(TOOLS_DIR, "arch_lint.py")],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
    )
    dt = time.perf_counter() - t0
    if proc.returncode == 0:
        return {"ok": True, "detail": "clean", "lines": [], "s": dt}
    lines = [ln for ln in (proc.stdout + "\n" + proc.stderr).splitlines() if ln.strip()]
    return {"ok": False, "detail": "architecture violation(s)", "lines": lines[:20], "s": dt}


def step_changelog() -> dict:
    t0 = time.perf_counter()
    script = os.path.join(TOOLS_DIR, "build_progress.py")
    if not os.path.isfile(script):
        return {"ok": True, "detail": "skipped", "lines": [], "s": 0.0, "skipped": True}
    proc = subprocess.run([sys.executable, script, "--check"], cwd=REPO_ROOT, capture_output=True, text=True)
    dt = time.perf_counter() - t0
    if proc.returncode == 0:
        return {"ok": True, "detail": "clean", "lines": [], "s": dt}
    lines = [ln for ln in (proc.stdout + "\n" + proc.stderr).splitlines() if ln.strip()]
    return {"ok": False, "detail": "invalid fragment(s)", "lines": lines[:10], "s": dt}


def step_protocol() -> dict:
    t0 = time.perf_counter()
    ok = protocol_id.is_current()
    lines = [] if ok else [f"{protocol_id.TARGET} is out of date: run check.ps1 -Fast -Fix and commit it"]
    detail = "current" if ok else "out of date"
    return {"ok": ok, "detail": detail, "lines": lines, "s": time.perf_counter() - t0}


def step_native() -> dict:
    t0 = time.perf_counter()
    ok = native_stamp.is_current()
    lines = [] if ok else [f"{native_stamp.STAMP} is stale: run tools/build_native.ps1 and commit native/bin"]
    detail = "current" if ok else "out of date"
    return {"ok": ok, "detail": detail, "lines": lines, "s": time.perf_counter() - t0}


def step_lint(changed_gd: list[str]) -> dict:
    t0 = time.perf_counter()
    if not changed_gd:
        return {"ok": True, "detail": "no .gd changes", "lines": [], "s": 0.0, "skipped": True}
    paths = [os.path.join(REPO_ROOT, f.replace("/", os.sep)) for f in changed_gd]
    code, out = run_gdtool("gdlint", paths)
    dt = time.perf_counter() - t0
    if code == 0:
        return {"ok": True, "detail": f"clean ({len(paths)} file(s))", "lines": [], "s": dt}
    problems = [ln for ln in out if re.match(r"^\S.*:\d+: Error:", ln) or "No terminal" in ln]
    lines = problems if problems else out[-5:]
    return {"ok": False, "detail": f"{len(problems) or 1} problem(s)", "lines": lines[:15], "s": dt}


def step_format(changed_gd: list[str], fix: bool) -> dict:
    t0 = time.perf_counter()
    if not changed_gd:
        return {"ok": True, "detail": "no .gd changes", "lines": [], "s": 0.0, "skipped": True}
    paths = [os.path.join(REPO_ROOT, f.replace("/", os.sep)) for f in changed_gd]
    if fix:
        run_gdtool("gdformat", paths)
    code, out = run_gdtool("gdformat", ["--check"] + paths)
    dt = time.perf_counter() - t0
    if code == 0:
        return {"ok": True, "detail": f"clean ({len(paths)} file(s))", "lines": [], "s": dt}
    files = [ln for ln in out if "would reformat" in ln]
    return {"ok": False, "detail": f"{len(files) or 1} file(s) need formatting (run with -Fix)", "lines": files[:15], "s": dt}


def run_gut_invocation(godot: str, log_dir: str, tag: str, extra_args: list[str]) -> tuple[bool, int, int, list[str]]:
    xml_path = os.path.join(log_dir, f"gut_fast_{tag}.xml")
    log_path = os.path.join(log_dir, f"gut_fast_{tag}.log")
    if os.path.exists(xml_path):
        os.remove(xml_path)
    cmd = [godot, "--headless", "--path", REPO_ROOT, "-s", "addons/gut/gut_cmdln.gd"] + extra_args + [
        "-gexit",
        f"-gjunit_xml_file={xml_path}",
    ]
    with open(log_path, "w", encoding="utf-8") as lf:
        subprocess.run(cmd, stdout=lf, stderr=subprocess.STDOUT)

    log_lines = open(log_path, "r", encoding="utf-8", errors="ignore").read().splitlines()
    errors = [ln for ln in log_lines if re.search(r"SCRIPT ERROR|Parse Error|Failed to load", ln)][:5]
    if not os.path.isfile(xml_path):
        return False, 0, 0, errors or [f"no GUT XML output (log: {log_path})"]

    tree = ET.parse(xml_path)
    cases = tree.findall(".//testcase")
    failed = [c for c in cases if c.find("failure") is not None]
    fail_lines: list[str] = []
    for c in failed:
        fail_el = c.find("failure")
        msg = (fail_el.text or fail_el.attrib.get("message", "")).strip()
        msg = re.sub(r"\x1b\[[0-9;]*m", "", msg)
        msg = re.sub(r"\s+", " ", msg)
        fail_lines.append(f"{c.attrib.get('classname', '')} :: {c.attrib.get('name', '')}: {msg}")
    fail_lines.extend(errors)
    passed = len(cases) - len(failed)
    return (len(failed) == 0 and len(errors) == 0), passed, len(cases), fail_lines


def step_tests(godot: str, log_dir: str, plan: dict) -> dict:
    t0 = time.perf_counter()
    test_dirs: list[str] = plan["test_dirs"]
    root_tests: list[str] = plan["root_tests"]
    if not test_dirs and not root_tests:
        return {"ok": True, "detail": "no affected tests", "lines": [], "s": 0.0, "skipped": True}

    invocations: list[tuple[str, list[str]]] = []
    if plan["run_all_tests"]:
        invocations.append(("all", ["-gdir=res://tests"]))
    else:
        if test_dirs:
            gdirs = ",".join(f"res://{d}" for d in test_dirs)
            invocations.append(("dirs", [f"-gdir={gdirs}"]))
        for idx, rt in enumerate(root_tests):
            stem = os.path.splitext(os.path.basename(rt))[0]
            invocations.append((f"root_{idx}", ["-gdir=res://tests", f"-gselect={stem}"]))

    total_passed = 0
    total_cases = 0
    all_ok = True
    all_lines: list[str] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=len(invocations)) as ex:
        futs = [ex.submit(run_gut_invocation, godot, log_dir, tag, args) for tag, args in invocations]
        for fut in futs:
            ok, passed, total, lines = fut.result()
            all_ok = all_ok and ok
            total_passed += passed
            total_cases += total
            all_lines.extend(lines)

    dt = time.perf_counter() - t0
    scope = "full suite" if plan["run_all_tests"] else f"{len(test_dirs)} dir(s), {len(root_tests)} root test(s)"
    return {"ok": all_ok, "detail": f"{total_passed}/{total_cases} passed ({scope})", "lines": all_lines[:15], "s": dt}


def main() -> int:
    parser = argparse.ArgumentParser(description="Fast parallel check inner loop")
    parser.add_argument("--godot", required=True)
    parser.add_argument("--base", default="origin/main")
    parser.add_argument("--log-dir", required=True)
    parser.add_argument("--fix", action="store_true")
    args = parser.parse_args()

    t_start = time.perf_counter()
    os.makedirs(args.log_dir, exist_ok=True)
    stamp_file = os.path.join(args.log_dir, "import_fingerprint.sha256")

    if args.fix:
        protocol_id.write()
    changed = select_tests.get_changed_files(REPO_ROOT, args.base)
    plan = select_tests.select_impacted_tests(REPO_ROOT, changed)
    imp_needed, fp = select_tests.is_import_needed(REPO_ROOT, stamp_file)

    results: dict[str, dict] = {}
    if imp_needed and (plan["test_dirs"] or plan["root_tests"]):
        results["import"] = step_import(args.godot, args.log_dir, stamp_file, fp)
        if not results["import"]["ok"]:
            print(f"FAIL   import    {results['import']['detail']} ({results['import']['s']:.2f}s)")
            return 1
    else:
        reason = "no affected tests" if not (plan["test_dirs"] or plan["root_tests"]) else "fingerprint unchanged"
        results["import"] = {"ok": True, "detail": f"skipped ({reason})", "lines": [], "s": 0.0, "skipped": True}

    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as ex:
        f_arch = ex.submit(step_arch)
        f_chlog = ex.submit(step_changelog)
        f_proto = ex.submit(step_protocol)
        f_native = ex.submit(step_native)
        f_lint = ex.submit(step_lint, plan["changed_gd"])
        f_fmt = ex.submit(step_format, plan["changed_gd"], args.fix)
        f_tests = ex.submit(step_tests, args.godot, args.log_dir, plan)

        results["tests"] = f_tests.result()
        results["arch"] = f_arch.result()
        results["changelog"] = f_chlog.result()
        results["protocol"] = f_proto.result()
        results["native"] = f_native.result()
        results["lint"] = f_lint.result()
        results["format"] = f_fmt.result()

    all_ok = True
    for name in ("import", "tests", "arch", "changelog", "protocol", "native", "lint", "format"):
        r = results[name]
        mark = "SKIP" if r.get("skipped") else ("PASS" if r["ok"] else "FAIL")
        print(f"{mark:<6} {name:<9} {r['detail']} ({r['s']:.2f}s)")
        if not r["ok"]:
            all_ok = False
            for ln in r["lines"]:
                print(f"         {ln}")

    total_s = time.perf_counter() - t_start
    print(f"FAST   total     {total_s:.2f}s (changed: {len(changed)} file(s), {len(plan['changed_gd'])} .gd)")
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
