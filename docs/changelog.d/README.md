# Changelog Fragments (`docs/changelog.d/`)

Instead of editing the large `docs/PROGRESS.md` file directly on every branch (which causes frequent merge conflicts across parallel branches and AI worktrees), record finished features, fixes, and known limitations as **append-only JSON fragments** in this folder.

## Adding a fragment

Create a new file named `docs/changelog.d/<pr-or-slug>.json` (for example, `pr215_laser_rifle.json` or `fix_shielder_stun.json`) using this schema:

```json
{
  "date": "YYYY-MM-DD",
  "pr": "#NNN or branch",
  "title": "Short plain-English summary",
  "area": "tools | enemies | weapons | modes | ui | shared | docs",
  "summary": "1-3 sentences: what changed and how it works",
  "verified": "Which checks ran (e.g. check.ps1 -Fast, smoke C/D)"
}
```

### Fields

- **`date`** *(required, string)* — ISO date in `YYYY-MM-DD` format.
- **`title`** *(required, string)* — Short plain-English headline for the change.
- **`summary`** *(required, string)* — 1–3 sentences describing what changed and how it works.
- **`pr`** *(optional, string)* — PR number (e.g. `"#215"`) or branch/slug name.
- **`area`** *(optional, string)* — Primary area touched (e.g. `tools`, `enemies`, `weapons`, `modes`, `ui`, `shared`, `docs`).
- **`verified`** *(optional, string)* — Checks that were run (e.g. `check.ps1 -Fast, smoke C/D`).

## Validating and building `docs/PROGRESS.md`

- **Validate fragments** (also safe to run in CI / hooks):
  ```powershell
  python tools/build_progress.py --check
  ```
- **Rebuild the generated section** near the top of `docs/PROGRESS.md` (between `<!-- CHANGELOG_START -->` and `<!-- CHANGELOG_END -->`, leaving all older history untouched):
  ```powershell
  python tools/build_progress.py
  ```
