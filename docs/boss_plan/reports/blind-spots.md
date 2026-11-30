> Written BEFORE the final decisions. Where this differs from `docs/boss_plan/PLAN.md` or `docs/boss_plan/DECISIONS.md`, those win. All measurements predate the stronger-mobs change.

# Blind spots: engine, netcode, interactions, delivery

Read in the repo 2026-11-29 (main b4c14de + uncommitted strain work). Nothing was run except `arch_lint.py` (clean) and standalone arithmetic (pull formula, wall clearances). **[U]** = unverified or a guess.

## 0. Findings that change the design
1. **`enemies/chaser.gd` is at fan-out 15/15** (counted with `arch_lint.build_fan_out`): it cannot name one new class. `player.gd` is 14 and PR #224 adds `WeaponSlots`, so probably 15; `player_loadout.gd` 15, `hud.gd` 14. Lines: `projectile_system.gd` 344/350, `bullet.gd` 335, `bot_controller.gd` 316. The boss must be a sidecar node.
2. **The Pull does not kill fast builds.** Shop +24% and Path +30% (fleet_foot .10, ghost_step .12, spur .08) give about 339 px/s; pull at contact is 250 (m 1.0) or 300 (m 1.2). At 273 px/s, m 1.0 already has no point of no return. Kill procs add 15-25%. Fix in B.3.
3. **Pets cannot be told from guns.** Every `hit()` carries only the player's id (`hitbox_component.gd:43`; pets at `soldier_powers.gd:156`, `leviathan_powers.gd:119`, `wizard_powers.gd:223`). "Pets 50% to shield", "pets uncounted", "direct hits only" need a hit-origin argument in shared code.
4. **The "immovable" boss moves.** The Arcanist rune does `enemy.global_position += pull`, bosses included (`wizard_powers.gd:150`); rooted enemies still take knockback (`enemy_motion.gd:38`) and body shove (`chaser.gd:118`).
5. **Boss HP overflows the wire** (u16, `enemy_net_state.gd:42`), and bosses have **no per-player HP today** (`wave_draft.gd:92` adds the boss unscaled; player scale only adds filler).
6. **Learning costs a 20-wave run.** Defeat only offers `restart()` to the lobby. "Wipe first, then learn" needs Rehearsal in v1 (F).
7. **Pull anchors cannot be map markers.** Measured wall clearance: best Pit marker 160, best Pit point 220. PNR+60 needs 173 (m 1.0) or 231 (m 1.2). Pit can never host m 1.2; only one Outpost marker (250) can. Corrects the ideas doc's "markers, no authoring".
8. **Boss Cores and bounty vanish** when the killing blow has no player in the level (source 0, or one who just left): the early return at `wave_economy.gd:50` precedes `pay_boss` (:62).
9. **No audio buses, loops or pitch sweeps** (`sound_playback.gd` is one-shot on Master) and no settings menu (#49 open). Dread audio and the locked "toggles in settings" need both.
10. **"Boxed in by adds" cannot happen:** players collide with walls only (`player.tscn` layer 2, default mask 1). The real add threat during Pull is inward knockback: a Charger's 900 px/s slides a player about 169 px (friction 2400).

## A. Architecture

### A.1 Shape
`EnemyData.boss_kit: BossKit` (null = today's phase boss, so old bosses stay playable by data). `WaveSpawner._spawn` adds a host-only `BossDirector` child when a kit exists. `Level` adds an every-peer `BossStage`, just as it adds `PetEffects`. No new enemy scene: the levels' `_spawnable_scenes` and `main.tscn` stay untouched.

| Class (new folder `enemies/boss/`) | Kind | Job | Lines [U] |
|---|---|---|---|
| `BossKit`, `BossAct`, `AbilitySlot` | Resource | acts, gates, abilities, gaps, add calls | 60 each |
| `BossAbility` + one per ability | Resource | numbers; pure `zones()`, `orders()`, `add_stats()` | 80-120 |
| `ActMachine`, `AbilityBag`, `DamageGate` | pure | gates, min 6 s, enrage, Vulnerable decay / shuffle / clamp, shield, cap | 200/50/90 |
| `BossDirector` | host Node | owns the machine, steps one runner, publishes | 250 |
| `AbilityRunner` + one per ability | host RefCounted | begin/step/cancel; no drawing | 60-180 |
| `VictimJudge` | host, pure core | verdict per victim timeline | 90 |
| `DangerZone`, `BossOrder`, `BossContext` | RefCounted | zones and orders for bots, presenters, recap; facade | 50 |
| `BossCast`, `BossStatus` | RefCounted | wire records | 90 |
| `BossStage` | every peer | topic 5, sync request, fields, presenter factory | 220 |
| `CastPresenter` + one per ability | every peer | draw and sound from cast + clock | 80-200 |
| `ForceField`, `ForceFields` (`shared/network/`) | pure, registry | pull velocity by tick | 60+70 |
| `AnchorFinder` (`levels/`), `AddCaller` (`modes/waves/`) | pure | grid clearance / cadence, caps | 80/100 |
| `ScreenEffects` (`ui/`) | local | receiver, immunity, settings | 180 |

`test_no_window_dependence.gd` bans `get_viewport` in gameplay folders, so screen overlays go in `ui/`; world drawings stay in `enemies/boss/`. The presenter factory maps ability id to a scene path in data, or BossStage would break fan-out at 11 abilities.

### A.2 Chaser hooks (no new tokens; about +14 lines)
```gdscript
## Host, set by the spawner before _ready. Empty = plain enemy.
var host_step := Callable()         # func(delta: float) -> bool; true = handled this tick
var damage_factor_extra: float = 1.0
var act_override: int = -1          # phase_index() returns this when >= 0
var anchored: bool = false          # no knockback, crowd, shove or displacement
var credits_kill: bool = true       # false: enemy_killed carries killer 0
func displace(by: Vector2) -> void: # pets call this; no-op while anchored
```
`HealthComponent` and `HitboxComponent` (shared, both review):
```gdscript
var filter := Callable()  # func(scaled: int, source_id: int, origin: int) -> int (host)
func hit(damage, source_id, push, damage_type, incoming, origin: int = HitOrigin.GUN) -> bool
```
Origins: GUN, BLAST, PET, PROC, ENEMY; 17 call sites (`grep "\.hit("`). Shield pool: do **not** reuse `HealthComponent.shield`: a full absorb emits `damaged(0)`, which fires ON_HIT procs and Healer's `maxi(...,1)` shield gain (`healer_powers.gd:132`). Route through the filter and emit `boss_shield_hit`. Rotating plates can reuse `HitboxComponent.guard`, but pet hits pass `incoming = ZERO` and are never blocked: treat PET origin as hitting the plate.

### A.3 State machine
```
SPAWN (1.5 s, no damage) -> INTRO -> ACT n
ACT n:  GAP -> WARN -> ACTIVE -> RECOVER / VULNERABLE -> GAP ...
HP gate: clamp; if act < 6 s or a runner is ACTIVE: gate_pending
gate_pending and idle -> TRANSITION (1.5 s) -> add wave -> ACT n+1
DEATH | RESTART | NO LIVING PLAYERS -> cancel runner, end fields, clear zones
```
Never interrupting an active runner at a gate removes the half-cast cases. Exception: Runaway Heart drives HP itself.
```gdscript
class_name ActMachine extends RefCounted
func configure(kit: BossKit, seed_value: int, max_health: int) -> void
func tick(now: int, health: int, living: int, busy: bool) -> Event
func clamp_damage(health: int, wanted: int) -> int
func next_ability(now: int, ctx: BossContext) -> AbilitySlot
func vulnerable_factor(now: int) -> float

class_name AbilityRunner extends RefCounted
func begin(ctx: BossContext, cast: BossCast) -> void
func step(ctx: BossContext, now: int) -> bool      # true = finished
func cancel(ctx: BossContext, reason: int) -> void
```
**RNG:** `hash([wave_seed, "boss"])` with its own generator. Never consume `WaveSpawner._rng`: spawn points would shift. The match seed itself is `randi()` (`wave_planner.gd:16`), so rehearsals need `--seed`.
**Adds:** `EventBus.adds_called(boss, into, count, points)`, spawned by `WaveSpawner`. Today `enemy_split` ignores `max_alive` (`wave_spawner.gd:170`); `AddCaller` must check the level count.

## B. Netcode

### B.1 Transport
Topic **5** (1-4 are used), reliable events. Casts as locked; persistent facts go in an on-change STATUS event, not snapshots.

| Message | When | Payload bytes [U] |
|---|---|---|
| CAST: net id, cast id, ability, start tick, seed, centre, params, format | warning start | 26-32 |
| CAST_END: cast id, end tick, reason | early stop only | 8 |
| STATUS: act, shield, flags, dish, vulnerable-until, enrage | on change, max 10/s | 20-40 |
| VERDICT / HURT | per victim / victim only | 8 / 12 |
| SHADES: 4 polylines at 10 Hz | Late Self only | 160 B/s |
| SYNC request | client `BossStage._ready` | 1 |

All reliable, channel 2, well under 1 KB/s per peer. The real cost is adds: 12 B per enemy per tick = 720 B/s each, about 23 KB/s for 32, which must fit **inside** today's 40 cap. Scenario F's budget is 64,000 B/s and 10 ms p95 (`stress.gd:28`). Never 40 + 32.
**Protocol:** `tools/protocol_id.py` auto-hashes files with the wire marker. Formula changes in `ForceField` or a kit `.tres` are **not** hashed; `require_matching_build = true` covers normal play. Put a format byte in CAST and bump it with the maths.
**Rate limits:** only SYNC is a client request; 8/s is ample and the host ignores repeats inside 1 s.

### B.2 Joiners, rejoin, loss, clock
- Spawn messages and our channel 2 have no mutual ordering, so an event can arrive before the level exists. So **pull, not push**: the client asks when its BossStage is ready; the host answers STATUS + live CASTs.
- Late joiners spectate until the break (`wave_mode.gd:185`). At wave 25 **there is no break**: one disconnect means watching for the rest. Rejoin (#46) is open (decision 6).
- The 2 s warning absorbs about 1.5 s of retransmission. A CAST arriving past its start is drawn at its true progress and plays only the newest beat. One lost packet delays every topic on the channel; accept.
- The client clock may snap over 10 ticks. Presenters compute progress from `server_tick_now()` every frame and fire sounds on tick crossings, one per frame at most.

### B.3 Pull and prediction, walked through
`PlayerPrediction._reconcile` restores the host state, then replays each unconfirmed command with `simulate(command, true)`. Each command keeps its own `client_tick` (f64 both ways), so host and owner evaluate the same field at the same stamp.
```gdscript
# player.gd:154 (no class named, fan-out unchanged)
velocity = move_velocity + _net_sync.knockback.velocity
velocity += NetworkManager.force_fields.velocity_at(position, command.client_tick, stats.move_speed)
```
1. **No new PlayerNetState field.** Pull is a pure function of position, stamp and announced field. Never put it in `knockback.velocity`: friction and bounce would act on it.
2. The registry keeps fields **1 s after they end**, or replay of older commands loses the pull.
3. **Trust:** `sanitized()` only checks `client_tick` is finite, so a client could stamp outside the window and be immune. The host clamps it to `[now - max_rewind (15 ticks), now]` before `simulate`, as `PlayerTimeline.record` does. Honest players beyond 250 ms mispredict a little.
4. **Announcement late:** the owner predicted without the field; the next reconcile replays with it. Error eases out, or snaps above 120 px.
5. **Early snap-shut** (rescue, first victim, boss death): the host cannot announce the past. `end = now + 0.30 s`; everyone keeps the field until that stamp; devour judging stops at once. Worst error about 0-30 px, eased.
6. **Stalled client:** no commands means no `simulate`, so no pull (immunity); `max_pending` 16 drops the backlog. Accept and log in v1.
7. **Host player and bots** stamp `clock.tick`, same path. The dead return at `player.gd:147`, so bodies never move. Seraphim revives **in place**, inside 70 px: needs `relocate()` and 2 s devour immunity. `respawn()` resets health, so the spit-out also needs `relocate()` (bumps `teleport_count`, snaps to walkable ground).
8. **Walls:** `move_and_slide` handles them; `bounce_off_collisions` touches only knockback. Drop "no line of sight halves the pull": a raycast per replayed command for a rule nobody can see.
9. **Enemy knockback:** during a field the host strips the inward part of impulses in `KnockbackComponent.apply` (a `Callable`). Host-only and already replicated, so it stays deterministic.
10. **Contact:** host only, two consecutive commands at `d <= 70`, stamp inside the window; catch-up commands cannot skip it.
11. **Speed fix (finding 2):** `pull *= 1 + 0.5 * max(move_speed / 220 - 1, 0)`; both sides already predict `move_speed`. Draw each player their **own** PNR. Not a slow. Balance agent to confirm.
12. **Never `Engine.time_scale`** for hitstop: ticks drive the netcode. Freeze drawing only. Zoom creep must be a factor inside `player_camera.gd`, which rewrites `zoom` every frame.

### B.4 Other abilities
| Ability | Netcode note |
|---|---|
| Strike | Remote humans sampled at `timeline.history.sample(T)`; verdict waits for `newest >= T`, at most `max_rewind`. Trunk bolt at T everywhere; own fork predicted, others' up to 0.25 s later (draw a crackle first). Boss dead before verdict = void. `EVENT_HURT` accepts two sources only (`projectile_system.gd:80`) and that file is full, so topic 5 HURT emits `local_player_hurt` |
| Shield | Shield share in STATUS at 10 Hz; own hits predicted as cosmetic blue sparks |
| The Click | Host sees reloads only by `reload_left` transitions after `simulate`; slot switching (#224) cancels reloads and could dodge the bait: count a cancelled reload as a reload |
| Blackout | Muzzle light from `shot_shown`, already on every peer; overlay is client-side, so a modified client sees through. Accepted |
| Hold Your Fire | Tally from `enemy_damaged` + origin; return bolts use `shots_scheduled` unchanged |
| Late Self | Clients lack others' true 3.5 s history. Host sends the polyline (3.5 s of slack) and judges it on victim timelines: everyone sees what is judged |
| Shell Game | Seed on the wire reveals the dome to a modified client; accepted, write it in `docs/NETCODE.md`. Park: leave `Groups.ENEMIES` too, because pets scan it directly |
| Supper | Eaten enemy freed without `died` |
| Heart | Separate enemy; host moves its damage to the boss; gate still clamps |
| Live Wire | Pairs + start tick in CAST; band judged on host positions, drawn 20 px tighter |

**HP on the wire:** send `ceil(health / unit)`, `unit = ceil(max / 65535)`: zero bytes. Needs the same max on clients, so HP scale becomes a **spawn-synced value** on `chaser.tscn`, fixed at spawn. **Status bits** all 3 used: Vulnerable and friends go in STATUS.

### B.5 EventBus
New, typed `RefCounted`: `boss_cast_started`, `boss_cast_ended`, `boss_status_changed`, `adds_called`, `screen_effect_requested`, `boss_shield_hit`. Each must be **emitted and connected in the same PR** (`test_project_consistency.gd:43`).

## C. Interactions

| System | Problem in code | Rule |
|---|---|---|
| Warden pet | Seraphim once per wave per player; siphon on 0 damage | saves from devour once, relocates; shield hits give no siphon |
| Arcanist | displaces; Rift deals 25% of a dead hexed enemy's max HP (`wizard_powers.gd:98`); Tempest 4% boss max HP (`wizard.tres:73`) ignores HP scaling | `displace()`; bosses excluded from Rift; all percent damage obeys the gate and has a per-hit cap |
| Vanguard | cover auto-fires at the nearest enemy; airstrike counts kills | PET origin: 50% to shield, uncounted in Hold Your Fire; lanes drawn under danger zones |
| Banker | mark hexes; barrage pays `bounty x (jackpot - 1)` | called adds use bounty-0 data files |
| Leviathan | stacks, supernova kills; execute already excludes bosses | adds past 12 set `credits_kill = false` |
| Path | crit, vs_boss, close damage; ON_KILL credits; `dodge_bonus` is read only by the strain sim (`player_power.gd:92`), never by the game, so strain over-rates it | damage-taken cap x2.0 for Vulnerable and hex (+35%); devour ignores dodge |
| Healer mend | `_dealt` against `planned_health` (data HP) | count scaled boss HP |
| Upgrades | max health blunts Strike; magazine and reload change The Click | intended; silence rule covers no-reload builds |
| Weapons | rockets ignore walls; shotgun pellets hit domes | BLAST excluded by domes and heart |
| Downed | `living == 0` is DEFEAT at once, before wave-done (`wave_flow.gd:62`) | solo mercy runs **before** damage; trade-kill with the last player = defeat (keep) |
| Revive | bodies spat 240 px | never into a wall or zone |
| Early call | off above wave 5 (`default_match.tres`) | guard test: never past a boss wave |
| Shop/Path | breaks only; the pets and shop windows still open mid-fight | zones must not be hidden; close on cast in v2 |
| Spectate | camera follows a teammate | screen effects only on your own living player |
| Damage numbers | `HitFeedback` watches health; shield hits show none | blue numbers from `boss_shield_hit` |
| Boss bar | first boss only (`boss_bar.gd:16`) | list of bars; hearts share one |
| Kill credit | last hit takes 310-1560 | shared equally among standing players |
| Splitters | children keep the wave open | never a course or called add |
| `ends_wave_on_death` | frees adds with no burst | keep at 25; w10's adds die over 1 s, killer 0 |
| Host leaves | no migration exists | session ends; say so |
| Pause | none in code | no pause |

**Modifiers on boss waves** (w10 one, w20 two, w25 **three** of five): Tough x1.4 turns 240 s into 336 s; Fast x1.45 and Frenzied x1.2 break chase tuning; Armored cuts Kinetic; Regenerating is 0.15%/s with heal_received 0.1. Default: full strength on adds; on the boss HP at most x1.15, speed at most x1.15, Armored as 0.85x, Regenerating off. Forecast says so. The composer also fills the rest of the wave around the boss, doubling clutter: boss waves need a filler cap.

## D. Bots
Bots chase bullets only (`BotSensors.gather_threats`); `BotController` has 34 lines left. New pure `bots/bot_hazards.gd`, one call. `_rng.randomize()` (`bot_controller.gd:54`) needs an injectable seed for tests.

| Order | Pure rule | Abilities |
|---|---|---|
| LEAVE(zone) | shortest exit, weighted by time left; navmesh when a wall blocks | Strike, forms, bursts, shades |
| STAY_OUT(point, r) | radial out from the warning; revive only if it finishes in time | Pull |
| FOCUS(id) | overrides `choose_target` | Shield, heart, dish, dome |
| HOLD_FIRE | no FIRE, keep aim | Hold Your Fire, Click, Blackout |
| BAIT | highest-HP bot near a wall reloads | Click |
| KEEP_BAND | hold 300 px | Live Wire |

Priority: STAY_OUT, LEAVE, revive, HOLD_FIRE, FOCUS, fight. Skill: reaction 0.2-0.6 s, 5/15/30% misses.
**1 human + 3 bots:** unknown [U]. Gate: 10 headless runs per boss (normal bots, scripted human): reach act 3 in 7/10, win 3/10 (w10) and 1/10 (w20, w25). Bots must be able to lose.
Tests: `test_bot_hazards` (nearest exit, never into a second zone, still when outside), `test_bot_orders` (priority, expiry, revive timing).

## E. Edge cases

| # | Case | Resolution |
|---|---|---|
| 1 | Map too small for m | m capped by clearance; Pit about 1.0 |
| 2 | Pit's centre pillar | 20 px grid scan, not markers |
| 3 | No reachable anchor | skip the ability, log |
| 4 | Walking to anchor > 4 s | drop cast, next ability; no teleport |
| 5 | Navmesh not ready | stay in GAP |
| 6 | Boss in a wall | snap to nearest large-nav point in GAP only |
| 7 | Spawns on a player | 1.5 s grace; farthest spawn point |
| 8 | Two bosses | one "major" token per level |
| 9 | AFK player | dies to Pull, never blocks the wave |
| 10 | Disconnect while devoured | body leaves; mouth unaffected |
| 11 | Join mid-fight | spectate, SYNC, HP not rescaled |
| 12 | All downed mid-cast | DEFEAT, cancel, clear effects |
| 13 | Boss dies mid-Strike | ring shatters, verdict void |
| 14 | Boss dies mid-Pull | field ends +0.30 s, no devour |
| 15 | Killed by source 0 | rewards still paid |
| 16 | Gate and shield break same tick | gate after RECOVER |
| 17 | Huge hit over a gate | clamped, bar flashes "locked" |
| 18 | DPS very high | 6 s floor per act; refit HP |
| 19 | DPS very low | enrage, shield x2 at 40 s, decision 7 |
| 20 | Shield never broken | forced break at 60 s |
| 21 | Cap full of filler | reserve 12 slots; filler queue waits |
| 22 | Restart mid-fight | BossStage clears on LOBBY |
| 23 | Save/resume | none exists |
| 24 | Menu open | commands keep flowing; warnings play |
| 25 | Alt-tab | clock-based catch-up draw |
| 26 | 60 vs 144 Hz | time from ticks only |
| 27 | 960x540, 768x432 canvas | add bar and recap to `test_ui_layout.gd` |
| 28 | 21:9 and 4:3 | edge arcs from the FairView box |
| 29 | Colour-blind | shape + motion + sound |
| 30 | Pet colours clash: ARC/RUNE blue vs Strike, HEX violet vs Pull | thin or recolour; pets under zones |
| 31 | Photosensitive | under 3 flashes/s, reduce-flash |
| 32 | Controller/Deck | no joypad bindings in `project.godot`; not v1 |
| 33 | Deaf | captions, beat pips |
| 34 | Localisation | no `tr()` yet; all text in one file |
| 35 | Effects stack | cap total, immunity table |
| 36 | Wave cleared with add queue waiting | AddCaller stops on death |
| 37 | Spat body in wall | walkable snap, `teleport_count` |
| 38 | Dedicated server | no presenters or sound needed |
| 39 | Player leaves mid-pair (wire, shade) | drop the pair; never judge null |
| 40 | Boss idle 60 s with no damage | watchdog: force GAP, log |

## F. Learning UX and product

| Item | When | Detail |
|---|---|---|
| **Boss Rehearsal** | v1 | a `MatchSettings` with one boss wave and stipend credits/Cores; `MODES` in `main_menu.gd` is a list of paths, so cheap. Starting Cores do not exist as a setting yet |
| Retry from boss | v1.5 | snapshot host economy at wave start; twice per run, costs credits |
| **Death recap** | v1 | cause id in HURT: "Pull. Walk away during the inhale." One verb |
| **First-time tip** | v1 | local flag, caption, no freeze |
| **Forecast hint** | v1 | "It hears reloads" beside the existing boss warning |
| **Boss bar** | v1 | act pips, gate ticks, shield bar, cast bar, Vulnerable timer, dish, adds left |
| **Edge warnings, captions** | v1 | above Blackout |
| Intro skip | v1 | 3 s first time, 1 s after a wipe (host counts attempts) |
| Best times, wipes | v1 | `user://` via `GameSettings` |
| Win screen | v1 | time, devours, "fed the mouth" awards |
| Journal, cosmetics, achievements, difficulty select | v2 | no unlock system exists; lobby is M6 |
| Loot | v1 | existing bounty and Cores, shared |
| Replay value | v2 | mutations |
| Licences | v1 | source, author and licence per sound folder, as the README files do today; no imported music without one |

Draw order: world, pets, Blackout, danger zones, reticle and tags, HUD, menus. Blackout must be a world-space high-z item: a CanvasLayer would cover telegraphs.
Audio: `default_bus_layout.tres` should load by its default path with no `project.godot` edit [U]; add `SoundCue.bus` and loop handles.

## G. Testing

**GUT (pure), file: asserts**
- `test_act_machine`: latch after healing, gate clamp, 6 s floor, gate pending while busy, Vulnerable 100/60/40, enrage 10% per 20 s cap 40, reset with nobody alive.
- `test_ability_bag`: same seed same order, no repeats. `test_damage_gate`: exact gate HP, overkill dropped, pet 50%, x2 cap.
- `test_force_field`: ideas 5.3 table within 1 px/s; PNR 113 and 171; zero outside window and radius; speed scaling.
- `test_force_replay`: 240 commands, replay from any point within 1e-4; late CAST, late end and clamped stamps converge.
- `test_victim_judge`: waits for the stamp, deadline, void on death, host and bots immediate.
- `test_anchor_finder`: every map has an anchor; Pit m <= 1.0.
- `test_boss_kit_data`: dodge budget per zone, over 285 px needs an edge arc, death style only on Pull, `add_stats` present; `test_bosses.gd` keeps covering phase bosses.
- `test_boss_codec`, `test_garbage_input` (SYNC, casts), `test_net_state_fields` (HP unit), `test_screen_effects`, `test_adds_rewards`, `test_boss_text`, bot tests (D).

**Smoke:** **C** gains a kit boss beside `combo_boss` (its `phase_index` check stays). New **J**, alone in the timing group, 160 ms RTT, 20 ms jitter, 5% loss: scripted leave at warning + 0.6 s survives Strike and Pull 20/20; AFK dies; Pull prediction error p95 < 8 px with no snaps; early snap-shut < 40 px; a late joiner gets STATUS. **F**: boss + 39 enemies within 10 ms and 64 KB/s. **S**: boss loop, no node growth. Scope: `enemies/boss/` and `shared/network/` run C, F, J; `test_check_scope.gd` needs J listed. CI timeout is 25 min: measure. **Run smoke from one session only** (known clash).
**Visual:** frame cost of 8 presenters + darkness on an integrated GPU, by hand; target under 1 ms [U].
**Iteration:** `--match` exists; add `--boss=<id> --act=<n> --seed=<n> --god` to `LaunchArgs.Options`, host and debug builds only. F3 page: act, zones, fields, verdict lag.
**Balance hooks:** `add_stats` feeds `wave_report.ps1` and `balance_graphs.ps1`.
**Playtest (2 humans, 45 min):** rehearsals w10 x3, w20 x3, w25 x2, then a full run with F3 logs. Form: what killed you (right answer Y/N); unfair death (name, time); edge visible; any jump; fear 1-5; fun 1-5; boring seconds; loudest moment; retry at once?; one cut.

## H. Docs, skills, data
Same PR as the code (`test_guides.gd` fails on dead backticks): `docs/ARCHITECTURE.md`, `docs/NETCODE.md` (topic 5, fields, HP unit; its 91-byte owner figure is stale: #224 says 106 to 116), `docs/ROADMAP.md`, guides of modes, bots, ui, pets, player and shared/network; new guide and `add-boss-ability` + `add-screen-effect` skills; `add-enemy` boss section. Every PR: one changelog fragment, `check.ps1 -Fast -Fix`, commit `protocol_id.gd` and `.uid` files, then `-Changed`; player/netcode PRs `-Smoke` + `full-checks`. `wave_report` before/after in balance PRs. No PR template exists: add one (Closes #N, files, checks and results, not tested, clip, wire change Y/N, How it works, both-review Y/N).

## I. Delivery plan
S <= 0.5 day, M 1-2, L 3-4 [U]. **B** = both Alex and Yusuf (shared, core); others one reviewer. **P** = parallel. Each PR closes its own new issue.

| # | Title | Files (new in `enemies/boss/` unless said) | Acceptance / tests | Size, risk | Needs |
|---|---|---|---|---|---|
| 0 | Land strain work | progression/*, tools; **restore `project.godot`** (its diff only drops two viewport lines) | 781 GUT, `-Changed` | S low | - |
| 1 | Audio buses + settings (part of #49) | game_settings, sound_*, ui | saved, layout test | M med, B, P | - |
| 2 | Boss payout + displacement fixes | wave_economy, wizard_powers, chaser | source-0 kill pays; anchored never moves | S low, P | - |
| 3 | Hit origin, damage filter | hitbox, health, callers | origin table, old tests | M med, B | - |
| 4 | Boss HP unit, synced scale, shared bounty | enemy_net_state, chaser.tscn, spawner | 150k HP round trip | M med, B | 2, 3 |
| 5 | ActMachine, bag, gate, kit (pure) | pure classes | pure tests | M low, P | 3 |
| 6 | Director, Stage, topic 5, SYNC, flags | level, spawner, event_bus, launch_args | late join, J stub | L med, B | 4, 5 |
| 7 | Strike | runner, presenter, judge | J 20/20 | L med | 6 |
| 8 | Bot hazards | bots | D tests | M low, P | 6 |
| 9 | Shield + AddCaller | runner, presenter, spawner | deadlock, rewards | L med, P | 6 |
| 10 | **Slice:** w10 with Strike + Shield, bar, zones, recap | data, ui | **Gate 1** | M high | 7-9 |
| 11 | Predicted ForceFields | player, knockback, network | replay tests, J error | L **high**, B | 6, #224 |
| 12 | Pull: devour, spit, mercy, rescue | runner, player relocate | all-down, Seraphim, solo | L high, B | 11 |
| 13 | ScreenEffects | ui, camera | immunity, caps | M med, P | 1 |
| 14 | Click, Hold Your Fire, rotating Shield | runners | hit tests | L med, P | 9 |
| 15 | Blackout | ui, runner | layer test, 15% floor | M med, P | 13 |
| 16 | Listener data | data | **Gate 2** | M high | 12, 14, 15 |
| 17 | Foster: Supper, Heart | runners, data | dish tests | L med, P | 10 |
| 18 | Late Self | runner | recorder tests | M med, P | 10 |
| 19 | Shell Game, Halo, Encore | runners | seed equality | L med, P | 10 |
| 20 | Understudy data | data | **Gate 3** | L high | 12, 17-19 |
| 21 | Rehearsal menu, best times | ui, modes | layout | M low, P | 10 |
| 22 | Live Wire (first cut) | runner | band tests | L med | 20 |
| 23 | Modifier policy, filler cap, strain refit | waves data | reports | M med | 10; again at 20 |
| 24 | Full balance, soak, docs sweep | data, docs | **Gate 4** | M med | all |

PR #224 touches `player.gd`, `input_command.gd`, `player_net_state.gd`, `protocol_id.gd`: merge it before 11. #222/#223 add a shop change and a grenade (another hit origin). Overlaps: #138 pet balance, #118 playtest, #43 performance, #46 rejoin.

**Gates** (2 humans, 3 attempts, form):
- **1:** Strike "fair" 4/5; nobody "was outside". Kill: after two reworks, widen the judged inset and cut forks.
- **2:** J clean on Pull. Kill: p95 error over 12 px after two weeks: ship Pull as a one-shot death ring with no continuous drag.
- **3:** average duo wipes 2-4 times in rehearsal, then wins.
- **4:** full run; strain 25 = +20 +/- 3; soak passes.

**Rollback:** old boss files stay; each boss is one entry in `default_waves.tres`; revert that line. Delete old ones after Gate 4.
**Effort [U]:** 30-45 developer-days for two with agents, without custom art or sound; Gate 1 in 10-14. PRs 11-12 have x2 uncertainty.
**Cut order:** Live Wire, multi-heart, 4th dome, rare dishes, Encore, Hollow Shield, Blackout, best times. Never: latched acts, Strike, Shield, Pull, Click, Late Self, Rehearsal, recap.

## J. Risks and decisions

| # | Risk | L/I | Early signal | Mitigation |
|---|---|---|---|---|
| 1 | Speed builds ignore Pull | H/H | no devours | half-scaled pull |
| 2 | Strain untuned | H/H | fights < 60% length | refit (23) first |
| 3 | Repeat-run frustration | H/H | quits after wipe | Rehearsal |
| 4 | Scope, 11 abilities | H/H | Gate 2 slip | cut list |
| 5 | Pull rubber-bands | M/H | J snaps | B.3, kill rule |
| 6 | Pets trivialise | M/H | > 40% of damage | origin, caps |
| 7 | Clutter | H/M | "couldn't see" | layers, filler cap |
| 8 | Stuck boss | M/H | watchdog logs | E.40 |
| 9 | Drop-out at w25 | M/H | reports | decision 6 |
| 10 | Bots throw | M/M | win rate | D gate |
| 11 | Lint splits late | M/M | fan-out 15 | sidecars |
| 12 | Audio late | M/M | PR 1 slips | shapes carry meaning |
| 13 | #224 conflicts | M/L | protocol_id | merge first |
| 14 | CI too slow | M/M | > 25 min | scope J |
| 15 | Photosensitivity | L/H | review | option before Gate 1 |

**Decisions (default first)**
1. Pull vs speed: *half-scaled* / as is / cap.
2. Modifiers on the boss: *capped (C)* / none / full.
3. Retry: *Rehearsal v1, paid retry v1.5* / none.
4. Seraphim vs devour: *once, relocates* / never.
5. Boss bounty: *shared* / last hit.
6. Dropped at w25: *rejoin as revivable (needs #46)* / spectate.
7. Over 8 minutes: *boss loses 1%/s* / endless.
8. Maps: *Test Arena tuned (the only one the menu offers), Pit and Outpost pass tests with m capped* / arena only.
