# Boss Revamp Plan 

Three new bosses for waves 10, 20 and 25, built from eleven abilities. Every boss changes mode at fixed health points and calls a wave of enemies at almost every change. Shield, Strike and Pull are all in, along with eight new abilities that won out of thirty.  

**What you need to know first** 
 
- **Bosses have far too little health.** On paper, before the change noted below, an average duo firing nonstop kills them in 10, 13 and 6 seconds. No ability matters in a 6-second fight, so the plan raises health to 9,000, 68,000 and 236,000 for a duo and stops damage from skipping a mode. 
- **Strike has to hurt by share of health.** At a flat 75 damage, a wave 25 duo beat the new final boss 84% of the time on sight in simulation. With a floor of about two thirds of max health (armor reduces it), that falls to 21%. One hit frightens, two kill, and one never kills from full. 
- **The Pull has to grow with part of your speed.** The fastest builds reach about 339 px/s and would walk straight out of it. 
- **Dying at wave 25 costs a 20-wave replay.** These bosses are meant to beat you the first time, so a Boss Rehearsal mode ships in version 1.  

**Measured before the stronger-mobs change.** While this plan was being written, another session gave current bosses 1.6 to 2.4 times the health (3,840 / 14,000 / 15,600), cut bounties 40% and steepened the wave curve, all uncommitted. By health alone, today's kill times become roughly 16, 25 and 14 s, still far too short. Lower bounties will also lower player damage, so measure again before locking boss health, bounties or strain. 

Nothing here is built or playtested. Strain and damage figures come from your own simulator. Fight win rates come from a separate simulation whose dodge and learning rates were assumed, then adjusted towards the targets, so treat them as starting points.    

## The three bosses 

Wave 10 teaches your body: leave rings and choose targets. Wave 20 teaches nerve and sound. Wave 25 turns your own history against you. The boss name Warden is already used by a pet, so all three get new names. 

**Shared rules.** Modes lock in once reached. Damage past a mode's threshold is discarded. Each mode lasts at least 6 seconds. Only one major ability runs at a time, with a 2.5 second gap (1.5 to 2 in the last mode). Abilities come from a shuffled bag, so the order differs each run and never repeats back to back. "Vulnerable" always means +50% damage. 

### The Foster

Wave 10 · 9,000 HP for a duo · 75 to 100 seconds · amber · signature: Supper 

A motherly thing that feeds every stray monster, and you are in her house. Wide, low and hunched in a patched apron, with seven glowing sacs that empty as she calls her young, and two ladle arms. 

| Mode | Health | Abilities | Wave called as the mode ends |
| --- | --- | --- | --- |
 | **Welcome** | 100 to 75% | Chase and bite, Strike (R 240) | 12 swarmers from both sides, Shield opens |
 | **Dinner** | 75 to 50% | Shield first, then Strike and Supper | 12 grunts marching in a line with one gap |
 | **Seconds** | 50 to 25% | Supper with two heavy courses, Strike | Her sacs burst: 10 swarmers |
 | **Empty Nest** | 25 to 0% | Short Shield, then Runaway Heart | 4 splitlings each time the heart runs |
 

**The oh-no moment:** the shield shatters, she sits down to eat, and the nearest living thing is the Tank you ignored. **The ending:** when the heart stops, the surviving swarmers crawl to her and lie down. No music. 

### The Listener

Wave 20 · 68,000 HP for a duo · 120 to 150 seconds · bone and teal · signature: The Click 

The outpost's old alarm, blind and still on duty. Tall and faceless, with two enormous cone ears in a V, ankle chains and a bell for a mouth. It hunts by sound. 

| Mode | Health | Abilities | Wave called as the mode ends |
| --- | --- | --- | --- |
 | **On Duty** | 100 to 80% | Bolt fans, Strike (R 270), The Click with one dash | 5 shooters |
 | **Breath** | 80 to 58% | Pull at strength 0.85 (base-speed players can always walk out), Strike | 8 runners |
 | **Lockdown** | 58 to 38% | Rotating Shield, Hold Your Fire, The Click | 2 supports and 6 grunts |
 | **Lights Out** | 38 to 18% | Blackout with Strike, then a full-strength Pull as the lights return | 8 glowing-eyed runners |
 | **It Can Hear You** | 18 to 0% | Click, Halo Strike, Pull. At 8%: one Pull in the dark | None. Silence. |
 

