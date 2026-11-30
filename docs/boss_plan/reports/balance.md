> Written BEFORE the final decisions. Where this differs from `docs/boss_plan/PLAN.md` or `docs/boss_plan/DECISIONS.md`, those win. All measurements predate the stronger-mobs change.

# Boss balance: baseline, scoring, numbers, strain, anti-cheese

**What was really run** (copy in `scratchpad\sim`, real repo untouched): `wave_report`, `balance_graphs`, a probe I added (`sim\tools\boss_probe.gd`: real `ProgressionRun` loadouts for 35+ teams, seeds 1-3, plus damage on *one* target), two trial sets of boss `.tres`, two curve refits, GUT on `tests/enemies` + `tests/modes/waves`, and a seeded Monte Carlo (`sim_boss.py`, knobs in `boss_knobs.json`, 400 fights per cell). Godot numbers are the model's own; **fight win rates are estimates nobody has playtested.** In every fight number the Path's `dodge_bonus` is off (it has no effect in the game).

**Four findings that change the plan**
1. Today's bosses die in **10 / 13 / 6 s** of focused fire (average duo).
2. With only the locked 45/60/75 damage, an average duo beats the new w25 boss **84%** of the time on sight. Players reach 200-260 HP, half damage taken, and regen. Strike needs a %-of-max-health floor.
3. Focus damage grows about **n/2**, not (n/2)^0.7: `player_scale` would let 8 players finish about 40% too soon. Bosses need their own HP scale.
4. Builds differ **58x** in boss damage at w25 (291 to 16,995). No HP number fits both ends; the act machine has to.

## 1. Baseline

Strain, current data, mean of seeds 1-3. Target: -16.4, -16.2, -16.0, -10.7, -7.6, -3.8, +12.8, +20.0.

| Team | w9 | w10 | w11 | w19 | w20 | w21 | w24 | w25 |
|---|---|---|---|---|---|---|---|---|
| Novice 1 | -17 | -2 | -27 | -28 | 36 | -29 | -54 | -74 |
| Novice 2 | -10 | -4 | -23 | -23 | 20 | -30 | -39 | -53 |
| Novice 3 | -14 | -6 | -32 | -29 | 6 | -46 | -41 | -63 |
| Novice 4 | -19 | -9 | -36 | -30 | -4 | -54 | -54 | -78 |
| Novice 8 | -39 | -18 | -62 | -46 | -17 | -79 | -123 | -99 |
| Average 1 | -31 | -32 | -46 | -91 | -119 | -114 | -163 | -273 |
| **Average 2** | -36 | -43 | -66 | -97 | -139 | -199 | -288 | **-422** |
| Average 3 | -44 | -50 | -79 | -115 | -170 | -200 | -302 | -435 |
| Average 4 | -55 | -61 | -95 | -152 | -212 | -253 | -402 | -577 |
| Average 8 | -102 | -100 | -152 | -242 | -324 | -452 | -742 | -810 |
| Expert 1 | -39 | -53 | -59 | -146 | -251 | -190 | -263 | -511 |
| Expert 2 | -45 | -67 | -88 | -161 | -233 | -311 | -431 | -631 |
| Expert 3 | -55 | -84 | -103 | -186 | -282 | -353 | -603 | -815 |
| Expert 4 | -74 | -100 | -134 | -250 | -353 | -430 | -703 | -933 |
| Expert 8 | -138 | -156 | -204 | -375 | -510 | -737 | -1203 | -1313 |
| Mixed squad 4 | -65 | -97 | -110 | -321 | -445 | -464 | -448 | -564 |

Other mixed sizes are in the JSON or `probe_base.json`. Wave difficulty v team score (x10), average duo: 30/79, 39/84, 34/113, 76/203, 90/209, 89/312, 117/456, 133/463. Novice duo team score at w10/20/25: 49/112/209; expert 103/284/629; average four 129/354/793 against waves of 63/148/218. Removing `dodge_bonus` moves nothing before w24; novice duo w25 goes -53 to -58, average duo stays -422.

**Damage per second on one boss** (100% shooting, boss-sized accuracy, pets, Path, hex; type factor 1):

