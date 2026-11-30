> Written BEFORE the final decisions. Where this differs from `docs/boss_plan/PLAN.md` or `docs/boss_plan/DECISIONS.md`, those win. All measurements predate the stronger-mobs change.

# Boss inspiration research

**Evidence tags.** **[S]** = fetched the page or PDF text (via a summarising reader for web pages; Valve PDF extracted directly, not every slide). **[R]** = seen only in search results/snippets. **[K]** = general knowledge, not checked here. **[I]** = my inference or our own arithmetic. Every number in a "take for us" cell or a recommendation is [I] and needs playtesting.

Mechanics only: no names, characters, art, music or exact fights are to be reused.

## 1. Our physical budget (arithmetic every attack must pass) [I]

Player 220 px/s, no dash. Allow 0.16 s network (treated as full delay), 0.45 s notice-and-decide, 0.06 s lost to acceleration: **0.67 s is gone before useful movement**. From the centre, a player covers `220 x (T - 0.67)`:

| Telegraph T | Distance covered | Use |
|---|---|---|
| 0.8 s | 29 px | chip damage only |
| 1.2 s | 117 px | aimed lanes, small circles |
| 1.5 s | 183 px | heavy cone/lane |
| **2.0 s** | **293 px** | **the Strike** |
| 2.5 s | 403 px | exceeds the 324 px half-height of the view |

A danger zone centred near a player must have radius **< ~300 px** or its edge is off-screen above/below. A ring past that needs an edge-of-screen "get out" arrow. Swarm body-blocking and slows consume this budget: do not stack them on a maximum-size attack.

## 2. Reference fights and mechanics