**The oh-no moment:** the first inhale. The bell stops swinging and the dust on the floor starts to move. **The ending:** at 5% it stops and rings an alarm that nobody answers. 

### The Understudy

Wave 25 · 236,000 HP for a duo · 180 to 240 seconds · deep red and white · signature: Late Self 

An actor that watched every wave from the dark. Thin, with a split cloak, a broken crown and floating half-masks. It wears the Foster's face, then the Listener's bell, then yours. A play in five acts. 

| Mode | Health | Abilities | Wave called as the mode ends |
| --- | --- | --- | --- |
 | **I Prologue** | 100 to 82% | Foster mask: Strike (R 280), one short Supper | 10 grunts in formation |
 | **II The Trick** | 82 to 62% | Shell Game, Strike | 14 swarmers |
 | **III The Wires** | 62 to 42% | Live Wire, then the Hollow Shield (shield with a weak pull) | 3 supports, the Listener mask falls |
 | **IV The Mirror** | 42 to 18% | Late Self with Strike, one Click, one weak Pull (0.85) | Every enemy dies. Quiet. |
 | **V Encore** | 18 to 0% | Encore (the floor plays a song, then strikes in that order), Pull at 1.2, Late Self. At 6% it bows: one giant Strike, R 340, 2.4 s | None |
 

**The oh-no moment:** a bell tolls and your team sees its own ghosts start walking. **The ending:** the last mask falls, showing the face of whoever went down most. Act V adds no new mechanic; it tests what you learned. 

The weak Pull in act IV was added after the simulations, because few simulated teams reached act V. Its effect on the win rate is not measured.   

## Your three ideas, finished  

### Shield

The boss plants itself. Hexagonal glass plates assemble over 1.2 s, two mouths open on opposite sides, and easy enemies pour out until the shield breaks.
 
- **Shield HP (duo):** 2,100 / 7,000 / 18,000, about 8 s of undisturbed fire. Expect 13 to 22 s in practice. 
- **Swarm:** 4 every 2.5 s for a duo, 20% faster every 8 s, at most 8 + 3 per player alive, never over 32. 
- **Break:** glass burst, enemies pushed back and at half health, boss Vulnerable 4 s. 
- **No stalemate:** the shield takes double damage after 40 s and falls by 60 s. 
- **Wave 20:** two gaps rotate around it. **Wave 25:** it drags you in weakly while it is up. 
- Pets do half damage to it. Enemies the boss calls stop paying after the first 12 per fight. 

### Strike

The floor fills with blue light from the rim inward. Three drum beats. Then at 1.6 s every sound disappears. At 2.0 s blue lightning leaves the boss and forks to everyone inside.
 
- **Radius:** 240 / 270 / 280 px. **Warning:** 2.0 s, never shorter. 
- **Damage:** the larger of 45 / 60 / 75 and 70 / 64 / 69% of max health. Armor reduces the share. 
- **Cooldown:** 10 / 8 / 7 s. The boss is rooted. 
- **Fair?** Escaping R 280 from touching the boss takes 1.54 s including reaction and lag. In the lab, starting to move 0.9 s in still cleared R 270 by 32 px. 
- **Halo (wave 20):** safe inside 135 px, deadly outside. **Encore (wave 25):** four wedges light in order, then strike in that order. 
- 4+ players: a second, smaller strike on up to half the team. 

### Pull

Two seconds of inhale with no force. Then four seconds in which everyone within 430 px is dragged in. Touch the boss and you are devoured.
 
- **Speed:** 80 px/s at the rim, 250 at the mouth, times the boss's strength. 
- **Point of no return:** a ring of teeth. 113 px at strength 1.0 and 171 px at 1.2 for base speed. 
- **Devoured:** you go down at once and are spat out 240 px away so friends can revive you. 
- **Fair?** The inhale alone lets someone touching the boss walk to 381 px. Dying takes inattention or greed. Seraphim saves once and moves you clear. 
- **Rescue:** enough team damage snaps it shut early (2,500 / 5,500 for a duo). 
- **Fast builds:** pull grows with 70% of bonus speed, and each player sees their own ring. **Solo:** one mercy at wave 20. 
- Bonus damage within 300 px rewards the brave, 3 s at most. 