| Team | w10 | w20 | w25 | Today's boss dies in (s), w10/20/25 |
|---|---|---|---|---|
| Novice 1 / 2 / 4 / 8 | 124 / 217 / 434 / 868 | 313 / 513 / 1080 / 2133 | 829 / 1128 / 1910 / 3679 | duo 18 / 37 / 20 |
| Average 1 / 2 / 3 | 193 / 312 / 426 | 765 / 1268 / 1767 | 1273 / 3075 / 3630 | duo **10 / 13 / 6** |
| Average 4 / 6 / 8 | 643 / 949 / 1287 | 2605 / 3876 / 5261 | 6274 / 9480 / 12848 | eight 2.5 / 3.0 / 1.4 |
| Expert 1 / 2 / 4 / 8 | 219 / 363 / 750 / 1502 | 903 / 1486 / 3259 / 6545 | 1688 / 3456 / 7543 / 15340 | duo 8 / 10 / 5 |
| Mixed 2 / 4 | 303 / 623 | 1131 / 3354 | 2571 / 4845 | squad 5 / 4 / 3 |

Those times include each seed's wave modifiers, which alone swing a boss's health about 2x: one reason to limit modifiers on the boss. Planned duos at w25: Warden 291, Arcanist 2278 **plus 2.05% of boss health per second** (Tempest), Vanguard 7484, Banker 6189, Leviathan 16,995. The probe assumes focused, in-range fire; the paper buyers are greedy, so real players will differ. The trio's w25 number is low because its third paper player has a weak Arcanist.

## 2. How today's score misreads these bosses, and the extension

Putting the new health into `.tres` with no other change reads **difficulty 712 and strain +729** at w25 (seeds 1-2), and leaves the wave with **one enemy** (the boss alone overshoots its target, so the composer adds nothing). Causes:

| Gap | Effect |
|---|---|
| One attack per phase | Strike, Pull, Click and the rest are invisible |
| Toughness assumes a 60 s clear | a planned 210 s fight counts as "3.5 times too much health" |
| H compares with crowd damage (blast x2.5, pierce, arcs) | v single target: crowd/focus = 0.57 / 0.81 / 1.13 at w10/20/25 |
| No uptime loss, no shield, no Vulnerable | measured boss uptime is only about 0.35 |
| M and R measured over 60 s, flat damage | a 210 s fight exposes 3.5x; a %-of-max hit ignores health and half of armour |
| Instant death | no axis |
| Boss health unscaled by players, modifiers at full strength | composer and forecast wrong for 4+ |

**Recommendation: no new axis.** The forecast sends one byte per axis, so a Control/Peril axis costs a protocol bump, a forecast column and a refit of every wave, for numbers that only three waves use. Use pace-adjusted stats in the five axes and one new *team-side* number:

