"""Claude Code PostToolUse hook: instant (~26 ms) architecture guardrail after editing a .gd file.

Reads the hook payload (JSON) from stdin. If the edited file is a production .gd script,
runs tools/arch_lint.py and prints remediation instructions ONLY if that edited file has a
violation (silent exit 0 when clean, adding zero context tokens on valid edits).
"""

from __future__ import annotations

import json
import os
import sys

HOOKS_DIR = os.path.dirname(os.path.abspath(__file__))
TOOLS_DIR = os.path.dirname(HOOKS_DIR)
REPO_ROOT = os.path.dirname(TOOLS_DIR)

if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

import arch_lint  # noqa: E402


def main() -> int:
    try:
        payload = json.load(sys.stdin)
    except ValueError:
        return 0

    tool_input = payload.get("tool_input") or {}
    path = tool_input.get("file_path") or ""
    if not path.endswith(".gd") or not os.path.isfile(path):
        return 0

    try:
        rel = os.path.relpath(os.path.abspath(path), REPO_ROOT).replace("\\", "/")
    except ValueError:
        return 0

    if rel.startswith(("tests/", "..", ".claude/")):
        return 0

    violations, _ = arch_lint.scan_repo(REPO_ROOT)
    mine = [v for v in violations if v["file"] == rel]
    if not mine:
        return 0

    # Non-blocking remediation feedback directly in tool output so the agent fixes in 1 turn.
    sys.stderr.write("Architecture lint alert on " + rel + ":\n")
    sys.stderr.write(arch_lint.format_remediation(mine) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