| Pull at strength 1.0, base speed 220 | 430 px | 350 | 300 | 250 | 200 | 160 | 130 | 112 | 80 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Pull, px/s | 80 | 98 | 117 | 140 | 167 | 190 | 209 | 221 | 243 |
| Your speed walking out | 140 | 122 | 103 | 80 | 53 | 30 | 11 | -1 | -23 |
   

## The other eight abilities 

| Ability | What happens | How you beat it | Key numbers |
| --- | --- | --- | --- |
 | **The Click** / Listener | It stands blind, listening. The next player to reload gets charged. Your own reload becomes the loudest sound in the game. | Reload on purpose in front of a wall and sidestep. It knocks itself out. | 1.0 s warning, dash 620 px/s, 60/70 damage, stun 3.5 s. Silent for 4 s? It charges whoever fired most. |
 | **Late Self** / Understudy | A ghost of you walks exactly the path you walked 3.5 s ago and hurts whoever it touches. | Wide loops. Never retrace your steps. Standing still lets it catch up with you. | 12 s, up to 4 ghosts, 35 damage and Dizzy. A 3.0 s revive just fits. |
 | **Shell Game** / Understudy | It hides in one of three domes, which visibly shuffle while 8 swarmers harass you. | Watch, agree, shoot one. Right: stunned 4 s. Wrong: a burst and a swarm. | 4 swaps of 0.9 s, 5 s to pick, 35 damage in R 140 |
 | **Supper** / Foster | She lays a table, then eats the nearest living enemy and gains its trick for 20 s. A thread shows who is on the menu. | Kill the bad dish and spare a Grunt, or clear the plate so she starves. | Tank: 30% tougher. Bomber: Strikes drop bombs. Grunt: nothing. Empty: stun 3 s. |
 | **Runaway Heart** / Foster | Her heart leaps out and runs. The body rampages blind and cannot be hurt. | Some hunt the heart, one leads the body away with noise. | Heart 170 px/s, 14 s chase, 25% extra damage. 4+ players: more hearts. |
 | **Hold Your Fire** / Listener | It swallows bullets for 3 s, taking extra damage, then spits each player's own damage back at them. | Fire only as much as you can dodge. | +40% damage while open, up to 15 bolts each, 16 damage a bolt |
 | **Blackout** / Listener | The lights fail. You see 200 px. It hunts the loudest shooter, and every muzzle flash lights the room. | Take turns being loud: flash, move, hush. | 12 s, bite 40 plus Dread. Warnings stay fully lit. |
 | **Live Wire** / Understudy, first to cut | Pairs are tied by a wire. Too slack or too long hurts both. A taut wire cuts every enemy it crosses. | Hold about 300 px apart and sweep the room together. | 12 s, safe 160 to 440 px, 30 per 0.25 s to enemies |
 

Solo players get a variant of each: a stake instead of a wire partner, smaller add waves, fewer dashes, longer sight. Radii and warnings never change with team size. Timelines, dodge checks and fixes for each trick players will try are in the ideas report.   

## How 30 ideas became 8 

**Round 1** cut 12 that failed one of five gates: readable, fair at 160 ms, works solo, buildable, not annoying. **Round 2** scored 18 on fun, originality, fear, teamwork, readability and cost; 12 survived. **Round 3** asked whether you would tell a friend about it. 

- Blackout: IN
- Collection Day: round 3
- Live Wire: IN
- Grudge: round 2
- Hold Your Fire: IN
- Stare Down: round 2
- Petnapping: round 3
- Long Hand: round 1, unfair at range
- Vertigo: round 1, steals control
- Shell Game: IN
- Supper: IN
- Open Vault: round 1, griefing
- Call and Response: became Encore
- Hot Coal: first reserve
- Headstones: round 2
- Interpose: round 1, unfair solo
- Tinnitus: round 1, nothing to do
- False Alarm: round 2, poisons trust
- Wallbreaker: round 1, cannot rebuild the map
- Runaway Heart: IN
- The Click: IN
- Rag Doll: round 1, steals control
- Homecoming: round 2
- Procession: became an add wave
- Late Self: IN
- Dead Man’s Vote: round 1, unreadable
- Pylons: round 1, a chore
- Frost Breath: round 1, slows near death
- Lighthouse: round 1, weaker Blackout
- Judas Coin: round 1, rewards betrayal   

