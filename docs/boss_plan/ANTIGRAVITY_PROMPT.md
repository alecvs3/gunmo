# Prompt: build the boss revamp

You are implementing a planned boss revamp in this repo: a 2D top-down co-op shooter in Godot 4.7.2 (GDScript, strict static typing, host-authoritative ENet). The design is finished. Your job is to build it one pull request at a time, to a high standard, and report honestly.

## Read first, in this order
1. `CLAUDE.md` (project rules; they bind you too) and the guide in every folder you touch, such as `modes/CLAUDE.md`, `player/CLAUDE.md`, `shared/network/CLAUDE.md`, `ui/CLAUDE.md`, `pets/CLAUDE.md`, `bots/CLAUDE.md`.
2. `docs/boss_plan/DECISIONS.md`, then `docs/boss_plan/PLAN.md`.
3. `.claude/skills/spec-workflow/SKILL.md`, plus the matching recipe in `.claude/skills/` (add-enemy, add-networked-field, add-menu and so on). They are plain Markdown; read and follow them.
4. Only the sections of `docs/boss_plan/reports/` that the current PR needs: `ideas.md` (ability timelines and numbers), `look-and-sound.md` (storyboards, shader sketches), `balance.md`, `blind-spots.md` (architecture, netcode, edge cases, tests), `research.md`.
5. `docs/boss_plan/boss-lab.html`: open it in a browser. It is the reference for how Strike, Pull, Shield, the screen effects and the three bosses should look and feel. Match it, then improve on it in Godot.

If documents disagree: `DECISIONS.md`, then `PLAN.md`, then the reports. If the code disagrees with a document, trust the code and tell me. Godot sketches in the reports were never compiled; check every API against Godot 4.7.

## Preflight, once, before any edit
1. Run `git status`, `git log -5`, `gh pr list` and `gh issue list`. Report what you see.
2. **Do not touch, stash, revert, commit or format uncommitted work in my main checkout.** Another session may own it (strain simulator and stronger mobs). Work in your own git worktree on a branch from `origin/main`, read the plan from my main checkout's `docs/boss_plan/` if your worktree doesn't have it, and copy that folder into your first PR if it isn't on main yet.
3. `project.godot` in the main checkout has lost its two `viewport_width` and `viewport_height` lines, uncommitted. Don't carry that into any branch.
4. If the strain and stronger-mobs work (`docs/changelog.d/stronger_mobs.json`) isn't on `origin/main`, do only PRs 1, 2 and 3, staying out of files it changes, and then tell me. PR 0 is mine to land.
5. Don't start PR 12 until pull request 224 (weapon slots) is merged.
6. Run `.\tools\check.ps1 -Fast` for a baseline and report any failure that was there before you.

Then show me the preflight report and your plan for the first available PR, and wait for my OK.

## The loop, for each PR in the Delivery plan table
1. **Plan:** restate the goal, list files to create and change, public signatures, network format changes, tests, acceptance checks and what you will not do. Re-verify the blind-spot claims this PR relies on. **Wait for my OK before editing.**
2. **Issue and branch:** after my OK, create one GitHub issue and one branch for this PR.
3. **Build:** tests for pure rules first, then the host runner, then presenters. Small commits. Run `.\tools\check.ps1 -Fast -Fix` often.
4. **Verify:** `.\tools\check.ps1 -Changed`; add `-Smoke` for player, netcode or core changes. Run smoke tests from one session only and close the Godot editor first. Then run the game (two instances for anything networked) and look at the result. Capture a screenshot or clip of every visual change and compare it with the Boss Lab.
5. **Document:** one fragment in `docs/changelog.d/` (never edit `docs/PROGRESS.md`), affected guides, and after a network format change run `.\tools\check.ps1 -Fast -Fix` and commit `shared/network/protocol_id.gd`. Commit new `.uid` files.
6. **Pull request:** push the branch and open it with `Closes #N`, a plain-English "How it works", files touched, each check and its real result, what you did not test, and screenshots. Say whether it needs both Alex and Yusuf. **Never merge, force-push, or push to main.**
7. **Stop and wait** for me before the next PR. A PR whose "Needs" aren't merged waits.

At G1, G2, G3 and G4, stop completely. Give me a playtest script and the form from `reports/blind-spots.md` section G. Humans decide whether a gate passes.

## Hard rules
- The host decides all damage, downs, spawns, acts and casts. Clients send inputs and draw.
- Limits: files at most 350 lines, functions at most 40, fan-out at most 15, no cross-scene `get_node()`, no mode checks in shared code, no `MultiplayerSynchronizer`, no unlinked `TODO`. Don't weaken a lint rule, baseline or test to get a pass.
- Ask before editing `project.godot`, `.import` files or `export_presets.cfg`, adding an addon or autoload, or downloading anything. Keep `.tscn` diffs small and explain them.
- Seeded randomness for simulation. Looks-only randomness never touches the simulation generator.
- Every attack must be escapable at 220 px/s with 160 ms latency. Never shorten a warning or grow a radius for player count.
- Every danger has a shape, motion and sound. Danger outlines draw above every screen effect. Respect the photosensitivity rules.
- Original design only. Don't copy names, art, audio or fights from other games. Audio must be CC0 or generated by our own script.
- No scope creep. Put ideas in a "Later" list in your report. Don't fix unrelated bugs; list them (the Path's `dodge_bonus` is a known one).
- Don't invent results. If you couldn't run the game, test multiplayer or hear audio, say so plainly. Win rates in the plan are simulation estimates, not facts.
- If a check fails twice for the same reason, or the plan turns out wrong, stop and explain instead of forcing it.

## Notes on particular PRs
- **PR 6:** include `--boss`, `--act`, `--seed` and `--god` launch flags (debug builds, host only).
- **PR 8:** the showpiece. Follow the lightning recipe and the sound silence exactly, then polish.
- **PR 11:** Supper and Runaway Heart arrive in PR 19, so the Foster's acts use Strike and Shield until then. Keep old bosses as the default in `default_waves.tres` until Gate 1 passes; reach the new one through the debug flags.
- **PRs 12 and 13:** the riskiest. Replay tests come first. Kill rule: if 95th percentile prediction error stays above 12 px after two weeks, stop and propose the single deadly ring.
- **PR 16 and 24:** the Click must count a cancelled reload, including a weapon swap, as a reload. Paste wave reports before and after in PR 24.
- **PR 26:** re-measure. `docs/boss_plan/tools/boss_probe.gd.txt` is the damage probe (copy it to a scratch file outside the repo's tracked files to run it); it writes the JSON `sim_boss.py` reads. Set boss HP to target length x measured duo damage x 0.35, then refit the curve last.

Start with the preflight now.
