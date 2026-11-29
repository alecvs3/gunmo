"""Validate and compile append-only JSON changelog fragments into docs/PROGRESS.md.

Eliminates merge conflicts on docs/PROGRESS.md across parallel branches and AI
worktrees by keeping each PR's changelog entry in its own JSON file under
docs/changelog.d/.

Usage:
  python tools/build_progress.py          # validate fragments and update docs/PROGRESS.md
  python tools/build_progress.py --check  # validate fragments only (exit 0 if clean, 1 if invalid)
"""

from __future__ import annotations

import argparse
import datetime
import json
import os
import re
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FRAGMENTS_DIR = os.path.join(REPO_ROOT, "docs", "changelog.d")
PROGRESS_PATH = os.path.join(REPO_ROOT, "docs", "PROGRESS.md")

START_MARKER = "<!-- CHANGELOG_START -->"
END_MARKER = "<!-- CHANGELOG_END -->"

REQUIRED_KEYS = ("date", "title", "summary")
OPTIONAL_KEYS = ("pr", "area", "verified")
ALLOWED_KEYS = set(REQUIRED_KEYS) | set(OPTIONAL_KEYS)
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")


def validate_fragment(rel_path: str, data: object) -> list[str]:
    """Validate one parsed JSON fragment and return a list of human-readable errors."""
    errors: list[str] = []
    if not isinstance(data, dict):
        return [f"{rel_path}: root JSON value must be an object, got {type(data).__name__}"]

    unknown = sorted(set(data.keys()) - ALLOWED_KEYS)
    if unknown:
        errors.append(
            f"{rel_path}: unknown key(s): {', '.join(unknown)} "
            f"(allowed: {', '.join(sorted(ALLOWED_KEYS))})"
        )

    for key in REQUIRED_KEYS:
        if key not in data:
            errors.append(f"{rel_path}: missing required key '{key}'")
            continue
        val = data[key]
        if not isinstance(val, str):
            errors.append(
                f"{rel_path}: key '{key}' must be a string, got {type(val).__name__}"
            )
        elif not val.strip():
            errors.append(f"{rel_path}: key '{key}' must not be empty")

    date_val = data.get("date")
    if isinstance(date_val, str) and date_val.strip():
        if not DATE_RE.match(date_val):
            errors.append(f"{rel_path}: key 'date' must use YYYY-MM-DD format, got {date_val!r}")
        else:
            try:
                datetime.date.fromisoformat(date_val)
            except ValueError:
                errors.append(f"{rel_path}: key 'date' is not a valid calendar date: {date_val!r}")

    for key in OPTIONAL_KEYS:
        if key in data and data[key] is not None:
            val = data[key]
            if not isinstance(val, str):
                errors.append(
                    f"{rel_path}: optional key '{key}' must be a string, got {type(val).__name__}"
                )

    return errors


def load_fragments(fragments_dir: str) -> tuple[list[dict], list[str]]:
    """Read and validate all *.json files in fragments_dir."""
    if not os.path.isdir(fragments_dir):
        return [], [f"{os.path.relpath(fragments_dir, REPO_ROOT)}: directory does not exist"]

    entries: list[dict] = []
    errors: list[str] = []

    for name in sorted(os.listdir(fragments_dir)):
        if not name.endswith(".json"):
            continue
        full_path = os.path.join(fragments_dir, name)
        if not os.path.isfile(full_path):
            continue
        rel_path = os.path.relpath(full_path, REPO_ROOT).replace("\\", "/")
        try:
            with open(full_path, "r", encoding="utf-8") as fh:
                data = json.load(fh)
        except json.JSONDecodeError as exc:
            errors.append(f"{rel_path}: invalid JSON at line {exc.lineno}, col {exc.colno}: {exc.msg}")
            continue
        except OSError as exc:
            errors.append(f"{rel_path}: could not read file: {exc}")
            continue

        file_errors = validate_fragment(rel_path, data)
        if file_errors:
            errors.extend(file_errors)
            continue

        entry = dict(data)
        entry["_file"] = name
        entries.append(entry)

    # Newest date first; deterministic reverse-filename tie-breaker.
    entries.sort(key=lambda item: (item["date"], item["_file"]), reverse=True)
    return entries, errors