## Inspiration 

The research covers 25 mechanics. We take how they work and never names, characters, art or exact fights. 

| Source | Why it works | What we took |
| --- | --- | --- |
 | Deep Rock Galactic, Hiveguard | Adds, objective and payoff in one loop; a gate stops you skipping | Shield with a payoff, locked modes |
 | Risk of Rain 2, Wandering Vagrant | One huge verb: leave. The growing light is the clock | Strike's light and count-in |
 | Risk of Rain 2, Clay Dunestrider | Danger graded by distance; a long cooldown keeps it an event | Pull's speed curve and 22 s cooldown |
 | Deep Rock Galactic, Cave Leech | Dread you can hear; teammates are the cure | Team rescue |
 | Left 4 Dead | Fear of separation, and someone gets to be the hero | Rescue gauge, breathing room between peaks |
 | Minecraft, darkness and potion effects | Losing sight makes sound matter; heartbeat as a distance meter | Blackout, Dread, heartbeat, effect icons |
 | Final Fantasy XIV telegraphs | The same shape always means the same rule | Fixed danger shapes, inward arrows for Pull |
 | Destiny 2 shields | Players dislike immune waiting | Shield always takes damage |
 | World of Warcraft enrage | Ends stalls, but hard timers punish weak teams | Soft enrage only |
 

A combat designer's published advice puts most warnings at 1 to 1.5 s, and says players start counting past 2 s. Strike leans into that with audible beats. The research report links its sources and marks what came only from search snippets.   

## Look 

The direction is stage light on concrete: thick outlines and flat fills that sit beside your current sprites, then one light source that shows what matters. 

**The floor has to dim during boss fights.** Today's pale floor gives Strike blue only 1.1 to 1.4:1 contrast. Dimming the floor to 38/42/50% raises it to 4.6 to 5.3:1 without darkening players or bullets. The lab has a switch to compare. 
- #5CCBFF Strike blue, used only by Strike and its aftermath
- #C9A6FF Pull lilac on near-black, used only for death
- #D8ECF0 Shield glass
- #FFD34D Vulnerable gold
- #FF5A36 Other danger
- #FFC94A Safe 

Shape backs up every color. Strike has a solid ring with outward arrows and fills toward the middle. Pull has a dashed ring with inward arrows and turning teeth. Pet arcs and hexes already use blue and violet, so they get a small recolor during boss fights. 

### The lightning, frame by frame 

| Time | You see | You hear |
| --- | --- | --- |
 | -0.6 s | One slow step toward the nearest player, then it plants | A boot, a low creak |
 | 0.0 | The outline appears, the floor goes deep blue, a clock arc starts | Tom and bell, a riser begins |
 | 0.8, 1.5 | Beat rings. Crackle climbs the boss as light creeps inward | Bell, a note higher each time |
 | **1.6** | The rim turns white. The world loses its color. Crackle freezes in mid-air | **Everything stops** |
 | **2.0** | A trunk of lightning forks to each player inside, flickering between two shapes | Crack, thunder, one sad bell |
 | 2.0 to 3.05 | Blue afterimage, 110 rising embers, a scorch that glows and stays 9 s | Rumble for 2.8 s |
 

**Recipe:** midpoint displacement (14% of length, times 0.54 per level), branches three deep, and three additive passes: wide deep blue, mid blue, thin white. It needs no art files. **Pull** warps only the floor, so no body is ever drawn somewhere it isn't, with 190 spiral streaks and two rings of teeth. **Shield** is about 90 hex plates on a dome, with ripples per hit, cracks at 75, 50 and 25%, and up to 270 glass shards. 

**Intros** run 3.4 s the first time and 1.4 s on a retry. The floor dims, three signature sounds each light the boss, it unfolds, and a name card appears. Players keep control and nobody can be hurt. Each boss has its own 1.6 s mode change and a 3.6 to 5 s death. 

**Budget:** 2.5 ms GPU and 1.0 ms CPU at peak on a GTX 1650 class card, 600 particles, nothing when idle. These are estimates. Fake bloom works with no project setting changes. Real HDR glow stays an optional setting, because it would change how the whole game blends.   

