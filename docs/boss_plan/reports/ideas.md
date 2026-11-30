> Written BEFORE the final decisions. Where this differs from `docs/boss_plan/PLAN.md` or `docs/boss_plan/DECISIONS.md`, those win. All measurements predate the stronger-mobs change.

# Boss revamp: ideas, elimination, final kit, roster

Numbers are first guesses for the 2-player reference. R = radius in px, boss centre to player centre. Nothing here has been run in the game.

## 0. Ground rules used for every idea

**Verified in the repo**
- Player 220 px/s (shop upgrade up to +24% = 273, Path and pets on top), body R 18, hurt R 21, accel 0.12 s (costs ~0.06 s).
- Enemy touch area 36 px x body_scale: a 2.5-scale boss touches a player at about **66 px** centre to centre.
- View box 1152x648 (half 576 x 324, crop up to 12%). **A ring with R > ~285 leaves the screen vertically: it needs an edge arc + arrow.**
- Pit 1400x1000 (120 px pillar dead centre, 4 bars, 2 posts). Test Arena 2000x1200 (2 pillars 800 px apart). Outpost 2400x1500: **three rooms, 160-180 px doors, centre corridor 400 px wide.**
- Boss bolt 360 px/s, R 8, 15 damage. Swarmer 18 HP, 270 px/s, 4 damage. Charger dash + wall stun already exists. Revive: hold E 3.0 s within 70 px, bleed-out 20 s, back at 30% HP. Pets: Warden, Arcanist, Vanguard, Banker, Leviathan; Seraphim cheats death once per wave per teammate.
- Map markers (`PointsOfInterest`, `RespawnPoints`) exist: use as anchors, no per-map authoring.

**Dodge budget.** Usable walking = warning T - 0.35 reaction - 0.16 latency - 0.06 accel = **T - 0.57 s**. Leaving a ring from touching the boss needs `R <= 66 + 220 x (T - 0.57) - 40 margin`: T 1.6 -> 252, **T 2.0 -> 340**, T 2.4 -> 428. A wall detour costs ~0.3 s (66 px), so the 2.0 s standard is **R 270-300**. Latency is budgeted even though an announced shared-tick ring mostly cancels it.

