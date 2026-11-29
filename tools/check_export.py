"""Checks that an exported build and a build run from source have the same protocol id.

Exports a pack to a temporary folder (no export templates needed), prints the protocol id from
it and from the project, and fails if they differ or the exported one logs an error. A .exe that
fails this can't join a host running from the editor.

Usage: python tools/check_export.py --godot <console exe>
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import tempfile

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PRESET = "Windows Desktop"
PROBE = """extends SceneTree


func _init() -> void:
	print("PROTOCOL=", load("res://shared/network/handshake.gd").protocol())
	quit()
"""


def run(cmd: list[str], cwd: str) -> str:
    proc = subprocess.run(
        cmd, cwd=cwd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=180
    )
    return proc.stdout + proc.stderr


def probe(godot: str, where: list[str], script: str, cwd: str) -> tuple[str | None, str]:
    out = run([godot, "--headless", *where, "--quit-after", "60", "-s", script], cwd)
    match = re.search(r"PROTOCOL=(\d+)", out)
    return (match.group(1) if match else None), out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True)
    godot = parser.parse_args().godot
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        script = os.path.join(tmp, "probe.gd")
        with open(script, "w", encoding="utf-8") as fh:
            fh.write(PROBE)
        pack = os.path.join(tmp, "game.pck")
        log = run([godot, "--headless", "--path", REPO_ROOT, "--export-pack", PRESET, pack], REPO_ROOT)
        if not os.path.isfile(pack):
            print("Export failed:\n" + log[-1500:])
            return 1
        source, source_log = probe(godot, ["--path", REPO_ROOT], script, REPO_ROOT)
        exported, export_log = probe(godot, ["--main-pack", pack], script, tmp)
    if source is None or exported is None:
        print("No protocol id printed.\n" + (source_log if source is None else export_log)[-1500:])
        return 1
    if source != exported:
        print(f"Protocol id differs: {source} from source, {exported} exported (they can't join).")
        return 1
    if "handshake.gd:" in export_log or "SCRIPT ERROR" in export_log:
        print("The exported build logged errors:\n" + export_log[-1500:])
        return 1
    print(f"protocol {source} from source and exported")
    return 0


if __name__ == "__main__":
    sys.exit(main())