## Screen effects on players 

Effects change what you see and hear and never your controls, aim or speed. Danger outlines, the HUD and teammate tags always draw above them. Each shows a round icon with a shrinking timer, and repeats of the same kind are blocked for 6 s. 

| Effect | Cause | What it does | Length | Comfort option |
| --- | --- | --- | --- | --- |
 | **Blackout** | Listener darkens the arena | Blind past 200 px. Muzzle flashes light 320 px for an instant | 12 s | Sight 350 px, brighter floor |
 | **Dread** | Bitten in the dark | Red vignette at 180 px that beats with your heart | 3 s | Slider |
 | **Dizzy** | Touched your own ghost | Swaying double vision, detuned sound, cursor area stays clear | 1.5 s | Icon and vignette only |
 | **Static** | Struck by lightning | Noise and tearing at the screen edges | 1.5 s | Frozen pattern, weaker |
 | **Shock** | The moment you are struck | Color split at the edges | 0.35 s | Weaker |
 | **Pull smear** | Near the mouth | Slow zoom, lilac edges, heartbeat 56 to 150 a minute, muffled world | Live | Slider, zoom off |
 | **Devoured** | Touched the mouth | Two jaws close across your screen, silence, then a clack | Until spat out | A fade |
 | **Deafened** | The bell, The Click | Muffled world; boss warnings stay clear | 2 s | Keep full sound |
 | **Marked** | It is hunting you | Brackets around you and pulsing edges | While true | Always on |
 | **Full** | The Foster's spilled soup | Drops slide down the screen edges | 2 s | Can turn off |
 

**Photosensitivity:** at most one full-screen brightness change over 10% per second, no full-screen flicker, and lightning restrikes stay thin. Settings cover reduced flash, effect strength, shake, darkness, high-contrast danger and captions. Captured footage goes through a flash checker before release.   

## Sound 
 
- **Silence is the signature.** Music, world and UI drop away in 60 ms at 1.6 s of every Strike and slam back with the thunder. 
- **Buses:** Music, World (guns, adds), Boss cues and UI. Boss cues are never muffled and push the music down. The game has none today, so this is an early step. It overlaps the open settings issue (49). 
- **Music:** five stems per boss at 96, 104 and 112 BPM, one added per mode. Blackout leaves one string. Version 1 ships two synthesized stems; the rest have to be composed. 
- **Sources:** one script we own bakes most cues. Others come from CC0 packs. The repo is public, so audio whose license bars redistribution must stay out. The existing Pixabay files deserve the same license check. 
- **Mixing:** limits on add sounds, and priority runs Pull, Strike, shield break, your own hurt, guns, adds. 
- **Every sound has a picture:** captions, floor ripples for footsteps, a rim pulse for the heartbeat.   

## Balance and strain 

Health is target fight length times team damage times the share of time a team really shoots (about 35%). Team boss damage grows about in step with player count, so bosses get their own scaling, fixed when they spawn. 

| Boss health by players | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | Same slot, before |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Foster** | 5,400 | 9,000 | 12,330 | 18,000 | 22,500 | 27,000 | 31,500 | 36,000 | 2,400 |
| **Listener** | 40,800 | 68,000 | 93,160 | 136,000 | 170,000 | 204,000 | 238,000 | 272,000 | 7,000 |
| **Understudy** | 89,680 | 236,000 | 283,200 | 483,800 | 590,000 | 696,200 | 814,200 | 920,400 | 6,500 |
 

### Against the targets 

| Average duo | Target win rate, first to fifth attempt | Simulated | Fight length | Downs, first sight |
| --- | --- | --- | --- | --- |
| **Foster** | 65% to 85% | 76% to 92% | 89 s | 1.4 |
| **Listener** | 35-40% to 65% | 42% to 73% | 148 s | 4.4 |
| **Understudy** | 20-25% to 50% | 21% to 62% | 206 s | 5.1 |
 