| # | Game and mechanic | Why it works | Take for us | Risk |
|---|---|---|---|---|
| 1 | Risk of Rain 2, Wandering Vagrant: <25% HP nova, 4 s charge, 80 m radius, 2000% damage, line of sight negates it, 15 s cooldown [S] | One huge verb ("leave or hide"), growing light is the clock | Closest Strike prior art; saved for late phases; growing light on the boss itself | Needs cover; we may have none, so radius must be walkable |
| 2 | RoR2, Clay Dunestrider: <25% HP, tethers everything within 50 m, pulls at 6 m/s up to 15 s, 60 s cooldown; damage 3.33% ticks far, 33.3% within 10 m; boss heals; breaks at >50 m or on death [S] | Distance-graded death; adds become a liability; long cooldown keeps it an event | Pull that is weak far, lethal near; pulled adds are consumed | Their caught players lose control: avoid; a heal could revert our health-derived phases |
| 3 | RoR2, Grovetender: 2 s charge, 13 chains in 30 degrees, yank [S] | Aimed, gap-finding dodge | Small alternative: 3 telegraphed chains, 1.5 s | A yank is an impulse; rubber-bands if not predicted |
| 4 | RoR2, Mithrix: invulnerable add phase until adds die; later steals items; shockwave crouch ~1 s + slam ~3 s [S] | Each phase changes the question | One full-screen-scale rule change in the final phase | Pure invulnerable waiting; removing player kit feels bad |
| 5 | Deep Rock Galactic, Hiveguard: Sentinels -> three weak protrusions -> stationary open core; gate closes after >=40% lost in one exposure (if >10% left) or three attacks [S] | Adds, objective and payoff loop; gate stops phase skipping | Best Shield prior art; health gates; stationary payoff | Triple lock is slow; stuck-invulnerable bugs reported by players [R] |
| 6 | DRG, Cave Leech: hiss, medium-speed reach, grab; held until it dies or victim is downed; 10 s grab immunity after revive [S] | Audible dread; teammates are the cure; anti-chain grace | Rescue by shooting; grab immunity after revive | Audio cue can be too quiet; solo victim has no answer |
| 7 | Left 4 Dead, Smoker/Hunter: full incapacitation that a teammate must end [S] | Valve's stated aim: fear separation, let someone be the hero, "Players really enjoy helping each other" | Make pull rescue a shared target | Waiting helpless; solo |
| 8 | L4D, Tank: dedicated music, yells, footfalls; team must defend, rethink plan [S] | "Dramatic anticipation" | 3-4 s reveal: darkness, sound, camera, then arrival | Must be skippable in feel after wave 1 attempt |
| 9 | L4D, Boomer: vision-obscuring effect means mob arrives a few seconds later [S] | Screen effect announces a threat; it has meaning | Blindness is always followed by a specific readable thing | Obscuring plus ranged unavoidable damage |
| 10 | L4D, Director: peak sustained 3-5 s, then 30-45 s relax; bosses are exempt [S] | Constant intensity fatigues | Build breathing beats inside fights | Breather so safe that fear drops |
| 11 | Minecraft, Warden: 13 s darkness refreshed each 6 s inside 20 blocks; heartbeat 30 to 120 BPM with anger; blast 1.7 s windup [S] | Information loss + sound as proximity meter | Heartbeat rate from distance/Pull danger; darkness tied to proximity | Undodgeable blast is unfair for us |
| 12 | FFXIV stack/shared damage [S] | Forces movement toward allies | Optional "share" circle; damage split among occupants, scaled to living players | Bots and solo; needs solo conversion |
| 13 | FFXIV spread markers (overlap lethal) [S]/[R] | Forces apart | Marked player circle 110 px, 2 s | 8 players in a small zone |
| 14 | FFXIV tether (stretch to break) [S]/[R] | Visible co-op relation | Chain two players, snap at 350 px | Solo, disconnected ally |
| 15 | FFXIV draw-in/knockback; purple telegraph = cannot be resisted [S] | Same shape always means same rule; run early | Inward arrows as the Pull's permanent visual language | Often solved by an immunity key; we have none |
| 16 | FFXIV gaze: eye marker, face away or be confused/petrified, then exploited [S] | Uses aiming direction as the dodge | Aim cursor away from the boss at T=0 or get Dizzy 3 s | Top-down aim may be hard to read; bots |
| 17 | Guild Wars 2, defiance bar: group control drains it, it regenerates, full drain breaks creature [R] | Shared, visible goal with payoff | Shield bar separate from HP; stagger payoff | Criticised as unclear or too short a window [R] |
| 18 | Destiny 2, Ghosts of the Deep: shields bundled with special combatant behaviour; heavy player complaint; successor allowed multiple steps at once, rewarding skill [S] | Shield is a behaviour mode, not just HP | Let strong teams break it early | Consumes scarce resources before "real" damage |
| 19 | WoW, hard enrage (mostly 5-10 min) and soft enrage (example +15% damage every 30 s) [S] | Ends stalls; adds urgency | Soft enrage only | Hard timer punishes under-powered co-op |
| 20 | Enter the Gungeon, DPS cap over 3 s; 25-30 (first floor) to 70-80; single shot <=3x cap; co-op cap +70% [S] | Protects phases from burst builds | Cap damage per transition window, not whole fight | Invisible caps can feel like cheating |
| 21 | Isaac, boss armour: soft DPS cap = HP/armour; about 22-100 for most bosses listed [S] | Guarantees the fight is seen | Prefer visible shield/gates to this | Nullifies a great build |
| 22 | Sekiro warning symbol + sound [S] | One mark = "needs a special answer" | One reserved lethal glyph/sound for Pull contact only | Meaningless if reused |
| 23 | Dead Space, drag tentacle: bursts of dragging, then a slow pause to shoot the weak point [R] | Helpless-ish but with agency, in rhythm | Pull as surge/slack pulses rather than constant | Scripted aiming; keep movement |
| 24 | Vampire Survivors, 30-min reaper, one more each minute [R] | Inevitable dread | Soft enrage with a visible approaching form | No-reaction arrival is called unfair by players [R] |
| 25 | Batsugun/bullet hell, tiny player hitbox [S] | Dense but fair patterns | Grace inset for projectile checks | Different hitboxes confuse melee |

## 3. Numeric findings