def render_section(entries: list[dict]) -> str:
    """Render the generated markdown block including start/end markers."""
    lines: list[str] = [
        START_MARKER,
        "## Recent Changes",
        "",
        "_Auto-generated from `docs/changelog.d/` via `python tools/build_progress.py`. "
        "Do not edit this section manually; add a new JSON fragment instead._",
    ]

    if not entries:
        lines.extend(["", "_No changelog fragments yet._"])
    else:
        for entry in entries:
            date = entry["date"].strip()
            title = entry["title"].strip()
            summary = entry["summary"].strip()
            area = (entry.get("area") or "").strip()
            pr = (entry.get("pr") or "").strip()
            verified = (entry.get("verified") or "").strip()

            meta_parts: list[str] = []
            if area:
                meta_parts.append(f"`{area}`")
            if pr:
                meta_parts.append(pr)
            meta = f" ({', '.join(meta_parts)})" if meta_parts else ""

            lines.extend(["", f"### {date} — {title}{meta}", summary])
            if verified:
                lines.append(f"- **Verified:** {verified}")

    lines.append(END_MARKER)
    return "\n".join(lines)


def update_progress(progress_path: str, rendered_block: str) -> bool:
    """Update or insert the generated changelog section in docs/PROGRESS.md.

    Returns True if the file changed, False if it was already up to date.
    """
    with open(progress_path, "r", encoding="utf-8", newline="") as fh:
        original = fh.read()

    newline = "\r\n" if "\r\n" in original else "\n"
    block = rendered_block.replace("\n", newline)

    has_start = START_MARKER in original
    has_end = END_MARKER in original

    if has_start != has_end:
        raise ValueError(
            f"{progress_path} has mismatched changelog markers "
            f"(start={has_start}, end={has_end})"
        )

    if has_start and has_end:
        start_idx = original.index(START_MARKER)
        end_idx = original.index(END_MARKER)
        if end_idx < start_idx:
            raise ValueError(f"{progress_path} has {END_MARKER} before {START_MARKER}")
        updated = original[:start_idx] + block + original[end_idx + len(END_MARKER) :]
    else:
        lines = original.splitlines(keepends=True)
        insert_at = min(3, len(lines))
        prefix = "".join(lines[:insert_at])
        suffix = "".join(lines[insert_at:])

        if prefix and not prefix.endswith(newline):
            prefix += newline
        prefix_sep = newline if not prefix.endswith(newline + newline) else ""
        suffix_sep = "" if suffix.startswith(newline) or not suffix else newline
        updated = prefix + prefix_sep + block + newline + suffix_sep + suffix

    if updated == original:
        return False

    with open(progress_path, "w", encoding="utf-8", newline="") as fh:
        fh.write(updated)
    return True


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Validate and compile docs/changelog.d/*.json into docs/PROGRESS.md."
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Validate all JSON fragments and exit 0 if clean, 1 if invalid.",
    )
    args = parser.parse_args(argv)

    entries, errors = load_fragments(FRAGMENTS_DIR)
    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        print(
            f"changelog: FAILED ({len(errors)} error(s) across docs/changelog.d/)",
            file=sys.stderr,
        )
        return 1

    if args.check:
        print(f"changelog: OK ({len(entries)} fragment(s) valid)")
        return 0

    rendered = render_section(entries)
    try:
        changed = update_progress(PROGRESS_PATH, rendered)
    except (OSError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    status = "updated" if changed else "unchanged"
    print(f"changelog: docs/PROGRESS.md {status} ({len(entries)} fragment(s))")
    return 0


if __name__ == "__main__":
    sys.exit(main())