- **Misses:** the Foster is about 11 points too easy on first sight, all three are learned 7 to 12 points too fast, and solo Understudy is 19 points harder than duo once learned. Two new players almost never beat the Foster (3% to 7%). 
- **Sensitivity:** if real dodging or damage differs from the guesses, results move 20 to 40 points. About 30 recorded fights per boss would settle that. 
- **Builds differ 58 times** in boss damage at wave 25 (291 to 16,995 per second). No health number fits both. The locked modes do most of the work: eight expert Leviathan players still need 79 s. 
- **Revive fatigue** (boss waves only): bleed-out shortens by 4 s each time you go down, and after the team's third revive each one takes 1 s longer. Foster revives return 50% health. Without it, big teams revive forever. 

### How bosses enter the strain score 

- No new strain axis. One would change the network format for three waves.
- Toughness counts boss health against a planned fight length. Melee and Ranged count each ability's expected hits. Pressure and Sustain count called waves.
- Teams get one new number, single-target damage, since crowd damage misjudges bosses.
- Target readings for an average duo: -16 at wave 10, +10 at 20, +20 at 25.
- **Order:** bosses first, tuned to today's power. Then the power pass, measure damage again, reset boss health with the formula, and refit the curve last. Closing the whole gap with the old curve needed 400 enemies at wave 24; the new curve has not been measured here. 

**Nightmare option:** 25% more health, heavier hits, 20% shorter gaps. An average duo wins 51%, 17% and 5% on sight. **Soft enrage:** past 1.5 times the target length, gaps shrink 10% every 20 s, down to 60%. Warnings never shrink.   

## Exploits closed 

| Trick | What we found | Fix |
| --- | --- | --- |
 | **Bursting past a mode** | Strongest builds skip content | Damage clamps at each mode, 6 s minimum, the running ability always finishes |
 | **Arcanist Tempest** | 4% of boss max health a cast; 8.2% a second with eight | Cap each hit at 0.5% of the current mode's health |
 | **Warden outlasting** | A planned Warden duo wins 92% or more when a timer slowly kills the boss | No timed boss bleed. Past twice the target length, pet and Path healing fades (untested) |
 | **Leviathan stacking** | A long shield gives about 35 permanent stacks | Only the first 12 called enemies count for any reward |
 | **Banker jackpot** | Pays 3,120 extra from the Understudy | Bosses and called enemies excluded |
 | **Hex plus Vulnerable** | Multiplies to 2.03 | Total damage taken capped at 2.0 |
 | **Same stun forever** | One bait wall, repeated | Each method gives 100%, then 60%, then 40% per mode |
 | **Last-hit bounty** | One player takes it all, and it is lost if the killer has left | Shared equally, always paid (310 / 1,000 / 1,560 before the 40% bounty cut) |
   

## Blind spots found 
 
- **The enemy script has no room.** It is at 15 of 15 allowed links. The boss is a separate node beside the enemy, so the old bosses keep working. 
- **Hits don't say what caused them.** Pets, guns and procs look identical, so rules like "pets do half to the shield" need a hit-origin value at 17 call sites. 
- **Boss health is a 16-bit number on the network.** Two bosses pass its limit. Health is sent in units, which costs no bytes. 
- **A rooted boss can be moved** by the Arcanist rune, knockback and players walking into it. 
- **Map markers can't host the Pull.** The Pit's best marker has too little room, and the Pit can never host strength 1.2. The boss scans for an open spot and weakens the Pull to fit. 
- **Modifiers stack on bosses.** At wave 25 a boss can get three. Tough alone turns 240 s into 336 s. On the boss they are capped: at most 15% more health and speed, Armored takes off 15%, Regenerating is off. Boss waves keep about 12 filler enemies, inside the limit of 40. 
- **A dropped player can't return at wave 25.** There is no break to rejoin in. This needs the open rejoin issue (46). 
- **The Path's dodge bonus does nothing in matches.** Only the simulator reads it. That is an existing bug, separate from this work. 
- **Uncommitted change:** `project.godot` has lost its two viewport size lines. Restore them before the strain work lands. 
- **Hitstop must never slow the engine clock,** since the clock drives the network. Only drawings freeze. 

### Learning without frustration 