**Reaction and telegraph**
- Simple reaction literature values: ~180-200 ms visual, ~140-160 ms auditory, quoted by a 2015 paper [S]; another study measured 331/284 ms [R]. Choice reactions are slower and the audio edge can vanish [R]. So sound should lead or coincide with visuals but is no substitute.
- Human processor estimate for an action-game attack: perceive 100 + think 70 + act 70 ms = 240 ms typical; Dark Souls 3 attack signal+attack measured by the author as at least 340 ms [S]. It has a dodge with invulnerability; we do not, so do not copy this number.
- Combat designer Mike Birkhead: anticipation works best at **1-1.5 s; beyond ~2 s players count instead of react**. His example startups were 80 and 60 frames [S].
- A 2026 top-down telegraph blog: 450-650 ms low punishment, 650-900 medium, 900+ high, and 3-5 telegraph families per fight [S]; a single small blog, weak authority. For our 220 px/s, scale up [I]: **0.6-0.8 / 1.0-1.3 / 1.5-2.0 s**.
- Implication: the user's 2 s is right for the Strike but sits at the counting limit. Make the counting deliberate with three audible beats [I].

**Phases and length**
- Trigger examples: 25% (Vagrant, Dunestrider) [S]; repeat gate 40% (Hiveguard) [S]; Mithrix has 4 phases [S]; Hades final boss "three" [R]. Stout gives eight narrative beats: build-up, reveal, business as usual, escalation, midpoint, all-out, kill, victory [S].
- WoW 5-10 min enrage bounds describe raids, not us [S]. **No good sourced horde-shooter boss length was found.** Targets [I]: wave 10 75-100 s, wave 20 110-150 s, wave 25 160-220 s; 3/4/5 modes. Any mode should last >=18 s to be learnt. Illustration: two base rifles (165 DPS) clear today's 8,667 effective Overlord HP in about 53 s at perfect uptime; stronger real builds are shorter.

**Co-op health scaling**

