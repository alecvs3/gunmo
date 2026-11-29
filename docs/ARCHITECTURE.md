# Architecture & System Reference

On-demand reference moved out of root `CLAUDE.md` so daily agent sessions stay under 1K hot-memory tokens while keeping the complete system map, tick loop, rules, and glossary intact.

## What this is
A 2D top-down multiplayer shooter in Godot **4.7.2** by **Alex** (Dev A) and **Yusuf** (Dev B). Bots fill empty slots.
- **Waves (co-op):** players team up against 25 waves that escalate via emergent interacting systems, upgrading between waves.
- **Gun Game (FFA):** players and bots climb a weapon ladder defined by `MatchSettings`.
- **Controls:** WASD + mouse aim (twin-stick on controller). 2D nodes only (`CharacterBody2D`, `Area2D`, `NavigationAgent2D`, `TileMapLayer`).
- **Open decisions (ask, don't assume):** [art style] · [target platform]

## System map
Folders marked `*` have their own `CLAUDE.md` with subsystem details. Read it before working there.
```
autoloads/       EventBus (signals only), NetworkManager (connection, clock, channel, replicator,
                 lag compensator, stats), GameSettings (name, fullscreen)
shared/network/* netcode: clock, channel, snapshots, prediction history, lag compensation
shared/components/ HealthComponent, HitboxComponent, WeaponComponent, Knockback, Wallet, Score,
                 DisplayDelay, DamageType (Kinetic, Pierce, Blast, Arcane)
shared/feedback/ looks and sounds only: HitFeedback, FeedbackSystem, FeedbackData, SoundData +
                 SoundPlayback (assets/kenney_sounds/, assets/pixabay_sounds/), PredictedHits
player/*         Player scene: input, movement (PlayerMotor), prediction, snapshot (PlayerNetSync)
weapons/*        WeaponData, Shot, Bullet, ProjectileSystem, rockets (Explosion), TimelineHits
shared/          WindowRules, Groups
upgrades/        ShopCatalog, UpgradeData, PlayerStats, ShopRules
enemies/         Chaser (one scene for every EnemyData), enemies/data/*.tres, behaviours/,
                 EnemyTrait (enemies/data/traits/), looks/ (EnemyLook), EnemyCrowd
bots/*           BotController (host only) + BotBrain (pure decisions), bots/profiles/*.tres
pets/*           Waves pets: PetData/PetCatalog (pets/data/*.tres), PetLook, PetFollower
path/*           Waves Path: PathNode/PathTree (path/data/*.tres), PathEffect kinds, PathRules
modes/*          GameMode base, WaveMode + modes/waves/ (difficulty/, progression/),
                 GunGameMode + modes/gun_game/, MatchSettings
ui/*             menus, HUD, scoreboard, shop, results, F3 overlay; HudMenu
levels/          MapData (levels/data/*.tres) -> Level scene; MapCheck validates every map
tests/           GUT tests mirroring folders; tests/net/ = multiplayer smoke scenarios
tools/           check.ps1, fast_check.py, arch_lint.py, select_tests.py, build_progress.py,
                 wave_report.ps1, balance_graphs.ps1
```

## Tick & shot execution order (60 Hz)
- **Host tick:** `NetChannel` reads packets first -> each `Player` takes its next `InputCommand` (human: `CommandQueue`, bot: `BotController`) and runs `simulate()` -> enemies, bullets, and modes run -> `Replicator` captures every `NetEntity` and sends snapshots -> `NetChannel` sends last.
- **Client:** own player is predicted (`PlayerPrediction` runs `simulate()` immediately and reconciles with host state); everything else interpolates from snapshots at `NetClock`'s render tick.
- **Shot flow:** `simulate()` fires -> `EventBus.shot_fired` (host) or `shot_predicted` (owner) -> `ProjectileSystem` spawns a `Bullet` -> host decides hit and broadcasts bullet end.

## Architecture rules
Rules marked **[linted]** are partly checked by `tools/arch_lint.py`. It misses some breaches (`/root/` paths, unseeded randomness outside player and bullet code, untyped code), so a clean lint is not proof.
1. **Host decides everything that matters:** damage, health, kills, spawns, wave state, upgrades, ladder progress, bot/enemy AI. Clients only send inputs and requests, and the host checks them. Never trust a client to report damage or kills.
2. **Multiplayer from day one:** test every gameplay feature with 2 instances (`Debug -> Customize Run Instances`).
3. **Bots and enemies run only on the host** and replicate via `NetEntity`.
4. **Composition over deep inheritance:** build players, bots, and enemies from `HealthComponent`, `HitboxComponent`, `WeaponComponent`.
5. **Talk through `EventBus` signals [linted]:** no cross-scene `get_node()` paths.
6. **Tuning numbers live in Resources (`.tres`), never in code:** `WeaponData`, `UpgradeData`, `EnemyData`, `WaveSchedule`, `WaveModifier`, `BotProfile`, `MatchSettings`.
7. **Mode logic stays in `modes/` [linted]:** shared systems never check which mode is running.
8. **Only the three autoloads (`EventBus`, `NetworkManager`, `GameSettings`).** Ask before adding another.
9. **Networking follows `docs/NETCODE.md` [linted]:** continuous state via `NetEntity` snapshots (never `MultiplayerSynchronizer`), player actions via `InputCommand`, one-off messages via `NetChannel`, deterministic `Player.simulate()`, and a protocol id generated from the wire-format files (`shared/network/protocol_id.gd`).

## Code style
- `snake_case` files/vars/funcs, `PascalCase` `class_name`, `UPPER_SNAKE` constants, past-tense signals (`died`, `wave_cleared`).
- `@export` for designer-tweakable tuning; scripts `<= 350 LOC` and functions `<= 40 LOC` **[linted]**; fan-out `<= 15` **[linted]**.
- No commented-out or unused code; no `TODO` without an issue number (`# TODO(#42): ...`) **[linted]**.

## Verification tiers & CI rules
- **Iterating (`.\tools\check.ps1 -Fast`):** skips unchanged `--import`, runs `arch_lint.py`, changelog validation, changed-file `gdlint`/`gdformat`, and 1-hop TDAD scoped GUT tests in parallel.
- **Pre-PR (`.\tools\check.ps1 -Changed`):** runs full GUT, full `lint`/`format`/`arch`, plus the scoped smoke scenarios from `tools/check_scope.json` (docs-only runs none).
- **Big change (`.\tools\check.ps1 -Smoke` + `full-checks` label):** netcode, autoloads, player, `main.tscn`, `project.godot`, `modes/game_mode.gd`, check tools, unmapped files, or >25 changed files.
- **Timing scenarios (`F`, `G`, `H`, `I`):** unreliable locally if the Godot editor or a game window is open; let CI decide rather than loosening budgets.
- **New top-level folder or smoke scenario:** add it to `tools/check_scope.json` in the same PR (`tests/tools/test_check_scope.gd` checks).

## Ownership
- No fixed areas yet: Alex and Yusuf work anywhere.
- **Both review:** `autoloads/`, `shared/`, `modes/` base class, `main.tscn`, `project.godot`.

## Glossary
- **Tier:** one gun on the Gun Game ladder.
- **Wave difficulty:** 0–10 score from enemies' own stats across five axes (Toughness, Melee, Pressure, Ranged, Sustain), scaled by player count.
- **Wave modifier:** rule applied to a wave (e.g., armored, fast, regenerating).
- **Damage type / trait:** Kinetic, Pierce, Blast, Arcane vs. enemy traits (Armored, Swarm).
- **Progression:** estimated team strength going into a wave in difficulty units.
- **Strain:** how far a wave exceeds team progression on its active axes (`StrainCurve`).
- **Bot profile:** Resource tuning bot reaction time, aim error, awareness, and playstyle.