| Feature | When | What it does |
| --- | --- | --- |
 | **Boss Rehearsal** | v1 | Fight any boss from the menu with set credits and Cores |
 | **Death recap** | v1 | "Pull. Walk away during the inhale." One cause, one verb |
 | **Boss bar** | v1 | Mode pips, health ticks, shield, cast bar, Vulnerable timer, dish |
 | **Hints** | v1 | One line in the forecast, one tip the first time you see an ability |
 | **Edge warnings** | v1 | Arrows when a ring runs off your screen |
 | **Best times and awards** | v1 | Win screen with time, devours and silly awards |
 | **Paid retry at the boss** | v1.5 | Twice per run |
 | **Mutations, two optional bosses, journal** | v2 | Seeded twists, the Pawnbroker (steals pets and credits), the Choir (memory) |
 

**Bots** get one published list of danger zones and six orders: leave, stay out, focus, hold fire, bait, keep distance. They never need code per boss. Whether one human and three bots can win is unknown; the test is ten automated runs per boss. **40 edge cases** are resolved in the blind-spot report, including leaving while devoured, two bosses at once, a boss stuck in a wall and the boss dying in mid-cast.   

## How it is built 

| Part | Runs on | Job |
| --- | --- | --- |
 | **Act machine** | Host, pure rules | Modes, gates, minimum time, enrage, shuffled bag |
 | **Boss director** | Host | Owns the machine, runs one ability at a time, publishes it |
 | **Ability data and runner** | Host | Numbers in a resource; a small script that decides hits |
 | **Boss stage and presenters** | Everyone | Draw and play sound from the announced start time |
 | **Force fields** | Everyone | Pull as a pure function of position and tick inside player movement |
 | **Damage gate** | Host | Clamps, shield, origin rules, caps |
 | **Screen effects** | Your screen | One shader, timers, immunity, settings |
 

- **Network:** one reliable event per cast (26 to 32 bytes), under 1 KB/s per player. Late joiners ask for the current state. 
- **Pull and lag:** host and owner evaluate the same field for the same command, so it is designed not to rubber-band. The host clamps command timestamps to stop cheating, early snap-shut is announced 0.30 s ahead, and enemy knockback toward the mouth is removed during a Pull. 
- **Strike and lag:** the host judges each player on that player's own timeline. 
- **Accepted:** a modified client can see through Blackout and the Shell Game. 
- **Tests:** rule tests for every class, replay tests for the Pull, and a new smoke scenario at 160 ms with 5% loss where a scripted escape must survive 20 of 20. Launch flags `--boss --act --seed --god` make iteration quick.   

## Delivery plan 

One issue, branch and pull request each. "Both" means Alex and Yusuf review. The first playable target is the wave 10 boss with Strike and Shield. 

| PR | What | Size | Review | Needs | Done when |
| --- | --- | --- | --- | --- | --- |
| 0 | Land the strain and stronger-mobs work; restore project.godot; re-run the damage probe | S | One | - | Tests and -Changed pass |
| 1 | Audio buses and comfort settings (part of issue 49) | M | Both | - | Settings save |
| 2 | Boss payout and displacement fixes | S | One | - | Killer who left still pays; rooted boss stays put |
| 3 | Hit origin and damage filter | M | Both | - | Origin table tested |
| 4 | Health units, per-player scale, shared bounty | M | Both | 2, 3 | 150,000 HP survives the network |
| 5 | Act machine, bag, damage gate (pure rules) | M | One | 3 | Rule tests |
| 6 | Director, stage, events, debug flags | L | Both | 4, 5 | Late joiner sees the fight |
| 7 | Arena dimming, danger layer, pet recolor | M | Both | - | Warnings read on all maps |
| 8 | Strike, full look and sound | L | One | 1, 6, 7 | Scripted escape survives 20 of 20 |
| 9 | Bot danger zones and orders | M | One | 6 | Bots leave rings |
| 10 | Shield and called waves | L | One | 6, 7 | No deadlock, no farming |
| 11 | Foster slice: Strike, Shield, boss bar, recap, intro | L | Both | 8, 9, 10 | Playable wave 10 |
| G1 | Gate 1: two-human playtest. Strike rated fair 4 of 5. If two reworks fail, widen the safe margin | - | Humans | - | STOP here |
| 12 | Predicted force fields | L | Both | 6, PR 224 | Replay tests; error under 8 px |
| 13 | Pull: devour, rescue, spit out, mercy | L | Both | 12 | New smoke scenario clean at 160 ms |
| 14 | Screen effects system | M | Both | 1, 7 | Immunity and layer tests |
| 15 | Boss Rehearsal menu, best times | M | One | 11 | Start any boss from the menu |
| 16 | The Click, Hold Your Fire, rotating Shield | L | One | 10 | Hit tests |
| 17 | Blackout | M | One | 14 | Warnings above darkness |
| 18 | Listener: look, data, intro, Halo | L | One | 13, 16, 17 | Playable wave 20 |
| G2 | Gate 2: Pull clean under lag. If error stays over 12 px for two weeks, ship a single deadly ring | - | Humans | - | STOP here |
| 19 | Supper and Runaway Heart | L | One | 11 | Foster complete |
| 20 | Late Self | M | One | 11 | Path recorder tests |
| 21 | Shell Game, Encore | L | One | 11 | Every screen shows the same shuffle |
| 22 | Understudy: look, data, intro | L | One | 13, 16, 19, 20, 21 | Playable wave 25 |
| G3 | Gate 3: an average duo wipes 2 to 4 times in Rehearsal, then wins | - | Humans | - | STOP here |
| 23 | Live Wire (first cut) | L | One | 22 | Band tests |
| 24 | Modifier caps, filler cap, revive fatigue, boss strain scoring | M | Both | 11 | Wave reports before and after |
| 25 | Music stems, deaths, mode changes | L | One | 18, 22 | Flash check passes |
| 26 | After the power pass: measure, reset health, refit, soak, docs | M | Both | All | Reports and soak |
| G4 | Gate 4: a full run, strain at wave 25 within 3 of +20, soak passes. Then delete the old bosses | - | Humans | - | STOP here |
 