**Fairness laws (all abilities)**
1. One *major* at a time; 2.5 s gap (1.5 s in last acts).
2. Every lethal telegraph = shape + motion + sound. Colour alone never carries meaning.
3. Nothing takes or inverts movement or aim. Screen effects are drawing only; telegraphs, HUD and reticle draw above them.
4. No slows on players anywhere in the boss kit.
5. **Acts latch**: damage past a threshold is clamped there; an act never reverts on healing (today's does).
6. Each act lasts at least 6 s before the next gate opens. Rotation = seeded shuffled bag, never the same major twice running.
7. Each *method* of making the boss Vulnerable decays per act: 100%, 60%, 40%.
8. Boss-called enemies pay no bounty, Soul-Forge or kill currency after the first 12 per fight.
9. Bots read one published list of *danger zones* (shape, start, end) and *orders* (hold fire / keep distance to X / shoot X / bait). One pure `BotBrain` rule per order kind, never per boss.

Vulnerable = takes +50% damage, cracked white rim + chime.

---

## 1. Thirty ideas

| # | Name | What you see, must do, and what failure does | Counterplay | Kind |
|---|---|---|---|---|
| 1 | **Blackout** | The arena goes dark except a 200 px glow round you; the boss hunts the **loudest shooter**. Each muzzle flash lights 320 px for an instant. Spray and it is on you; stay silent and you learn nothing. | Take turns being loud: flash, move, hush | Info denial, sound |
| 2 | **Collection Day** | It rips credits out of everyone as coins that crawl to it. Step on them to take them back; each one it eats becomes armour. | Grab coins or keep shooting | Greed, credits |
| 3 | **Live Wire** | Players are paired by a blue wire that must stay taut. Slack shocks both, too long snaps and zaps both. **A taut wire cuts every enemy it crosses.** | Sweep the room together | Co-op |
| 4 | **Grudge** | A red thread ties it to whoever hurt it most. That player deals nothing, everyone else deals double from behind. | Kite while friends punish | Target switch |
| 5 | **Hold Your Fire** | It opens a maw and swallows bullets for 3 s, taking extra damage, then **spits each shooter's bullets back at them**. | Fire only as much as you can dodge | Greed, guns |
| 6 | **Stare Down** | An eye opens over 2 s. Anyone aiming at it when it opens is blinded 4 s. | Turn your back, swarmers or not | Aim |
| 7 | **Petnapping** | It cages a pet in orbit: pet powers off. Break the cage in 12 s or it keeps the power this act. | Focus the cage | Pets, comic |
| 8 | **Long Hand** | Two lightning clock hands sweep round it, faster on every chime. Touching one hurts. | Walk round with them | Positional |
| 9 | **Vertigo** | Your controls rotate or invert for 5 s near hazards. | Relearn walking | Info denial |
| 10 | **Shell Game** | It hides in one of three domes which visibly shuffle. Shoot the right one: it tumbles out stunned. Wrong one: burst + swarm. | Watch while swarmed; agree | Mind game |
| 11 | **Supper** | It lays a table and, 6 s later, eats the **nearest living enemy**, gaining its trick for 20 s. A thread shows who is on the menu. | Kill the bad dish, spare the weak one, or clear the plate | Team choice |
| 12 | **Open Vault** | A pad pays credits while you stand on it, but the boss rages while anyone does. | Vote by feet | Greed |
| 13 | **Call and Response** | Floor wedges light in order, a note each. Lightning then hits them in that order. | Step into the wedge that just struck | Memory, sound |
| 14 | **Hot Coal** | A 6 s fuse burns on a player; pass by touch, shorter each pass, 60 damage at zero. The boss can be handed it for 4% of its HP. | Run in and give it back | Co-op, greed |
| 15 | **Headstones** | Kills leave marks; on cue ghosts rise where things died. | Choose where you kill | Arena |
| 16 | **Interpose** | A beam locks on the farthest player; damage splits over all in the line. | Stack, or use a wall | Co-op soak |
| 17 | **Tinnitus** | All sound vanishes for 10 s: no cues. | Read visuals only | Info denial |
| 18 | **False Alarm** | Several telegraphs appear; only those that spin and hum are real. | Look for motion | Mind game |
| 19 | **Wallbreaker** | It smashes a pillar; the map changes for good. | Bait it away from cover | Arena |
| 20 | **Runaway Heart** | Its heart leaps out and flees round the map while the body rampages blind and unhurtable. | Some hunt, some kite the body | Target switch, comic |
| 21 | **The Click** | It stands blind, listening. **The next player to reload gets charged.** If it meets a wall it knocks itself out. | Reload on purpose in front of a wall | Reload, sound |
| 22 | **Rag Doll** | It grabs a player and throws them at a teammate. | Stay out of reach | Positional |
| 23 | **Homecoming** | Bullets fly out, hang, then all fly home on cue. | Find lanes both ways | Bullets |
| 24 | **Procession** | A marching wall of 14 small enemies crosses the arena. | Shoot a hole, walk through | Positional |
| 25 | **Late Self** | A pale copy of you walks **exactly the path you walked 3.5 s ago** and hurts whoever it touches. Circling crosses yourself; standing still lets you catch up with you. | Never retrace your steps | Mind game, arena |
| 26 | **Dead Man's Vote** | Downed players vote who gets a curse. | Social | Revive |
| 27 | **Pylons** | Three pylons heal it until destroyed. | Shoot pylons | Target switch |
| 28 | **Frost Breath** | A cone that slows you. | Step out | Positional |
| 29 | **Lighthouse** | In the dark a beam turns. Inside you are shot at; outside dread stacks. | Dip in and out | Info denial |
| 30 | **Judas Coin** | One player is secretly offered 300 credits if a teammate goes down. | Trust nobody | Social |

## 2. Round 1: 30 -> 18

Gates: readable / fair at 160 ms / works solo / host-authoritative feasible / not annoying. One fail is out.

| Cut | Gate | Why |
|---|---|---|
| 8 Long Hand | fair | At 400 px out a hand outruns 220 px/s, and Outpost rooms trap you. Well-worn too. |
| 9 Vertigo | annoying | A punishment, not a decision. Survives as a *cosmetic* Dizzy effect. |
| 12 Open Vault | solo, griefing | One greedy friend punishes seven; money is worthless at wave 25. |
| 16 Interpose | solo | An unavoidable tax alone, and standing in a line is not play. |
| 17 Tinnitus | annoying | Nothing to do about it; removes cues others rely on. Survives as a short muffle. |
| 19 Wallbreaker | feasible | Rebake navigation, cover and collision on every peer mid-fight. |
| 22 Rag Doll | fair | Control theft plus rubber-banding for the owner. |
| 26 Dead Man's Vote | readable, solo | Reading a ballot mid-fight; no downed teammate solo. |
| 27 Pylons | not annoying | Passes the rest but is a chore nobody remembers; Shield fills this slot. |
| 28 Frost Breath | fair | A slow beside an instant-kill pull breaks law 4. |
| 29 Lighthouse | readable | A more abstract Blackout; keep the better one. |
| 30 Judas Coin | annoying | Fun once, then nobody revives. Never reward hurting friends. |

Left: 1, 2, 3, 4, 5, 6, 7, 10, 11, 13, 14, 15, 18, 20, 21, 23, 24, 25.

## 3. Round 2: 18 -> 12 (1-5; build 5 = cheap)

| Idea | Fun | Orig | Fear | Co-op | Read | Build | Sum | Verdict |
|---|---|---|---|---|---|---|---|---|
| 21 The Click | 5 | 5 | 5 | 5 | 4 | 4 | **28** | in (dash + stun code exists) |
| 25 Late Self | 5 | 5 | 5 | 2 | 4 | 4 | **25** | in (positions already replicated) |
| 11 Supper | 5 | 5 | 3 | 5 | 4 | 3 | **25** | in |
| 20 Runaway Heart | 5 | 4 | 3 | 5 | 5 | 3 | **25** | in |
| 10 Shell Game | 5 | 4 | 2 | 4 | 5 | 4 | **24** | in |
| 5 Hold Your Fire | 4 | 4 | 4 | 2 | 5 | 5 | **24** | in |
| 14 Hot Coal | 5 | 3 | 3 | 5 | 4 | 3 | **23** | in |
| 13 Call and Response | 5 | 3 | 3 | 3 | 4 | 5 | **23** | in (reuses Strike) |
| 3 Live Wire | 5 | 4 | 2 | 5 | 4 | 2 | **22** | in |
| 1 Blackout | 4 | 4 | 5 | 4 | 3 | 2 | **22** | in |
| 7 Petnapping | 4 | 4 | 2 | 3 | 5 | 4 | **22** | in |
| 2 Collection Day | 4 | 4 | 2 | 3 | 4 | 4 | **21** | in (tie-break) |
| 4 Grudge | 4 | 2 | 3 | 5 | 4 | 3 | 21 | out: tie lost on originality; The Click is the better bait |
| 24 Procession | 4 | 2 | 2 | 3 | 5 | 5 | 21 | out: tie lost; reborn as a threshold add-wave formation |
| 6 Stare Down | 4 | 2 | 3 | 1 | 4 | 5 | 19 | out: well-known look-away trick |
| 23 Homecoming | 3 | 3 | 2 | 1 | 4 | 4 | 17 | out: pretty but lonely |
| 18 False Alarm | 3 | 3 | 4 | 1 | 2 | 4 | 17 | out: teaches distrust of telegraphs, poisoning every other ability |
| 15 Headstones | 3 | 4 | 3 | 2 | 2 | 3 | 17 | out: cause too far from effect |

## 4. Round 3: 12 -> 8 (would they tell a friend?)

| Idea | What the friend hears | Verdict | With Shield / Strike / Pull |
|---|---|---|---|
| The Click | "Never reload. Unless you want it to run into a wall." | **IN** | Shield breaks, magazines are empty, it starts listening. Strike pushes you off your bait wall. Never with Pull. |
| Late Self | "I walked into myself from three seconds ago." | **IN** | Escaping Strike lays the track you must not cross. Fades before Pull. |
| Shell Game | "The final boss played the cup game and we argued about the cup." | **IN** | Nobody picks: Strike from the true cup. Never with Shield (both say "shoot that"). |
| Supper | "We kept a grunt alive so it would not eat the tank." | **IN** | The dish changes Strike. Shield's leftovers are the menu. |
| Runaway Heart | "Its heart ran off and we chased it like a chicken." | **IN** | Payoff after the last Shield; the body does small Strikes. |
| Hold Your Fire | "It ate 140 of Yusuf's bullets and gave them all back." | **IN** | The opposite of Shield ("shoot!"), and rehearsal for Pull ("don't stand there shooting!"). |
| Blackout | "All we could hear was it walking." | **IN** | Strike and Pull rings are the only bright things in the dark: terrifying and fair. |
| Live Wire | "We cheese-wired forty of them." | **IN** (best pure co-op, worst build score) | Shield's swarm is what the wire is for. Off before Pull. |
| Hot Coal | "I shoved it back in its mouth." | cut, **first reserve** | Teaches touching a boss whose contact kills: muddled lesson. |
| Call and Response | "It played us a song." | cut as its own ability | Folded into Strike's last form, **Encore**. |
| Petnapping | "It stole my healer." | cut | Not everyone owns a pet: stretch boss. |
| Collection Day | "It ate our savings." | cut | Meaningless at 25, stings twice at 10: stretch boss. |

**Final 11: Shield, Strike, Pull + The Click, Late Self, Shell Game, Supper, Runaway Heart, Hold Your Fire, Blackout, Live Wire.**

---

## 5. Full designs

Damage triples are waves 10 / 20 / 25. n = players, bots included.

### 5.1 SHIELD (user)
- **Timeline:** 0.0 boss plants itself; 0.0-1.2 hexagon plates assemble, two mouths open on opposite sides (nothing can hurt or be hurt). 1.2 on: up **until broken**, no timer. Break: 0.3 s glass burst, 250 px/s outward push, called adds lose half their HP, boss **Vulnerable 4 s**.
- **Numbers:** bubble R 95, HP 10% of boss max. Calls `ceil(1.5 + 1.25n)` swarmers every 2.5 s (pair: 4), at most `8 + 3n` alive (never above the wave's 40). Rate +20% each 8 s, up to +80%. Once or twice per fight, at act gates, so no cooldown.
- **Response:** split roles: crowd guns sweep, rifles break. **Failure:** no boss damage while the swarm grows until you are mobbed.
- **Solo:** 3 swarmers per 2.5 s, no ramp, HP 6%. **4+:** four mouths, 1 add in 6 is a Bomber: popped Bombers hurt enemies and take a chunk of the shield (80). **8:** alive cap 32, four mouths, rate +10%.
- **Screen/audio:** cold blue edge, glass hum whose pitch climbs as HP falls, plates drop at 75/50/25%.
- **Knobs:** HP share, rate, ramp, cap, mouths.
- **Degenerate -> fix:** farm adds (law 8); ignore adds and burn it (10 swarmers bite for ~100 DPS); stand inside the bubble so adds bunch (plates zap 15/s); let pets do it (50% damage to shield).
- **Twists:** w10 plain; w20 **rotating plates** (two 70-degree gaps turning 40 deg/s let shots reach a double-damage core); w25 **Hollow Shield**: a weak Pull (m 0.6, max 150 px/s, contact bites 35, no devour) runs while it is up.

### 5.2 STRIKE (user)
- **Timeline:** before: one slow 140 px step toward the nearest player, then plants. 0.0 floor fills rim-inward with living cyan-violet light, rising two-note tone. 1.6 rim flashes white and the sound **is sucked out to silence** (the silence is the cue). **2.0 a trunk of blue lightning leaves the boss and forks to each player inside**; afterimage 0.5 s, thunder, falling embers, one sad bell.
- **Numbers:** R 280. Damage 45 / 60 / 75. Cooldown 10 / 8 / 7 s. Ignores walls: the ring is the whole truth. Judged by player centre on the player's own timeline.
- **Dodge:** worst case 66 -> 280 = 214 px = 0.97 + 0.57 = **1.54 of 2.0 s**; with a pillar detour 1.84.
- **Response:** leave, or choose to finish a 3.0 s revive and take the hit. **Failure:** damage + **Static** 1.5 s (blue scan-noise at screen edges, drawing only).
- **Solo:** damage x0.8. **4+:** identical. **8:** 1.2 s later a second strike on the biggest knot of players, R 150, T 1.6 (needs 0.68 + 0.57 = 1.25).
- **Screen/audio:** bell silence, 0.06 s hitstop on your own hit, shake within 400 px. Respect a reduced-flash option.
- **Knobs:** T (never below budget), R, damage, cooldown, follow-ups.
- **Degenerate -> fix:** camp at 285 all fight (the step in first); hug it for DPS (Strike ring covers it, and its bite returns right after); tank it with Aegis (two per rotation outpace shields).
- **Forms:** *Halo* (w20): safe inside R 135 (gold core, boss bite off), dangerous 135-340, T 2.2: at worst ~100 px from safety. *Encore* (w25): four 90-degree wedges R 420 light one per 0.8 s with a note each, 0.8 s rest, then strike in that order one per 1.6 s. Standing at r=200, wedge centre to border is 141 px = 0.64 s; crossing a whole wedge 283 px = 1.29 s. No reaction time needed (memorised) and opposite wedges are never consecutive. Someone hit: the last wedge repeats.

### 5.3 PULL (user)
- **Timeline:** boss walks to an open anchor first. 0.0-2.0 warning, **no force**: spirals crawl inward, ring R 430, rising inhale. 2.0 field on, strength ramps 0 to 1 over 1.0 s; active to 6.0; snaps shut: boss **Vulnerable 3 s** (choking). Boss immovable, no other boss attack. Cooldown 22 s.
- **Field:** `p(d) = m x (80 + 170 x u^1.5)` px/s, `u = 1 - (d-70)/360`, for d <= 430, else 0. Contact: d <= 70.

| d px | 430 | 350 | 300 | 250 | 200 | 160 | 130 | 112 | 80 |
|---|---|---|---|---|---|---|---|---|---|
| pull (m 1) | 80 | 98 | 117 | 140 | 167 | 190 | 209 | 221 | 243 |
| net outward at 220 | 140 | 122 | 103 | 80 | 53 | 30 | 11 | -1 | -23 |
| net with max shop speed 273 | 193 | 175 | 156 | 133 | 106 | 83 | 64 | 52 | 30 |

- **Point of no return (PNR)** where pull = 220: m 0.85 none (max 212); m 1.0 **113 px**; m 1.2 **171**; m 1.35 206. Drawn as an inner ring of turning teeth. Pull does not scale with move speed, so a speed build really does shrink its own PNR.
- **Why the instant kill is fair (simulated from the formula, constant walk speed):**
  - The warning alone gives 1.43 s = 315 px. Someone *touching the boss* stands at **381 px when the field begins**; from 150 px you are already out.
  - Caught napping at 250 px when the field starts, you survive if you start walking within 1.3 s (m 1), 0.95 (1.2), 0.75 (1.35): over 2.7 s after the first warning.
  - AFK at the rim: devoured after 3.3 s (m 1), 2.8 (1.2). So dying takes inattention, being boxed in, or greed.
  - Predicted, not corrected: centre, m and start tick are announced at warning start; the owner and host apply the same pure function by *command tick* inside `Player.simulate()`. The 160 ms link then costs nothing but reaction time. Kill needs 2 consecutive ticks inside 70 on the player's own simulated position.
  - No cheap combos: no slows, no Late Self or wires, and enemy hits give no inward knockback during the field.
  - Walls: a player pinned against a wall farther than the PNR simply holds there. So the anchor must have clearance >= PNR + 60, and **m is capped to fit** (Pit's best spots have ~190-215 px, so about m 1.0 there). No line of sight halves the pull: pillars help, they are not immunity. Never in Outpost doors.
- **Devoured:** 9999 damage through the normal pipeline: Seraphim saves you (spat to 300 px), Aegis does not. Downed body is spat out 240 px away when the field ends, so friends can revive: you lose about 5 s of bleed-out. All down = defeat as usual.
- **Response / greed:** leave, or hover near 300 firing outward-walking: **+60% damage dealt from d <= 300**, capped at 3 s per player per Pull.
- **Solo:** m 0.85 (w20) or 1.0 (w25); first devour each fight spits you out at 20% HP ("it did not like the taste"); the second kills. **2-8:** same field (readability never scales). 4+: 4 runners alive as it opens, 8: 8. Downed bodies are never moved or eaten.
- **Screen/audio:** edge smear toward the boss, 4% zoom creep, heartbeat by nearness, world low-passed near the PNR, silence at the bite, then a heavy clack.
- **Knobs:** m, R, active time, bonus, cooldown, adds alive.
- **Degenerate -> fix:** whole team walks far away (nobody within 600 px at the start: no Vulnerable window); hover forever (3 s cap, runners); deliberate sacrifice (gains nothing: costs a 3 s revive and returns at 30% HP); Seraphim bait (once per wave already).

### 5.4 THE CLICK
- **Timeline:** 0.0-1.0 ears fan out, ticking. 1.0-11.0 stands still, takes 75% damage. A player **starts a reload** (auto or R): a ripple leaves them, ears snap, 1.0 s windup with a lane to them (locked 0.25 s before), then dash 620 px/s up to 700 px, 1.2 s recovery. Hits a wall: **stun 3.5 s, Vulnerable.** Max 4 dashes. Cooldown 25 s.
- **Numbers:** lane half-width 61 px: sidestep 0.28 + 0.57 = 0.85 of 1.0 s. Damage 45 / 60 / 70, push 900.
- **Silence rule:** 4 s without a reload and it charges whoever fired most in that time.
- **Response:** bait in front of a pillar or wall, sidestep. **Failure:** hit, thrown, and your reload is cancelled.
- **Solo:** 8 s, 2 dashes, stun 4.5. **4+:** first reloader only: call it out. **8:** after dash 2 it takes the next two reloaders back to back, 0.6 s recovery.
- **Screen/audio:** world muffled to 30%, your own reload is the loudest sound in the game; ripples make it deaf-safe; HUD magazine trembles under 25%.
- **Knobs:** windup, dash speed, dashes, stun, stance length.
- **Degenerate -> fix:** never shoot (silence rule); no-reload builds (silence rule); same wall for ever (law 7); corner ping-pong (a stun needs a run of >= 240 px). Bots: hold reload unless assigned baiter (highest-HP bot near a wall).

### 5.5 BLACKOUT
- **Timeline:** 0.0-1.5 lamps fail, three clanks. 1.5-13.5 dark. Lights hum back.
- **Numbers:** sight 200 px fading to 260; muzzle flash lights 320 px for 0.15 s. Loudness: 1 per shot (rocket 4), half-life 2 s; silent 1.5 s = cannot be chosen. Boss x1.3 up to 150 px/s, bite 30 / 40 / 50 then backs off 2 s. Two eye glints every 2 s, footstep ripples on the floor, lit boss takes +25%. Teammate tags, HUD and **all telegraphs stay full bright**. Cooldown: once per act.
- **Response:** shoot, sidestep, hush; pass the loud role round. **Failure:** bite + **Dread** (vignette to 180 px for 3 s).
- **Solo:** sight 260, 9 s, boss x0.9. **4+:** 2 glowing-eyed runners every 4 s. **8:** sight 170, runners per 3 s.
- **Screen/audio:** stereo footsteps and breathing by distance, music drops to one string. Accessibility: 15% minimum brightness, "reduced darkness" (sight 350, boss a little faster).
- **Knobs:** sight, speed, half-life, length.
- **Degenerate -> fix:** gamma up (opaque paint, not a multiply; a modified client can still see: accepted); all silent in a corner (+2 s length twice, runners come); all fire (it just hunts the loudest, and flashes light friends: intended).

### 5.6 HOLD YOUR FIRE
- **Timeline:** 1.0 s windup, jaws open and **a pip counter per player** appears. 3.0 s open. 0.6 s swallow. Spit in 3 pulses 0.35 s apart.
- **Numbers:** +40% damage taken while open. Return bolts for you = ceil(your damage / 0.15% of boss max HP), cap 15 (5 per pulse). Damage-based, so an SMG is not punished over a rifle. Fan 60 degrees at you, alternate pulses offset half a gap, 360 px/s, 12 / 16 / 20. Pets uncounted. Cooldown 20 s.
- **Dodge:** 15 degrees apart = 91 px at 350 px (you need 58); under ~220 px gaps close, so shooting a lot demands distance. Aim locks 0.25 s before each pulse.
- **Response:** shoot to your tolerance, or stop. **Failure:** your own volume.
- **Solo:** cap 3 per pulse. **4+:** fans overlap if you bunch: spread. **8:** 40 bolts total, most guilty first.
- **Screen/audio:** gulps rising in pitch; bolts tinted in the shooter's colour; final burp.
- **Knobs:** bonus, share per bolt, cap, open time.
- **Degenerate -> fix:** hide behind a pillar (it steps 120 px sideways after swallowing); total ceasefire (Vulnerable 1.5 s: fair but less than a good gamble); one sacrificial gunner (allowed, the bolts are his).

### 5.7 SHELL GAME
- **Timeline:** 0.0-1.2 three domes rise 240 px apart at an open anchor, boss visibly enters one (0.8 s hold). 4 swaps x 0.9 s. 5 s to pick. Each dome 4% of boss max HP, direct hits only (no blast splash, no pets).
- **Right:** **stun 4 s, Vulnerable.** **Wrong:** R 140 burst after 1.0 s (from the dome wall ~75 px out: 65 px, 0.87 s), 35 damage at 25, 6 swarmers. **None:** Strike on the true dome.
- **Response:** watch while 8 swarmers harass; vote with bullets. **Failure:** above. Cooldown once per act.
- **Solo:** 3 swaps at 1.1 s, 3 swarmers. **4+:** 5 swaps at 0.8. **8:** 4 domes, 6 swaps.
- **Sync:** seed + start tick only; every peer plays the same shuffle; boss entity parks at the centre so its position gives nothing away.
- **Screen/audio:** hustler organ, drum roll, falling brass on a miss; steady camera, no screen effect. The true dome breathes faintly (audio + steam puff).
- **Knobs:** domes, swaps, speed, adds, window.
- **Degenerate -> fix:** hit all three at once (direct hits only, first to break resolves); probe (a wrong dome costs the burst). Bots right 45 / 65 / 85% by profile (seeded) and they follow a human's choice.

### 5.8 SUPPER
- **Timeline:** 0.0-2.0 cloth unrolls, three courses walk in from spawn points: 2 light (seeded from the wave pool) + 1 heavy (Tank). 2.0-8.0 seated, takes 60% damage; thread and fork icon on the **nearest living enemy**, live. 8.0 lunges and eats. Cooldown 24 s.
- **Dishes (20 s, one at a time, icon on the boss bar):** Grunt nothing (the joke dish you want); Runner/Swarmer +20% speed; Shooter 5-fan per 2 s; Charger a dash per 4 s; Bomber Strike leaves 3 fuses; Splitter 2 splitlings per Strike; Shielder front shield; Support 0.3%/s regen (never above the act cap); Tank -30% damage taken.
- **Empty plate** (nobody within 600 px): hungry, **stun 3 s, Vulnerable.**
- **Response:** shape the thread. **Failure:** a dish you hate for 20 s.
- **Solo:** 2 courses. **4+:** 4 courses, 2 heavy. **8:** courses +40% HP.
- **Screen/audio:** cutlery, dinner bell at 8 s, crude menu card; no screen effect.
- **Knobs:** courses, time, dish length, range.
- **Degenerate -> fix:** clear the plate every time (law 7 decay); keep one grunt (that *is* the skill; the heavy course walks faster toward her); kite adds off (she reaches 600 px). Bots: priority = dish badness x nearness.

### 5.9 RUNAWAY HEART
- **Timeline:** at the gate: collapse, 1.5 s silence, chest opens, heart hops out (1.0 s harmless grace). 14 s chase. It returns for 8 s normal fight (no healing), then runs again 10% faster (never above 200).
- **Numbers:** hitting the heart damages the boss's own HP x1.25, body immune. Heart R 18, 170 px/s, flees to the anchor farthest from players. Body walks 130 px/s to the last loud spot, contact 35, small Strike R 220 T 1.6 every 4.5 s (154 px: 1.27 s).
- **Response:** hunters + a noise-maker who leads the body off. **Failure:** the heart laughs its way home; another lap.
- **Solo:** heart 140, body 100, 18 s. **4+:** two hearts (shared HP) to opposite corners. **8:** three, body x1.2.
- **Screen/audio:** pitter-patter against thuds, off-screen arrow pulsing with heartbeat, music becomes a scramble.
- **Knobs:** speeds, time, hearts, multiplier.
- **Degenerate -> fix:** pin it in a corner (it may hop once over a player per lap); camp the landing spot (anchors reseeded); blast splash on body (immune, hearts only direct). Bots: hunt unless they were the last loud one.

### 5.10 LATE SELF
- **Timeline:** 0.0 bell; 1.5 s shades peel off, 1.0 s harmless; then 12 s on the path walked **3.5 s ago**. Cooldown 25 s.
- **Numbers:** hurt R 30, 35 damage at 25, 1.0 s re-hit, + **Dizzy** (double image 1.5 s, reticle unaffected). Ribbon shows your last 3.5 s brightly, others dim. Every shade hurts everyone; at most 4 shades (top damage in the last 20 s).
- **Reads:** stand still 3.5 s and it stands on you. A revive takes 3.0 s, so **you can just finish one if you entered in a straight line and leave on a new one**. A circle closes on itself at R 122 (766 px = 3.5 s), so small circle-strafes fail, wide loops live.
- **Response:** wide, never-repeating loops. **Failure:** self-inflicted pain, very funny.
- **Solo:** your shade + one of the boss's path. **4+:** up to 4. **8:** 4, delay 3.3 s (still above the 3.0 s revive).
- **Screen/audio:** your own footsteps echo late; desaturated ribbon; reversed stab.
- **Netcode:** known positions shifted by a fixed tick count: only start tick + chosen players on the wire. Host decides hits on the victim's timeline.
- **Knobs:** delay, count, R, length, damage.
- **Degenerate -> fix:** freeze (it catches you); hug a wall corner back and forth (retrace = hit); run away in a line (walls end it). Danger zones for bots = predicted shade positions.

### 5.11 LIVE WIRE
- **Timeline:** 1.2 s needles link nearest pairs (faint, harmless), 12 s live, snap. Odd player is tied to a stake 250 px away.
- **Numbers:** safe 160-440 px on the host, drawn as 180-420. Too slack for 1.0 s: 10/s each. Too long for 1.0 s: snaps, 35 each + Static. **Taut wire cuts 30 per 0.25 s** along it; boss 0.35%/s while crossed. Walls ignored. A wire moving under 40 px/s cuts 30%. Once per act.
- **Latency:** two players parting close at 440 px/s x 0.16 s = 70 px of error: the wide band + 20 px drawn margin + 1.0 s grace absorb it.
- **Response:** hold ~300 px and sweep. **Failure:** both are shocked: a shared mistake.
- **Solo:** stake, sweep around it. **4+:** 2 pairs. **8:** 4 pairs. A downed partner is the anchor, 0-440.
- **Screen/audio:** hum rises near a limit, sparks, taut blue.
- **Knobs:** band, grace, cut, length, swarm (16).
- **Degenerate -> fix:** stand still (30% rule); saw the boss (caps near 4%); spin round the stake (adds path round it). Bots: hold 300 px, orbit the nearest cluster.

### 5.12 What may overlap
| | Shield | Strike | Pull |
|---|---|---|---|
| Click | after only | 2 s after a missed dash | never |
| Blackout | never | yes | once, Listener last act |
| Hold Your Fire | never | no | directly before |
| Shell Game | never | its penalty | never |
| Supper | leftovers are courses | dish modifies it | no |
| Runaway Heart | exit of Shield | body's small one | never |
| Late Self | never | **yes, the point** | ends 1.0 s before |
| Live Wire | **yes, plain only** | yes | ends 1.0 s before |

---

## 6. Roster

"Warden" is already a pet: rename the boss. **The Foster, The Listener, The Understudy.** Arc: *10 teaches your body (leave rings, choose targets); 20 teaches nerve and sound; 25 uses your own history.*

### WAVE 10: THE FOSTER
- **Fantasy:** a motherly thing that feeds every stray monster; you are in her house. **Silhouette:** wide, low, hunched, patched apron, seven sacs on her back that empty as she calls, two ladle arms. Warm amber; lightning is the only cold thing about her. **Signature:** Supper. No Pull: learn "ring = leave" before a ring kills.

| Act | HP | Kit | Add wave at the gate below |
|---|---|---|---|
| 1 Welcome | 100-75 | chase + bite; Strike (R 250, 10 s) | 2 x 6 swarmers, Shield opens |
| 2 Dinner | 75-50 | **Shield** first; then Strike / **Supper** | Procession: 12 grunts in a line, one gap |
| 3 Seconds | 50-25 | Supper (2 heavy) / Strike, dish 25 s | sacs burst: 10 swarmers |
| 4 Empty Nest | 25-0 | Shield (6%) then **Runaway Heart** | 4 splitlings per lap |

- **Oh no:** Shield shatters, she sits down, and the nearest thing is the Tank you ignored. **Comic:** menu card, heart on stumpy legs, burps. **Tragic:** when the heart stops, leftover swarmers stop too, crawl to her and lie down, no music.
- Teaches Strike, Shield roles, target choice. Length 75-100 s (a pair).

### WAVE 20: THE LISTENER
- **Fantasy:** the outpost's old alarm, blind, still on duty; hears fear. **Silhouette:** tall, narrow, faceless, two enormous cone ears in a V, ankle chains, a bell for a mouth. Bone white, teal. **Signature:** The Click.

| Act | HP | Kit | Add wave at the gate below |
|---|---|---|---|
| 1 On Duty | 100-80 | bolts fan, Strike, **Click** (one dash, the lesson) | 5 shooters |
| 2 Breath | 80-58 | **Pull** (m 0.85, no PNR, contact still devours: the teaching cast), Strike | 8 runners |
| 3 Lockdown | 58-38 | **rotating Shield**, **Hold Your Fire**, Click | 2 Supports + 6 grunts |
| 4 Lights Out | 38-18 | **Blackout** + Strike; Pull m 1.0 as the lights return | 8 glowing runners |
| 5 It Can Hear You | 18-0 | Click + Halo + Pull m 1.0, gap 1.5 s; at 8% one **Blackout + Pull** | none: silence |

- **Oh no:** the first inhale: the bell clapper slows, dust begins to move. **Comic:** charges a wall: bell, birds; tilts its head if you are truly silent for 4 s (first time, then it charges the loudest). **Tragic:** at 5% it stops for 2 s and rings an alarm nobody answers; killing it cuts the ring.
- Twists: Halo flips Strike, Hold Your Fire flips Shield, Pull punishes stay-and-shoot. Length 120-150 s.

### WAVE 25: THE UNDERSTUDY
- **Fantasy:** an actor that watched every wave from the dark; wears the Foster's face, the Listener's bell, at last yours. A play in five acts. **Silhouette:** thin, split cloak, tall half-broken crown, floating half-masks (2, 1, 0), curtain strings from the hands. Deep red, white; cracks blue. **Signature:** Late Self.

| Act | HP | Kit | Add wave at the gate below |
|---|---|---|---|
| I Prologue | 100-82 | Foster mask: Strike, one short Supper | chorus: 10 grunts in formation |
| II The Trick | 82-62 | **Shell Game**, Strike | 14 swarmers, wires go live |
| III The Wires | 62-42 | **Live Wire**, then **Hollow Shield** | 3 Supports, Listener mask drops |
| IV The Mirror | 42-18 | **Late Self** + Strike; one short Click | all adds die: the quiet |
| V Encore | 18-0 | **Encore** -> 1.5 s -> **Pull m 1.2** -> Late Self; at 6% a bow: Strike R 340, T 2.4 (needs 1.82) | none |

- **Oh no:** the bell tolls and the team sees its own ghosts start walking. **Comic:** bows after a wrong dome; a lone clap when someone is devoured. **Tragic:** the last mask falls: it wears the look of whoever went down most, then lies down.
- Act V holds nothing new. Length 180-240 s; kept as match end.

**Scaling:** HP pools by existing `player_scale`; radii, warnings and majors never scale. Solo: one mercy devour, stakes for wires, gap +0.5 s.
**Balance via strain:** count a mechanic as *uptime lost* + expected hits x archetype dodge; each act reports the axes it loads (Shield S+P, Strike/Click M, Hold R, Late Self/Pull P, Supper S). Set HP from target length x team DPS x uptime (~55%), never by multiplying today's HP. Aim +20 at 25; tune gaps, damage and m before HP. Refit after the 60-node Path fit.

### 6.1 Mutations (seeded, one per boss, shown in the forecast)
Borrowed Guest (swap one major for Hot Coal, Grudge, Procession); Short Fuse (Strike T 1.8, R 250); Thick Skin (Shield 14%); Deep Breath (Pull active 5.5 s, m 0.85); Long Memory (shade delay 5 s, length 16 s); Twins (two hearts for all); Opening Night (shuffle Understudy acts II-IV). Never below the dodge budget, never hides a telegraph; each declares a strain delta paid for from the wave's adds.

### 6.2 Stretch bosses
- **The Pawnbroker** (wave 15, opt-in vote): Petnapping + Collection Day. Round, three arms, cage orbs. Win: everything back +30%. Lose the race: pets and coins back only at the next break. Pure greed, comic.
- **The Choir** (hard mode): five hooded bells in one HP pool; Call and Response at full size and Hot Coal; the wrong order of kills revives one.

## 7. Build order, cuts, weak points
1. Act machine (latched gates, seeded bag, danger zones, bot orders) + Strike + Shield. 2. Pull in `Player.simulate()` (own PR, protocol bump, test the table above). 3. Click, Hold Your Fire, Supper (reuse dash, volley, summon). 4. Screen effects + Blackout. 5. Late Self, Shell Game. 6. Runaway Heart, Live Wire. 7. Mutations.
Cut first if needed: Live Wire, multi-heart, 4th dome, rare dishes. Never cut: latched acts, the user's three, Click, Late Self.

Weak points: Blackout is client-side darkness (a modified client sees through). Live Wire sees the partner late; the band is the only answer. Supper has many small dishes. Act V may overwhelm bots (tune by profile). Numbers are untested; the Pull figures come from a standalone script of the formula (constant speed, no walls).