| Game | Factor | Tag |
|---|---|---|
| Risk of Rain 2 difficulty | 1+0.3(n-1), not HP itself; 8p=3.1. Special bosses also multiply by living players | [S] |
| Terraria Expert | 2p 1.35, 3p 1.92, 4p 2.63, 8p 6.16 (reader-calculated from the page's formula) | [S] |
| Elden Ring | 1 helper 1.25-1.75; 2 helpers 1.35-2.68 by correction ID (IDs not mapped to bosses) | [S] |
| Monster Hunter World | ~1.5 at 2p, 2.2-2.6 at 3+; sources conflict | [R] |
| DRG Hiveguard | table example 1000 (1p) to 4000 (4p), i.e. linear; row meaning unclear | [S] |

Takeaway [I]: published factors span strongly sub-linear to super-linear. Start from a power law with 2p=1: `(n/2)^0.85` gives 1p 0.55, 4p 1.80, 8p 3.25, then fit with strain. Also scale add count and Strike repeat count slowly; **do not scale lethal damage or shorten telegraphs**. Fix scaling at spawn (Terraria does [S]); reserve headroom under the u16 cap. Audit existing player scaling before adding another multiplier.

**Screen and safety**
- Xbox guideline 118: danger above roughly **3 flashes/s** on roughly **>=20% of screen**; flash = 10% luminance change with the darker below 0.8; saturated red stricter (R/(R+G+B)>=0.8); prefer eliminating triggers over warnings [S]. About 1 in 4,000 people can have a photosensitive seizure [S].
- Xbox 117: avoid shake/blur/bobbing or provide off switches; sliders such as 0-100% for full-screen effects are cited [S]. Minecraft provides Distortion 0-100%, Darkness Pulsing, and an option hiding lightning **flashes but leaving bolts visible** [S]: adopt that last pattern exactly in concept.
- No essential information by colour alone or sound alone; avoid flicker and repetitive patterns [S].

## 4. Design principles (fear + fairness)

1. **Lethal means slow.** The worse the hit, the longer and more unique the warning. Fear comes from knowing. (Stout: unexplained damage feels unfair [S].)
2. **One shape, one answer, forever.** Filled circle = leave; inward arrows = run out; ring that is closing = stay on safe side; arrow lane = side-step. Maximum five families.
3. **Reserve a colour and a sound for death.** Blue-white for Strike; magenta/violet with inward arrows and one low sting for Pull death. Keep player bullets and pickups out of both. Saturated red is photosensitivity-costly.
4. **Overlap questions, not noise.** Stack attacks only after each was seen alone; never two "leave" answers pointing opposite ways. Birkhead: reads must not overlap [S].
5. **Boss first, adds second.** A Remnant designer reports players dislike add-driven fights and want the boss to be the main danger [S]. Adds serve an objective.
6. **Every mode has a question, an objective and a payoff.** After big attacks, 2-4 s vulnerability.
7. **Transitions are visible and latched.** 1.5-2 s invulnerable roar; clear hostile projectiles; never revert on healing; overkill clamps at the gate, with the shield used as the main clamp.
8. **Peaks and valleys.** Heavy event, then 4-6 s recovery; no lethal event within 6 s of another.
9. **Rescue beats helplessness.** Never take control fully; let allies' bullets save you; 10 s grab immunity following revive, after DRG's value.
10. **Debuffs may alter comfort, never hide the answer.** Danger drawings render above blindness. Effects 2-4 s, no stacking same type, no input reversal at launch, immunity afterwards ~6 s.
11. **Soft enrage over hard enrage.** After target length plus ~50%: +10% fire rate per 20 s, cap +40%; never faster telegraphs.
12. **Design for 1, 2 and 8.** Each mechanic has a solo rule, bot rule and cap. Accessibility settings change presentation, not collision or timing.

**Screen effects shortlist [I].** Blindness: vignette with clear radius >=220 px (one second of movement), 3 s. Dizzy: slow 2-3 degree sway at <=0.3 Hz plus slight chromatic split, 3 s, slider to zero; do not rotate controls or move the true cursor. Shock: brief desaturation after Strike, plus a 0.6 s modest slow only if it cannot cause an immediate second hit. Dread: heartbeat and edge darkening scaled to Pull proximity; information, not impairment. Give each a labelled icon/timer.

## 5. The user's three ideas

### A. Shield mode
**Best prior art:** Hiveguard (structure), defiance bar (shared bar and payoff), Destiny (what to avoid).

**Great:** stationary boss = known target; shared race under pressure; the break explodes into revenge. Boss remains acting, as in Hiveguard.

**Fails:** immune wall plus mandatory mop-up; bullets eaten by adds so progress stops; regen deadlock; bounty farming; burst teams skipping it; fight lasts ages solo. Community complaints: boss re-immunes after only a few seconds [R].

**Recommend**
- Trigger at 1-2 latched HP gates per boss; damage past the gate is clamped.
- Shield takes damage **all the time** (never immune) and only boss/shield damage counts. Size it to **8-10 s of focused reference-team DPS**; expect 15-22 s real with adds. No regeneration initially.
- Swarm 1-2 bullet kills (20-30 HP, pistol rate in mind), contact 6-8, speed 130-150. 2p: spawn pairs every 1.2 s, alive cap 12; `12 x (n/2)^0.6`, cap 28 (~28 at 8p) and respect the global 40. Spawn at 350-450 px with marker/rise of 0.7 s, never on a player, leaving at least one open quadrant.
- No/tiny bounty; remaining shield adds die in the break, as reward.
- Crack visuals at 75/50/25%; pitch rises with shield loss. Break: **4 s stagger, +40% damage**, then next mode.
- Pressure limit: at 25 s the shield pulses weakly every 5 s; at 40 s it takes double damage, so no deadlock. Pierce/Blast should be useful but not mandatory.

### B. Strike
**Best prior art:** Vagrant nova; stationary area telegraphs.

**Great:** silent intake, coloured ring fills, climbing tones, one frame of stillness, blue branch-lightning from boss to every victim, dark impact residue. Beautiful and poignant means restraint: one main strike, not strobe. Branches should spring from the boss, with a short thunder tail and delayed soft sparks.

**Fails:** target radius follows while players run; edge ambiguous; off-screen edge; swarm wall blocks exit; white flash hides next attack; client sees safe while host hits.

**Recommend**
- Locks on ground; boss rooted. **T=2.0 s, R=250 px** (wave 20), 220 (wave 10 if used), 270 (wave 25). At 250 the centre escape budget leaves ~0.20 s spare.
- Outline appears full radius at t=0; filling wave reaches outline at T, plus shape/hatch and a ground shimmer. Audible beats at 0, 0.8, 1.5; silence 1.5-1.85; crack at 2.0.
- Judge on host with existing victim rewind; lenient inner hit radius 8-12 px below the drawn line. Schedule start time so all clients render the same deadline.
- Damage ~60 base HP: one hit frightens, two down. Wave 25 up to 75. Skip lethal from full health; health upgrades retain value.
- Boss has 1.5 s recovery. 9-12 s cooldown; final mode double strike: outside circle then **donut/safe inner ring** (later, with 1.6 s or more extra), or rotating 60-degree safe wedges. Never overlap Pull.
- Bolt 0.15-0.25 s bright, 0.5 s afterglow, one localised brightening; no full-screen white. Option: hide flash, bolts remain. Audio adds captions/icon.

### C. Pull
**Best prior art:** Dunestrider (graded pull), surge/slack dragging (Dead Space), DRG leech (audio dread, rescue, immunity).

**Great:** shooting becomes secondary to running; a slow visible loss; shared panic; last-second save; boss mouth as a fixed point of terror.

**Fails:** speed >= player speed (lost with no choice); caught from off-screen; slows or bodies make escape impossible; rubber-banding; interpolated boss touched on one screen only; wipe of all melee-range players; kill on pull's first frame; solo instakill.

**Recommend**
- Boss **stationary** for whole attack, same anchor on all peers. Pull is pure deterministic velocity in movement prediction (position, radius, start tick), not repeated knockback pushes.
- Warning **1.8 s** with inward arrows, radius **300 px** drawn for real, 30 px falloff edge; active **4 s**, surge/slack 0.8/0.5 s. Wave 25 up to 320, accepting vertical edge arrows.
- Pull speed edge 60 -> **135 px/s** at 110 px during surge, roughly 40% in slack. Never exceed **70% of victim's current max speed**, after slows; outward player always gains >=66 px/s at base. At constant 135, escaping 110->300 px takes 2.24 s [I]; a stationary player at 300 px is not guaranteed to reach death at once.
- Contact radius visible and slightly smaller than body plus 2 fixed host ticks of overlap; spawn warning pushes anyone already within 130 px outwards **before** activation. Contact kills only in active window.
- Contact: **downed, normally from any HP**, with distinct swallow sting and body thrown ~200 px away so revive is viable; maximum **one victim per cast**, then mouth closes and boss staggers 2.5 s. 10 s pull immunity after revive.
- Rescue: anchor gauge, cut Pull early by damage about **3 s of full team DPS**, also hitting exposed mouth +25%; a teammate rescuing is the hero. Solo: first contact per fight leaves 1 HP with 1.5 s invulnerability; later contacts kill. (This rare mercy borrows the last-breath idea described for Elden Ring [S] and should be a decision for the user.)
- 18-22 s cooldown; no new ranged volleys in Pull; swarm is dragged and **consumed** (no heal), naturally clearing lanes. Bots: walk radially out at warning, shoot if safe.

## 6. Open risks
- No telemetry here on real team DPS, arena obstacles or collision radius; validate R, HP and Pull figures in-engine.
- Pull kill needs a multiplayer test at 160 ms, with bot and solo cases; a fun test cannot be simulated by strain alone.
- Existing 5-bit telegraph cannot by itself carry new shapes/phases; planning agents must decide format and protocol bump.
- Shield/strike/pull appear in strain axes as H/M-P/S pressures respectively; avoid simply inflating HP.

## 7. Sources
Read [S]:
- Valve, Booth, GDC 2009 slides: https://cdn.fastly.steamstatic.com/apps/valve/2009/GDC2009_ReplayableCooperativeGameDesign_Left4Dead.pdf
- Stout, boss structure: https://www.gamedeveloper.com/design/boss-battle-design-and-structure
- Stout, telegraphing: https://gamedeveloper.com/design/enemy-attacks-and-telegraphing
- Birkhead, boss tips: https://gamedeveloper.com/design/opinion-boss-design---tips-from-a-combat-designer
- Zhang, DS3 attack anatomy: https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3
- ARPG readability (Sekiro, last-breath): https://www.gamedeveloper.com/game-platforms/designing-for-difficulty-readability-in-arpgs
- Remnant boss interview: https://www.thegamer.com/remnant-boss-fight-interview-taylor-denison/
- Destiny shield interview: https://www.shacknews.com/article/138484/destiny-2-interview-ghosts-of-the-deep-shields
- Telegraph shape blog (weak): https://gamineai.com/blog/enemy-telegraph-shape-language-top-down-boss-fights-fast-visual-consistency-audit-2026
- RoR2: https://riskofrain2.wiki.gg/wiki/Wandering_Vagrant , https://riskofrain2.wiki.gg/wiki/Clay_Dunestrider , https://riskofrain2.wiki.gg/wiki/Grovetender , https://riskofrain2.wiki.gg/wiki/Mithrix , https://riskofrain2.wiki.gg/wiki/Difficulty
- DRG: https://deeprockgalactic.wiki.gg/wiki/Glyphid_Dreadnought_Hiveguard , https://deeprockgalactic.wiki.gg/wiki/Cave_Leech
- Gungeon cap: https://enterthegungeon.wiki.gg/wiki/Bosses ; Isaac: https://bindingofisaacrebirth.wiki.gg/wiki/Damage_Scaling
- Elden Ring: https://eldenring.wiki.gg/wiki/Multiplayer_Correction ; Terraria: https://terraria.wiki.gg/wiki/Expert_Mode
- FFXIV: https://ffxiv.consolegameswiki.com/wiki/Common_mechanics_and_markers , https://consolegameswiki.com/wiki/Knockback , https://consolegameswiki.com/wiki/Gaze
- WoW enrage: https://warcraft.wiki.gg/wiki/Enrage_(boss)
- Minecraft: https://minecraft.wiki/w/Warden , https://minecraft.wiki/w/Options
- Accessibility: https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/118 , https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/117 , https://gameaccessibilityguidelines.com/full-list/
- Reaction paper: https://pmc.ncbi.nlm.nih.gov/articles/PMC4456887
- Bullet hell: https://en.wikipedia.org/wiki/Bullet_hell

Search-snippet only [R]: Hiveguard Steam threads (https://steamcommunity.com/app/548430/discussions/1/3464976518719749406), DirectRT study (https://pmc.ncbi.nlm.nih.gov/articles/PMC3364445 was listed; attribution unconfirmed), GW2 (https://wiki.guildwars2.com/wiki/Defiance_bar fetch was refused; https://www.guildwars2.com/en/news/meet-the-wyvern-in-guildwars2-heartofthorns/), MHW (https://monsterhunterworld.wiki.fextralife.com/Multiplayer), Dead Space tentacle (https://deadspace.fandom.com/wiki/Tentacle), Vampire Survivors (https://vampire-survivors.fandom.com/wiki/The_Reaper), Hades (https://gamespot.com/articles/hades-changes-what-it-means-to-be-a-roguelike/1100-6483420/ among results), ESO shield complaints (https://forums.elderscrollsonline.com/en/discussion/comment/8213036).

Not reachable or truncated, so not used as evidence: L4D Smoker wiki numbers, Cuphead transcript, Saros colour article, Tomb Raider fairness article, Nightreign grab article, Bugnet telegraph guide.