- `EnemyStats.of()` for a kit boss, constants in `BossKit`, never players: target length `L` (88/140/210 s), uptime `u = 0.35`, nominal 2 players with 100 HP.
- **H** `= HP x scale(n) x 60 / (L x u x taken)`. Worked: 236,000 x 60 / (210 x 0.35) = 193,000, score `10 x (193000/9800)^0.7` = 80.6; filler 12 adds 2,500 raw, total 81.2. Shield health does not count: it buys time, which shows in M and P.
- **M** `+= n/2 x L/60 x Sum(damage x nominal hits per second) / 0.02`; **R** the same over 0.18. Nominal unarmoured damage landed on a duo: 4.7 / 7.9 / 12.6 a second melee and 1.7 / 1.6 / 3.6 ranged (sim, first sight). Worked w25: 12.6 x 3.5 / 0.02 = 2,205 raw, plus filler = 2,285, score 23.6.
- **P** `+= min(32, 8+3n) x 1.6 x 0.5` (swarm up half the time); **S** `+= called health per second`; gates count as their add wave once.
- Team side: `PlayerPower.focus_dps` (the probe's formula is the template) replaces `dps` in `ToughnessAxis.handled` on boss waves only.

| Ability | Axis and raw per cast (nominal, w10/20/25) |
|---|---|
| Strike | M: damage x 2 players x 0.35 hit; one per 9 s |
| Shield | P: `8+3n` swarmers for 8-10 s; S: their health; no H |
| Pull | M: 100 HP x 0.18 x m-factor (0.6/1.0/1.35), minus half if interruptible |
| Click | M: damage x 0.45 x dashes (1/2/3); H uptime 0.75 taken |
| Blackout | M: bite x 0.55 x 4; R nothing |
| Hold Your Fire | R: bolts x 0.40 x 5 for each shooter |
| Shell Game | M: 35 x 0.5; P: 8 + 6 swarmers; 7.8 s of zero damage in u |
| Supper | S 0.3%/s or +30% H for 20 s, half weight |
| Heart | M: Strike x 0.7 each 4.5 s; u 0.42 |
| Late Self | M: 35 x 0.55 x 3 |
| Live Wire | M: 22 x 0.55 x 3; P minus the 12 adds it cuts |
| Act gates, Vulnerable | min 6 s; `u` already includes +50% windows (about 12% of the fight) |

A first-sight death by devour is scored as 100 HP; it is the one axis-free risk and is under-weighted on purpose, because the wave model has no revive state. Extended reading, seeds 1-3, focus damage on the team side (offline recomputation, `offline.py`, not code in the repo): average duo **-8 / +27 / +25** against the targets -16 / -8 / +20; average eight -31 / +38 / -27; expert duo -23 / -22 / -39; novice duo +27 / +204 / +378. W10 and w25 land in the +-10 band; **w20 sits +35 above** its -8 target because the lead wants a first-try wipe there. So the curve needs a boss bonus, not the boss a nerf. `u` and the landed-damage constants came out of my own fight model, and the 12 filler bodies' raw stats are guesses, so this agreement is a consistency check, not evidence.

## 3. Final numbers

### 3.1 Health
`HP(n) = hp2 x scale(n)`, fixed at spawn; all acts split by the share. Bosses take damage x1.0 (no flat armour). Per-act duo health: Foster 4 x 2,250; Listener 13,600 / 14,960 / 13,600 / 13,600 / 12,240; Understudy 42,480 / 47,200 / 47,200 / 56,640 / 42,480.

| Players | Foster (w10) | Listener (w20) | Understudy (w25) |
|---|---|---|---|
| 1 | 5,400 | 40,800 | 89,680 |
| 2 | **9,000** | **68,000** | **236,000** |
| 3 | 12,330 | 93,160 | 283,200 |
| 4 | 18,000 | 136,000 | 483,800 |
| 5 | 22,500 | 170,000 | 590,000 |
| 6 | 27,000 | 204,000 | 696,200 |
| 7 | 31,500 | 238,000 | 814,200 |
| 8 | 36,000 | 272,000 | 920,400 |
| Shield (duo; same scale) | 2,100 (2nd: 60%) | 7,000 | 18,000 |
| Interrupt (duo) | - | 2,500 | 5,500 |
| Target seconds | 75-100 | 120-150 | 180-240 |

Scales: w10/w20 `0.6, 1, 1.37, 2, 2.5, 3, 3.5, 4`; w25 `0.38, 1, 1.2, 2.05, 2.5, 2.95, 3.45, 3.9`. They follow the paper teams' own damage, so the solo and trio rows at w25 are partly artifacts of what those teams buy; ship them and re-probe after any economy change. Derivation: `hp2 = L x D x u`; 88 x 312 x 0.35 = 9,600 and 140 x 1268 x 0.35 = 62,100 and 210 x 3075 x 0.35 = 226,000, then tuned.

**u16 and limits.** Listener and Understudy exceed 65,535 at two players. Use the blind-spot rule `unit = ceil(max/65535)` (Understudy x8 with Tough 1.15 = 1,058,460, unit 17: steps of 17 HP); never clamp. `EnemyData.max_health` is limited to 100,000 and `HealthComponent.max_health` to 10,000 by `@export_range`: widen both hints. On the boss, modifiers cap at health x1.15, speed x1.15, Armored x0.85, regeneration off; adds keep them in full. The sim includes these.

Shield numbers are 8 s of *undistracted* shooting at 85% uptime (the locked sizing). In the sim real break time is 13 s (w10), 22 s (w20, w25) because adds and rotating plates take guns away. Forced break at 60 s; the anti-deadlock x2 begins at 40 s.

### 3.2 Damage, timing, rewards

| | Foster | Listener | Understudy |
|---|---|---|---|
| Strike base | 45 | 60 | 75 |
| **Floor: share of max HP, reduced by the square root of armour** | **0.70** | **0.64** | **0.69** |
| Strike radius / warning / cooldown | 240 / 2.0 / 10 | 270 / 2.0 / 8 | 280 / 2.0 / 7 |
| Follow-up strike for 4+ players | 0.8 x, half the players, T 1.6 | same | same |
| Bite or bolt damage (every 1.6 s) | 35, floor 0.38 | 15, floor 0.28 | 15, floor 0.25 |
| Click / bolt / dark bite | - | 60 (floor x0.9) / 16 / 40 | 70 / 20 / - |
| Late Self, Wire, wrong dome | - | - | 35, 22, 35 |
| Speed (chase) | 75 | 85 | 80 |
| Vulnerable | shield 4 s, supper 3 s | shield 4, click 3.5, pull 3 | shield 4, shell 4, click 3.5, pull 3 |
| Pull (m) | none | 0.85 (act 2), 1.0 (acts 4-5) | 1.2 (act V) |
| Gap (last act) | 2.5 (2.0) | 2.5 (1.5) | 2.5 (1.5) |
| Gate add waves x add scale | 12, 12, 10 (swarmers, grunts) | 5, 8, 8, 8 | 10, 14, 6, 0 |
| Add health in sim (average) | 18 | 35 | 50 |
| Boss bounty (equal shares) / Cores | 310 / 3 | 700 to **1,000** / 3 | 1,560 / 3 |

Add scale by players `0.6, 1, 1.3, 1.6, 1.9, 2.2, 2.5, 2.8`; alive cap `min(32, 8+3n)` inside the wave cap of 40, with about 12 filler. W20 bounty rises because a 42-body wave becomes 12 bodies and the boss must replace about 400 credits. Solo: all boss damage x0.8, +0.5 s gap, 2 Click dashes, 9 s Blackout, one mercy devour at w20 only.

**Why a floor.** A 75 hit takes 14% (two-armour Path tank) to 35% of a w25 player. With the floor, the bad case is about 49-66% of max health: frightening, two kill, never one. The floor is the largest knob: removing it takes first-sight wins from 76/41/21 to 100/80/84. **This is a change to locked decision 1, so the lead must approve it.** Cheaper alternatives that failed: more regen-proof chip damage (kills novices first), more health (turtling). Foster revive returns 50% health (elsewhere 30%).

**Fight-long rules tested with these numbers:** bleed-out shortens 4 s for each time a player has gone down in this fight (20, 16, 12, minimum 8); after the team's third revive each further one takes 1.0 s longer to hold. Without these, large teams revive for ever. Both are Waves-boss only and reset after the wave.

### 3.3 Fight results (400 fights a cell; win % first sight > fifth attempt, mean winning length, mean downs)

| Average team | Foster | Listener | Understudy |
|---|---|---|---|
| 1 player | 77 > 91, 97 s, 0.2 | 40 > 78, 146 s, 0.6 | 17 > 43, 196 s, 0.8 |
| **2 players** | **76 > 92, 89 s, 1.4** | **42 > 73, 148 s, 4.4** | **21 > 62, 206 s, 5.1** |
| 3 | 82 > 96, 89 s, 2.6 | 53 > 81, 148 s, 6.5 | 20 > 64, 209 s, 8.0 |
| 4 | 76 > 95, 88 s, 3.6 | 35 > 77, 145 s, 9.6 | 10 > 51, 206 s, 10.4 |
| 6 | 76 > 97, 86 s, 5.5 | 39 > 81, 144 s, 13.4 | 19 > 64, 204 s, 13.9 |
| 8 | 75 > 97, 84 s, 7.6 | 38 > 80, 138 s, 16.5 | 16 > 57, 200 s, 17.7 |
| Target duo | 65 > 85 | 35-40 > 65 | 20-25 > 50 |

| Other teams (2 players) | Foster | Listener | Understudy |
|---|---|---|---|
| Novice | 3 > 7, 162 s | 1 > 8, 377 s | 0 > 5, 511 s |
| Expert | 98 > 100, 64 s | 94 > 99, 113 s | 88 > 98, 162 s |
| Mixed (average + novice) | 35 > 61 | 23 > 56 | 5 > 28 |
| Mixed squad of 4 | 88 > 98, 90 s | 85 > 99, 111 s | 26 > 67, 252 s |
| Expert 4 | 100 > 100, 61 s | 96 > 100, 108 s | 82 > 99, 154 s |

Learning curve for the average duo, attempts 1-8: Foster 76 82 85 91 92 94 97 94; Listener 42 47 62 72 73 82 88 86; Understudy 21 29 38 48 62 69 70 78.

**Targets that hold:** lengths for the average duo; first-sight wins at w20 (42 v 35-40, slightly soft) and w25 (21); expert 88% on w25 (well over 70); w25 rarely for novices; first sight within 12 points of duo for solo and 8, all three bosses. **Do not hold, honestly:** w10 first sight is 76, about 11 above target, and the fifth attempt 92 against 85 (learned is high by 7-12 on all three, and solo w25 learned 43 is 19 below duo and the average four 11 below). **"Novice duo beats w10 sometimes" fails**: 3 > 7%. Novices deal 217 damage, so they spend about twice the time exposed. Softening the Foster enough to give them 12 > 34% (floor 0.45, 60% revive) lifts the average duo to 97. Recommend: leave it, treat mixed 35 > 61 as "sometimes", and add the Rehearsal of `6_blindspots.md` finding 6.

Time share (average duo, first sight): Foster: shield 39%, gaps 21%, Strike 13%, Supper 13%, gates 8%, Heart 5%. Listener: Click 22%, Pull 20%, shield 17%, gaps 16%, Blackout 8%, Strike 6%. Understudy: gaps 24%, Strike 16%, Supper 14%, shield 10%, Late Self 9%, Shell 7%. What downs people: Foster Strike 69%, bite 26%; Listener Click 28%, Blackout 17%, Strike 16%, Pull 16%; Understudy Strike 45%, Late Self 16%, bite 12%. The duo is devoured 0.70 times a Listener fight on sight, 0.54 when learned, and 0.09 in the Understudy because so few teams reach act V: **first sight of m 1.2 Pull is a rare event**; consider moving one weak Pull (m 0.85) to act IV. The Pull is cut short 42% of the time by learned teams (Understudy 54%), 1% on sight. Cutting Live Wire moves the duo 21 > 62 to 24 > 60 (free to cut); Late Self 30 > 71; Click 42 > 82; Blackout 42 > 78; Supper 73 > 87.

**Sensitivity of the average duo (first > fifth):**

| Change | Foster | Listener | Understudy |
|---|---|---|---|
| Base | 77 > 91 | 42 > 72 | 22 > 63 |
| No floor (locked damage only) | 100 > 100 | 80 > 95 | 84 > 97 |
| Team damage x0.5 | 45 > 80 (172 s) | 7 > 41 (242 s) | 9 > 29 (417 s) |
| Team damage x2 | 96 > 99 | 77 > 96 | 50 > 83 |
| Team damage x5 | 96 > 99 (42 s) | 93 > 98 (68 s) | 74 > 93 (86 s) |
| Hit chances x0.75 | 87 > 98 | 64 > 94 | 44 > 82 |
| Hit chances x1.33 | 60 > 84 | 16 > 55 | 7 > 30 |

So damage and dodge assumptions each move the result by 20-40 points; only data settles them.

**The sim ignores:** geometry, walls, rooms, aiming, pathing, the actual pull field, ability order synergies, bots, latency, real bullet travel, voice coordination, Live Wire pairing skill, ability *combination* complexity beyond a fixed hit chance, sound and screen effects, and Seraphim beyond one save. Hit chances are per cast (Strike 35% on sight, 10% floor; devour 18%/3%; Click 45%/16%; novices x1.5 first and x2 floor, experts x0.5 and x0.35), learning removes 17% of the gap per attempt, and each team has a random "form" (spread 32% on hits, 18% on damage). **These assumptions were moved to make the targets reachable**: with my first guesses (Strike 26%, devour 11%, 40% of the gap learned per attempt, form 28%) an average duo won nearly always, so I raised first-sight hit chances and slowed learning (to 17%), then tuned game knobs. The match to the targets is therefore partly built in.

## 4. Strain: order and refit

**Trials run:**

| Trial (average duo strain) | w10 | w20 | w25 | Note |
|---|---|---|---|---|
| Today | -43 | -139 | -422 | |
| New HP in `.tres`, score unchanged | +4 | +184 | +729 | wave = boss only; difficulty 52/248/712 |
| New HP pace-adjusted and melee mapped, crowd damage, full modifiers | +58 | +252 | +512 | why `focus_dps` and the modifier cap are needed |
| Section 2 (offline) | -8 | +27 | +25 | recommended |
| Curve `last` 32, `power` 3.6 | 97 | -70 | 521 | boss rows use the same uncapped kit; w24 at -162 still far below +13 |
| Curve `last` 60, `power` 4.2 | 97 | -59 | 512 | w24 reaches +23 but needs **400 enemies (the `max_enemies` cap)** |

Two things the refit trials show: (a) raising the curve alone closes it slowly and unevenly, because each bigger wave also pays more bounty (w21 is -158 at `last` 32 and still -56 at 60, while novices are at +19 and +115); (b) wave 24 at `last` 60 hits the 400 enemy limit and 40 alive, so it is not playable. The team is about 6x too strong in crowd H at w25 (85.5 on the axis against a wave of 21.9).

**What strain should read:** -16 at w10, +10 at w20 (raise the curve's target; -7.6 does not fit "wipes on sight"), +20 at w25, for the average duo with the section 2 extension; expert duos -20 to -40; novices positive (they are meant to lose late).

**Order:** (1) boss machinery and data with the HP table above, tuned for *today's* power, in a branch; (2) the power pass already known to be needed (Shotgun/Path/Leviathan outliers, `dodge_bonus`), separate issue; (3) re-run the probe, set `hp2 = L x D x 0.35` for each boss, (4) only then refit `DifficultyCurve` (`first`, `last`, `power`, `boss_bonus` 0.6 -> about 1.0, `last_wave_bonus`). Do **not** refit the curve first: boss waves take a fixed 12 filler, so they stop moving with it. Keep `boss_bonus` while the score extension ships, because the composer must not add filler past 12 (an `EnemyLimit`-style boss-wave rule).

**Knobs, in order:** gap, floor %, add scale, m, `hp2`, then damage. Re-fit recipe: run `boss_probe.gd` with seeds 1-3, `an.py`, `sim_boss.py 400`, edit `boss_knobs.json`, then copy to the kit.

**Tests.** On the copy, baseline `tests/enemies` + `tests/modes/waves` pass (243). With only the new health, 4 fail: `test_every_default_wave_lands_near_its_target`, `test_default_schedule_shape` (w25 "is a crowd around its boss"), `test_the_buyer_takes_a_banker_early_but_not_on_the_last_wave`, and `test_overkill_is_not_damage`. Expect also `test_bosses.gd` (names, 2+ phases, telegraph in `attack`), `test_the_default_curve_rises_with_boss_bumps`, `test_player_scaling`, and any test of `enemy_net_state` health. Full GUT was not run.

## 5. Anti-cheese, from the real numbers

| Exploit | Number found | Fix |
|---|---|---|
| Burst skips an act | x5 average damage still takes 42/68/86 s; 8 expert Leviathans (75,000 damage/s at w25) take **79 s** | clamp at gates, 6 s minimum, finish the running cast, openers always play |
| Tempest | 4% of max HP per 15 s each: 2.05%/s with two, **8.2%/s** with eight (a 12 s kill with no gates) | cap a hit at 0.5% of *the current act's* health, or scale down; removing it entirely drops the Arcanist duo at w25 from 20% to 0% (learned) |
| **Warden turtle** | Blood Siphon 4% of damage: planned Warden duo wins **92% / 94%** of w20/w25 (553 / 630 s). The proposed 1%/s bleed after 8 min *gives* it the win; without the bleed 9% and 0% on first sight (34% and 0% learned) | **reject 1%/s as a general rule.** Use it only when the team's damage is under 25% of reference, or make it heal the fight's reward: no boss bounty. Siphon capped at 3 HP/s changed nothing: regen and armour do the work, so also end healing above 60 s past 2x target |
| Leviathan Soul-Forge | +1 per add, +15 boss; each add is +0.6% pet damage at T4, for good; a duo shield calls 4 every 2.5 s, so roughly 35 in 22 s (+21%) | only the first 12 adds a fight count, for stacks, supernova kills (25), Rally, Siphon of Cores |
| Supernova | 500 x 0.30 x (2.5 x (1 + 0.006 stacks)): 400 stacks = 1,275 per 25 kills | same 12-kill rule; fine otherwise |
| Leviathan Fork A | +100% vs bosses on lances only (one lance hits one boss) | include in power pass |
| Banker Midas | barrage 0.35 x (180 + 0.12 x credits) = 168 at 2,500 credits; but the jackpot pays 2x bounty on a boss: **3,120** from Understudy | exclude bosses and called adds from jackpot and marks |
| Bullion | up to +120% weapon damage | power pass |
| Rift Detonator | 25% of the dead hexed enemy's max HP (a 650 Tank: 162) | bosses excluded, harmless |
| Hex | +35% at 75-100% uptime (boss-first targeting) | total taken cap x2.0: Vulnerable 1.5 x 1.35 = 2.03, so it barely binds |
| Vulnerable chain | Click, Shield, Supper, Pull | 100/60/40% decay by method (modelled) |
| Seraphim | once a wave, team-wide, 40% HP and 75% shield | allow once for devour; 2 s immunity; modelled |
| Revive chains | 8 average players: 17.7 downs a w25 fight and still 57% learned | fatigue rules above |
| Healing reverts a phase | phase derives from health; `heal_received` 0.1 | latched act |
| Knockback, rune displacement | rune moves 24 px per cast; bosses take 2% knockback | `displace()` no-op while anchored; no knockback in a Pull |
| Boss credits | wave 25 filler gives none after the match ends; shared equally, pay on last hit by source 0 too | as blind-spot 8 |

**Pull speed fix: confirm.** `pull *= 1 + 0.5 x max(v/220 - 1, 0)`. PNR in px without > with: at 273 px/s 0 > 79 (m 1.0), 102 > 139 (m 1.2); at 312: 0 > 0, 0 > 121; at 339: 0 > 0, 0 > 110. So with 0.5, m 1.2 always has a point of no return, but **m 1.0 still has none above about 295 px/s** (novices and speed builds reach it at w20). That is acceptable for the teaching boss; 0.7 is the conservative coefficient if you want m 1.0 to bite. The sim treats devour chance as independent of speed.

## 6. Difficulty options, mutations, soft enrage, telemetry

- **Normal** as above. **Nightmare** overlay (opt-in, one resource): HP and shield x1.25, floor x1.15 (max 0.85), boss bite floor x1.25, add bite x1.3, gaps x0.8, +20% bounty. Simulated first > fifth: average duo 51 > 85, 17 > 48, **5 > 30**; expert duo 95 > 100, 85 > 99, 67 > 94. Lengths 113 / 168 / 252 s (average). Warnings, radii and m never change. It should read about +25 to +35 strain on w25; enable after the first win.
- **Mutations** (declared strain delta, paid from filler): Short Fuse +6, Thick Skin +5, Deep Breath +4, Long Memory +3, Twins +3, Borrowed Guest +2, Opening Night 0. **These deltas are guesses**, not simulated.
- **Soft enrage:** from `1.5 x L` (132 / 210 / 315 s): gap factor `max(0.6, 1 - 0.1 x floor((t - 1.5L)/20))`. An average duo never meets it (148 s v 210); a novice or turtle does. It adds about 25% cast density at the cap, so it is not enough on its own to end a turtle.
- **Telemetry** (host log, one line per event, seed and build included): fight start (team size, loadouts, focus-damage estimate); per act: duration, HP clamped away, uptime by player; per cast: ability, players inside at start, hit or not, damage, distance; per Pull: contacts, interrupted, speed of each victim; shield: time to break, adds alive, share of damage spent on adds; each down: cause, health before, attempt number, revive time and result; deaths per fight; result, length, longest solo stretch; enrage reached; frames below 60. Calibrate in this order: `P(hit)` per ability by attempt, then damage per second, then revive delay, then form spread. Thirty fights per boss is enough to detect a 20 point win-rate error.

## 7. Data

`balance_data.json` (15 KB): strain before (13 team lines x 25 waves) and the recomputed boss waves, curve trials, focus damage, today's time to kill, HP and shield by players, every fight cell, learning curves, time share, down causes, act seconds, sensitivity, builds and all knobs. Strain "after" exists only for waves 10/20/25: other waves are unchanged by the boss work. Raw probes: `probe_base.json`, `probe_nododge.json`, `t1_naive.json`, `t2_ext.json`, `t3_32.json`, `t3_60.json`; scripts `sim_boss.py`, `boss_knobs.json`, `extra.py`, `gen.py`, `offline.py`, `an.py`, `cmp.py`, `scan.py`.