**Effort:** 30 to 45 developer-days for systems and gameplay, with the first playable boss in 10 to 14. Add roughly 10 to 15 for looks, sound and intros. Composed music is extra. These are guesses; the Pull work could take twice as long. 

**If it slips,** cut in this order: Live Wire, multiple hearts, rare dishes, Encore, Hollow Shield, Blackout. Never cut locked modes, Shield, Strike, Pull, The Click, Late Self, Rehearsal or the recap. One line of data per boss brings an old one back until Gate 4.   

## Risks 

| Risk | First sign | Response |
| --- | --- | --- |
 | **Pull jumps or rubber-bands** | Prediction error over 12 px after two weeks | Ship Pull as a single deadly ring |
 | **Player power invalidates the tuning** | Fights under 60% of target length | Measure damage again and reset health by formula |
 | **Too much scope** | Gate 2 slips | Cut list |
 | **Screen too busy with 8 players and 40 enemies** | "I couldn't see" | Danger layer on top, filler cap, quieter adds |
 | **Replaying 20 waves kills the fun** | Quitting after a wipe | Rehearsal in v1, retry next |
 | **Bots throw the fight** | Gate runs fail | Tune bot skill and leave the boss rules alone |
 | **Music and sound arrive late** | Audio PR slips | Shapes carry meaning; two synth stems |
 | **New weapon slots collide** | Conflicts with alecvs3/gun-game-wave-thing#224 | Merge it before the Pull |
   

## Your decisions 

The plan assumes the recommended answer to each. 

| Question | Recommended | Otherwise |
| --- | --- | --- |
 | **May Strike take a share of max health?** | Yes, about two thirds, reduced by armor | Flat damage: the final boss is beaten 84% of the time on sight |
 | **Does Pull contact down you or kill you outright?** | Downs you, friends can revive | Outright death: scarier, but at wave 25 you watch the rest |
 | **Should speed builds resist the Pull?** | Partly (pull grows with 70% of bonus speed) | At 50%, strength 1.0 has no point of no return above about 295 px/s |
 | **How do players retry?** | Rehearsal now, paid retry later | Nothing: every attempt costs the waves before it |
 | **Modifiers on the boss?** | Capped | Full strength swings boss health about 2 times by luck |
 | **Foster difficulty?** | As planned; two new players will usually lose | Softened: new players win 12% to 34%, average duos 97% |
 | **Rejoin at wave 25?** | Return downed but revivable (needs issue 46) | Spectate to the end |
 | **Maps?** | Tune on Test Arena; others pass with weaker Pulls | Test Arena only |
