# Boss revamp: final decisions

This file beats `PLAN.md`, and both beat everything in `reports/`. The developers can overrule any line.

## Developer answers (recommended defaults, not yet confirmed)
| # | Question | Answer in use |
|---|---|---|
| 1 | Strike may take a share of max health? | Yes: the larger of 45/60/75 and 70/64/69% of max health; the share is reduced by the square root of armor; never kills from full health |
| 2 | Pull contact | Downs the player through the normal pipeline, body spat out 240 px away; revivable |
| 3 | Speed builds vs Pull | `pull *= 1 + 0.7 * max(move_speed / 220 - 1, 0)`; each player sees their own point-of-no-return ring |
| 4 | Retry | Boss Rehearsal in v1; paid retry later, out of scope |
| 5 | Modifiers on the boss itself | HP and speed at most x1.15, Armored 0.85 taken, Regenerating off; adds keep full modifiers |
| 6 | Foster difficulty | As planned |
| 7 | Rejoin at wave 25 | Out of scope (issue 46); spectate until then |
| 8 | Maps | Tune on Test Arena; Pit and Outpost must pass with the Pull weakened to fit |

## Conflicts between the reports, settled
- **Bosses:** The Foster (10), The Listener (20), The Understudy (25). Old boss files stay playable until Gate 4.
- **Strike:** T 2.0 s, R 240/270/280, cooldown 10/8/7. Silence 1.6 to 2.0 s. Drawn ring is 8 px larger than the judged one. Ignores walls.
- **Pull:** formula and timeline from `reports/ideas.md` 5.3, R 430, contact 70 px. Strength 0.85 (Listener act 2, Understudy act IV), 1.0 (Listener acts 4 and 5), 1.2 (Understudy act V). Listener's mouth shuts after the first victim; the Understudy's does not. Interrupt 2,500 / 5,500 for a duo, scaled like HP. Solo mercy once, wave 20 only. The wall half-pull rule is dropped.
- **Pull anchors:** grid scan for clearance, never map markers; strength capped by clearance.
- **Shield HP (duo):** 2,100 (second one 60%) / 7,000 / 18,000, scaled like boss HP. Double damage after 40 s, forced break at 60 s.
- **Boss HP:** the table in `PLAN.md`, sent in units, scale fixed at spawn. These were tuned on the pre-stronger-mobs game; re-measure in PR 26 and flag it in any playtest before then.
- **Boss bounty:** shared equally among standing players and always paid. Keep whatever totals are on main; do not restore 310/1,000/1,560.
- **Damage taken cap** x2.0 total. Tempest-like percent hits: at most 0.5% of the current act's HP per hit. Pets do half damage to shields.
- **Called enemies:** only the first 12 per fight give any reward or stack. Called + filler enemies stay inside the wave's 40; about 12 filler.
- **Healing:** no timed boss bleed. Past 2x the target length (L = 88/140/210 s) pet and Path healing fades to zero over 60 s (untested, tune at Gates 2 and 3).
- **Soft enrage** from 1.5 x L: gaps shrink 10% per 20 s, floor 60%. Telegraphs never shrink.
- **Revive fatigue** (boss waves only): bleed-out 20, 16, 12, minimum 8 s; after the team's third revive, each takes 1 s longer; Foster revives give 50% HP.
- **Effects** never change controls, aim or speed. No slows on players in the boss kit. Reduced Darkness changes only drawing.
- **Draw order:** world, pets, Blackout, danger zones, reticle and tags, HUD, menus. Never use `Engine.time_scale`.
- **Code layout:** `enemies/boss/` (the layout in `reports/blind-spots.md` A.1), with the visuals report's `bosses/fx` content under `enemies/boss/fx/`. Screen overlays go in `ui/`. Force fields in `shared/network/`.
- **PR numbers:** use `PLAN.md`. The blind-spot report's numbers are older.

## Known traps
- `enemies/chaser.gd` is at fan-out 15/15, so it cannot name a new class. Use Callable hooks.
- Host must clamp `client_tick` before simulating a Pull. Force fields stay registered 1 s after they end. Early snap-shut is announced 0.30 s ahead. Strip inward enemy knockback during a Pull.
- Never consume `WaveSpawner._rng` for boss rolls; use a generator seeded from the wave seed.
- Never reuse `HealthComponent.shield` for the boss shield (it fires ON_HIT procs on 0 damage).
- Seraphim revives in place: after a devour it must relocate the player and give 2 s devour immunity.
- EventBus signals must be emitted and connected in the same PR (a test checks).
- Repo is public: CC0 or self-made audio only, with a license README per folder.

## Approved post-audit upgrades
- **Blackout & danger layers:** lock `ScreenFxLayer` on `CanvasLayer 5` beneath `DangerOverlay` (`CanvasLayer 8`, `follow_viewport_enabled = true`), verified against `FairView` zoom in PR 7.
- **Boss hit-feel & Vulnerable payoff:** directional hit-sparks, subtle per-part recoil, grounded contact shadows + colored floor-bounce light, progressive Act wear, directional camera kick + zoom-punch (`1.0 -> 1.03 -> 1.0`, gated by `monitor_safe_zoom`) on Shield break/death, and projectile-clearing shockwaves on Act transitions.
- **Revive fatigue safety:** cap revive hold time at 4.5 s (or pause bleed-out while reviving) and add 1.5 s post-revive Strike/Pull grace.
- **Playloop & Defeat screen:** subtle wave 9/19/24 pre-boss foreshadowing, direct "Rehearse This Boss" button + near-miss progress on Defeat, "Exhaustion" HUD cue for `2x L` healing fade, and `EffectIcons` placed cleanly above/beside PR #226's bottom-left `TeammateHudDock`.
- **Multiplayer scaling & Power Pass (before PR 26):** split 1P–4P scaling across non-boss HP/dmg multipliers, `player_scale`, `max_alive`, and `spawn_interval`, plus a pet/Shotgun/Path Power Pass (integrating any incoming balancing work from `main`) before refitting `DifficultyCurve` in PR 26.
