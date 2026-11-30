> Written BEFORE the final decisions. Where this differs from `docs/boss_plan/PLAN.md` or `docs/boss_plan/DECISIONS.md`, those win. All measurements predate the stronger-mobs change.

# Boss look, sound and screen effects

Evidence: **[R]** read in the repo; **[D]** read on docs.godotengine.org or the cited licence page today; **[K]** known, not checked; **[M]** run in `mockups.html`. Nothing was run in Godot. Timings and radii follow 3_LOCKED. Everything here is drawing/audio: it decides nothing.

## 0. Five findings that shape the plan

1. **The floor is too bright for any of this.** `floor_concrete.png` averages #9BBFC1; with each map's tint it is #8EABA5 (Outpost), #83A8B7 (Pit), #9BBFC1 (Test). Strike blue on it has 1.1-1.4:1 contrast (a warning needs 3:1), and additive light turns to milk. **Dim the arena during boss fights** (§1.2): the same blue becomes 4.6-5.3:1. The lab's "Today's bright floor" switch shows the difference.
2. **Nothing owns blue or violet today.** Pet `ARC`, `RUNE`, `TEMPEST_WARNING` are pale blue and `HEX` is violet [R]. The "reserved" promise needs the small recolour in §1.3.
3. **`main.tscn` has one CanvasLayer (`UI`, layer 1)** [R]. "Danger drawings above screen effects" needs layers (§4.1): one line in `main.tscn`, so both reviewers.
4. **The repo is public** (checked with `gh`). Sonniss GDC audio may ship inside a game, but its files may not be redistributed as sound effects [D]; committing them publicly is exactly that. **CC0 or our own synthesis only.** The existing Pixabay files deserve the same look.
5. **Hitstop must not use `Engine.time_scale`**: it would slow simulation and prediction. Freeze only VFX clocks and camera shake.

Wording changes asked of the ideas doc: Strike fill "cyan-violet" becomes cyan-blue; Understudy's "blue cracks" are charcoal and go blue only during Strike; Live Wire is brass, not blue; Shield's "cold blue" is colourless glass ice. Blackout (12 s) is an arena state, not a 1.5-4 s player effect.

## 1. Art direction

**"Stage light on concrete."** Thick dark outlines and flat-plus-one-gradient fills (it must sit beside Kenney sprites), then one light source that tells you what matters. Players and telegraphs are the brightest things; bosses are mid-value with one glowing identity part; everything else recedes.

### 1.1 Palette
| Use | Core | Mid | Deep | Rule |
|---|---|---|---|---|
| **Strike** (reserved) | #F2FBFF | #5CCBFF | #061E42 | Only Strike, its scorch, and Static |
| **Pull death** (reserved) | #F3E8FF teeth | #C9A6FF ring | #05010A void, #5A1FB8 arms | Only Pull |
| **Shield** | #FFFFFF | #D8ECF0 | #5B7278 | Low saturation: glass, not blue |
| **Vulnerable** | #FFFFFF cracked rim | #FFD34D | - | White + gold: "hit it" |
| Ordinary danger | #FFE0C2 | #FF5A36 | #5A1208 | Bites, lanes, bursts |
| **Safe** | #FFF4CE | #FFC94A | - | Halo core |
| Foster | #FFE9B8 | #F0A23C | #3A1A10 | + apron #CDB48C |
| Listener | #FFFDF2 bone | #2BC4B0 | #565D5C | + verdigris #7C9A7E |
| Understudy | #F7F3EA mask | #8E1526 | #2A060D | + gilt #E8C26A |

Measured on the dimmed Outpost floor (#354752): #EAF9FF 9.0:1, #E9D5FF 7.1, #FFC94A 6.3, #5CCBFF 5.3, #FF5A36 3.1, #B06CFF 3.0, #8E1526 1.05. So Pull rings use the **pale** lilac (deep violet is fill only), and Understudy needs a 3.5 px #0B0706 outline, gilt hem and white mask.

### 1.2 Arena dimming
On boss intro tween the **floor node's** `modulate` to (0.38, 0.42, 0.50) over 1.2 s, walls to 0.55, and back over 2.0 s on death. Not `CanvasModulate`: it would dim bodies and bullets too. Level exposes `set_floor_mood(color, seconds)` with exported `floor_root` and `walls_root`; every peer drives it from the boss's presence. The mood colour leans 10% toward the boss tint.

### 1.3 Shape language (works without colour)
| Meaning | Edge | Motion | Arrows |
|---|---|---|---|
| Strike: leave by T | solid 3.5 px on 8 px dark under-stroke, clock arc filling clockwise from 12 | fill creeps **rim to centre** | 24 **outward** chevrons outside the ring |
| Pull: death inside | **dashed** 26/10 | everything moves inward and turns | 30 **inward** chevrons inside the ring |
| PNR / contact | solid ring **with inward teeth** | turns +0.7 / -1.1 rad/s | none |
| Shield | hexagons | slow spin | none |
| Lane | two parallel lines, marching dashes | along travel | at the end |
| Safe | scalloped gold edge | still | check mark |

Under a colour-blindness simulation Strike/Pull differ by dash, arrow direction, teeth, spin and sound, so no separate palette is needed. Provide "High-contrast danger" (2x line width, white core + black under-stroke). During boss fights pet `ARC/RUNE/TEMPEST` draw #BFE6DC at 60% alpha and `HEX` #E58AD0 (one lookup in `PetEffects`).

Radius rule: the ring is drawn at judged R + 8 px, a step outside for Strike and *inside safety* for Pull contact (teeth at 73, judged 70).

## 2. The three bosses

Each is a `BossLook extends EnemyLook`, drawn through `EnemyLookLayer` (+x is facing) with the Kenney sprite hidden. Body parts are cached `PackedVector2Array`s; a `_draw` per frame is ~60 calls. Glow parts go on a child Node2D with a `CanvasItemMaterial` BLEND_MODE_ADD. Exact drawn shapes are in the lab (`looks.*`) and port one to one. **Hand-art upgrade:** swap each part for a PNG (Foster: body, apron, ladle, sac; Listener: torso, ear, bell, link; Understudy: cloak half, head, crown, 2 masks, hand), 256 px/unit-100, same pivots; animation code unchanged.

| | Foster (w10) | Listener (w20) | Understudy (w25) |
|---|---|---|---|
| Read at 64 px | wide egg, glowing sacs, two ladles | a **V of two cones**, chains behind | split red cape, crown with a gap, orbiting masks |
| Recipe | ellipse 56x74; seven sacs r 14-18; crescent apron with stitched patches; bonnet of 9 scallops; ladle arms: 23/17/6 px strokes | narrow torso 60x76; ear cones 98 long, mouth 33, at +-34 deg with shrinking teal rings; bell between; 2 x 8 links on a sine | 2 cloak fans with 9 wavy hem points; 9 of 11 crown spikes; half-mask; 2 masks on an 84x58 orbit; 6 fading strings going up-screen |
| Idle | breath 1.7 rad/s +-1 px; sacs pulse 7% out of phase; ladles sway 6 px | ears +-3 deg at 1.1; clapper swings; rings travel outward when listening | hem wave 1.6; masks bob 4 px; **never blinks; turns in 12 Hz steps** |
| Glow | sacs, eyes | ear mouths | dim red under-light |
| **Act change** (1.6 s, untouchable) | 0.0 kneel (scale y 0.9); 0.4 two sacs burst; 0.9 wipes hands; 1.2 stamp, dust ring | 0.0 ears droop; 0.5 a chain link snaps per act; 0.9 ears snap up; 1.2 bell | 0.0 strings go slack, all masks fall; 0.5 blackout iris r 70; 1.0 next mask rises; 1.3 strings yank |
| **Death** | 4.0 s: 0.0 hitstop 0.12, music cut; 0.4 sacs fade one by one (0.3 s each); 2.5 sits; 3.0 remaining swarmers crawl to her; 4.0 amber fades | 3.6 s: 0.0 ring tone; 0.8 ears fold; 2.0 bell drops, rolls 60 px; 3.0 rings **once**, then the ambience also stops 0.6 s | 5.0 s: 0.0 strings cut one by one (0.25 s); 1.8 cloak collapses; 2.4 mask slides off showing the most-downed player's look; 3.6 one clap; 4.2 curtain wipe |

**Intro, 3.4 s** (host announces start tick; spawn-protected; players keep control and camera follow). 0.0 floor dims, ambience ducks 12 dB, letterbox slides in 0.25 s. 0.4 three signature hits 0.5 s apart (ladle clang / bell / footlight clunk), each lighting the boss for 0.2 s in its tint. 1.6 boss unfolds (cubic out 0.5 s), shake 0.25, dust ring. 1.8-3.1 name card lower third: name 44 px serif, act title 18 px, thin rule growing from centre. 3.1-3.4 letterbox out, HUD returns. The camera never leaves the player: zoom goes 1.00 to 1.06 and back; if the boss is off-screen an edge portrait shows it. Second attempt: 1.4 s. Nothing can hurt anyone before 3.4.

## 3. Ability storyboards

Common flow: a boss net event `{ability, start_tick, seed, center, params}` reaches `BossFxPlayer`, which maps the host tick to local time and plays a **pure timeline** `sample(t)`; a late packet joins mid-way. Danger shapes draw twice: **fill** under characters (z -5), **outline** on the DangerOverlay above screen effects.

### 3.1 STRIKE (R 240/270/280, T 2.0)
| t | Picture | Sound |
|---|---|---|
| -0.6..0 | one slow 140 px step, plants, feet dust | boot, low creak |
| 0.0 | outline pops 0.97 to 1.0 in 0.1 s; dark-blue floor wash a 0.42; beat ring 40 to R in 0.55 s | tom + bell D4; two-note riser starts |
| 0-1.6 | fill creeps rim to centre (`inner = R*(1-t/1.6)`), 60 px leading band a .85; 26 hairline arcs re-seeded 13 Hz; boss crackles (3 to 9 arcs, 18 Hz); light .35 to .75; boss shrinks 5% | riser +1 octave |
| 0.8, 1.5 | beat ring | bell E4, F4 |
| **1.6** | **rim turns white, fill drops 72%, world desaturates to 34% brightness over 0.1 s, crackle and particles freeze in place, zoom 1.012** | **everything gone in 60 ms** |
| **2.0** | bolt | crack, thunder, one sad bell C4 |
| 2.0-3.05 | afterimage; embers rise; scorch glows | rumble 2.8 s |

**Lightning recipe** [M].
1. *Trunk*: from boss centre +20 px to each hit player's drawn position. Midpoint displacement with `amplitude = 0.14 x length`, x0.54 per level, levels `clamp(ceil(log2(len/9)), 2, 6)` (17-65 points). Width 5.2.
2. *Branches*: interior points fork with p .16 (trunk) / .07 (child); +-20-63 deg; length 14-40% x remaining; width x.46; depth <= 3.
3. *Creepers*: 14 width-1.25 bolts from 62 px out to 55-100% R (start outside the body, or the boss becomes a white blob: found in the lab). Nobody inside: 5 ground trunks to 94% R at width 3.2.
4. *Three passes, additive*: (20,90,220) a .22 at 7x width; (50,160,255) a .5 at 3x; (215,245,255) a 1.0 at 1x.
5. *Flicker keys* `[t, brightness, width, set]`: 0 .5 .6 A; **.05 1.0 1.7 A**; .085 .35 .8 A; **.13 .9 1.25 B**; .18 .28 .7 B; **.23 .75 1.05 A**; .34 .42 .8 A; .74 0 .35 A. A and B are seeds s, s+1. The leader grows over the first 0.05 s.
6. *Afterimage*: trunk only, (40,110,255) a .3 x (1-t/1.05)^2.
7. *Floor*: the same polyline as a scorch decal (black, 2.4x + 5x soft) for 9 s, with blue-hot core fading 2.2 s; ring buffer 90.
8. *Embers*: 110 GPU particles over the disc, v_y -46..-8, gravity 7, life 1-2.8 s; 22 sparks per victim.
9. *Light*: boss r 2.3R energy 1.7 to 0 over 0.8 s (quadratic); r 220 energy 1.8 per victim.
10. *Feel*: own hit: 0.06 s VFX hitstop, chromatic edge split 4 px for 0.35 s, shake .9; missed: shake .55 falling to 0 at 700 px. `shake_max_offset` stays 12 px [R].

```gdscript
class_name BoltGeometry extends RefCounted
static func jag(a: Vector2, b: Vector2, amp: float, levels: int, rng: RandomNumberGenerator) -> PackedVector2Array:
	var pts := PackedVector2Array([a, b])
	for _l: int in levels:
		var next := PackedVector2Array([pts[0]])
		for i: int in pts.size() - 1:
			var side: Vector2 = (pts[i + 1] - pts[i]).normalized().orthogonal()
			next.append((pts[i] + pts[i + 1]) * 0.5 + side * rng.randf_range(-amp, amp))
			next.append(pts[i + 1])
		pts = next
		amp *= 0.54
	return pts
```
Build once per bolt (looks-only RNG seeded from the event, never the simulation RNG). Draw with `draw_polyline(pts, color, width, true)` on an additive node: ~60 segments x 3 passes = 180 polylines for 0.7 s. If that shows in a profile, bake each set to one `ArrayMesh` ribbon whose shader makes the profile in one draw:
```glsl
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform float brightness = 1.0;
void fragment() {              // UV.y 0..1 across the ribbon, COLOR.a = segment weight
	float d = abs(UV.y - 0.5) * 2.0;
	vec3 c = vec3(0.84, 0.96, 1.0) * smoothstep(0.16, 0.06, d) + vec3(0.2, 0.63, 1.0) * exp(-d * d * 14.0) * 0.7 + vec3(0.08, 0.35, 0.86) * exp(-d * d * 4.0) * 0.3;
	COLOR = vec4(c * brightness * COLOR.a, 1.0);
}
```
*Halo*: gold scalloped core R 135, fill only in the annulus. *Encore*: wedges R 420 light with notes D-F-A-C, dim to outlines during the 0.8 s rest, then strike in order with trunks along the wedge centreline. Budget: telegraph 0.35 ms, bolt peak 0.9 ms GPU.

### 3.2 PULL (R 430)
| t | Picture | Sound |
|---|---|---|
| 0-2 | dashed ring fades in 0.4 s; 190 spiral streaks crawl at 0.32x; floor warp to 0.42; void disc opens under the boss (boss shrinks 16%); PNR ring with 34 teeth and contact ring with 20 | inhale, bandpass 160 to 1300 Hz |
| 2-3 | warp 0.42 to 1 with the field's own ramp; streaks full speed; dust from every player's feet toward the mouth; zoom to 1.04 | two drones 41/43.7 Hz beating |
| 2-6 | heartbeat 56 to 150 bpm by nearness; low-pass 18 kHz to 520 Hz from d 260 to 90 | |
| bite | victim shrinks over ~0.2 s; victim's own screen: **two zigzag jaws close from top and bottom in 0.25 s**, reopen on spit-out | 0.32 s silence, then **clack** (74 to 30 Hz) |
| 6.0 / rescue | teeth ring slams 100 to 22 px in .22 s, implosion ring, 60 motes out, Vulnerable rim | reverse clack, cough |

Rescue: gold arc filling round the boss at r 50 plus a top bar; every interrupting bullet's impact is gold. Off-screen: three chevrons at 190 px from screen centre pointing **away**, shown to anyone inside R (the ring leaves the view vertically).

**Floor-only distortion** (key decision): warp only what is under the characters, so a body is never drawn somewhere it is not. Order: floor, walls, `BackBufferCopy`, VortexQuad (z -4), characters. Copy mode RECT of 900x900 around the boss; the shader must not read outside the copied rect (undefined, per docs [D]), so it clamps.
```glsl
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float pull = 0.0;      // 0..1
uniform float radius_px = 430.0;
uniform float strength = 1.0;  // accessibility slider
varying vec2 world;
void vertex() { world = (UV - 0.5) * radius_px * 2.0; }
void fragment() {
	float r = length(world);
	float a = pull * smoothstep(radius_px, 30.0, r) * strength;
	float g = a * a * (1.5 + 0.12 * sin(TIME * 3.0));
	vec2 src = mat2(vec2(cos(g), sin(g)), vec2(-sin(g), cos(g))) * world * (1.0 + 0.25 * a * a);
	vec2 px = vec2(length(dFdx(world)), length(dFdy(world)));     // world px per screen px
	vec3 col = texture(screen_tex, SCREEN_UV + (src - world) / px * SCREEN_PIXEL_SIZE).rgb;
	float ph = log(max(r, 8.0)) * 7.0 + TIME * (2.2 + 3.0 * pull);
	float an = atan(world.y, world.x);
	float arms = pow(0.5 + 0.5 * sin(an * 3.0 + ph), 5.0) + 0.45 * pow(0.5 + 0.5 * sin(an * 7.0 + ph * 1.9), 8.0);
	float band = smoothstep(radius_px, 320.0, r) * smoothstep(40.0, 120.0, r) * pull;
	col = mix(col, vec3(0.012, 0.004, 0.03), pull * 0.62 * smoothstep(270.0, 50.0, r));
	col += mix(vec3(0.30, 0.10, 0.70), vec3(0.62, 0.36, 0.98), smoothstep(260.0, 110.0, r)) * arms * band * 0.6;
	COLOR = vec4(col, smoothstep(radius_px, radius_px - 6.0, r));
}
```
Streaks: a `MultiMesh` of 190 quads with position from `TIME` in the vertex shader. Teeth: one `ArrayMesh` rotated by transform. Budget 0.9 ms (the warp covers much of the screen).

### 3.3 SHIELD (bubble R 95)
0.0-1.2 about 90 hex plates (size 17, projected `r' = R sin(r/R * pi/2)`) fly in from 60 px, sweeping by angle, each a triangle-wave plink. Up: alpha `.06 + .26 f^2.6` fill and `.24 + .62 f^2.6` edge (f = r/R: the fresnel), a specular band sweeping every 2.2 s, a 260 px/s ripple per hit for 0.5 s. **75/50/25%**: crack sound, ticks on the bar, 10/20/34% of plates fall, remaining plates gain 2-4 jag cracks; hum pitch +50% by zero. *Rotating*: outer plates absent in two 70 deg gaps, gap edges gold, core dot visible. *Hollow*: faint inward streaks at m 0.6 **without** teeth or violet (it cannot devour): ice-white.

**Break**: 0.05 s VFX hitstop; up to 270 shards (3 per plate, 120-460 px/s, spin, 2-sided glint `|sin|^6`), ring 95 to 330 in .55 s, light r 420, shake .75; adds flash and show 50% damage; boss slumps, Vulnerable rim.
```glsl
shader_type canvas_item;
uniform float health = 1.0;
uniform vec4 hits[6];          // xy local px, z age s (age >= 0.5 = unused)
varying vec2 p;
void vertex() { p = (UV - 0.5) * 190.0; }
vec4 hex(vec2 q) {             // xy = cell centre, z = edge distance 0..0.5
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(q, q - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(q - c.xy * s, q - (c.zw + 0.5) * s);
	vec2 d = dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw;
	vec2 a = abs(d);
	return vec4(q - d, 0.5 - max(a.x, dot(a, vec2(0.5, 0.8660254))), 0.0);
}
void fragment() {
	float k = length(p) / 95.0;
	float fres = pow(min(k, 1.0), 2.6);
	vec2 flat_p = normalize(p + 0.001) * asin(min(k, 1.0)) / 1.5708 * 95.0;
	vec4 h = hex(flat_p / 29.4);
	float lost = step(fract(sin(dot(h.xy, vec2(12.99, 78.23))) * 43758.5), (1.0 - ceil(health * 4.0) / 4.0) * 0.45);
	float glow = 0.0;
	for (int i = 0; i < 6; i++) glow += max(0.0, 1.0 - hits[i].z / 0.5) * exp(-pow((length(p - hits[i].xy) - hits[i].z * 260.0) / 20.0, 2.0));
	float a = 0.06 + 0.26 * fres + (0.2 + 0.6 * fres) * smoothstep(0.07, 0.02, h.z) + 0.5 * glow;
	COLOR = vec4(0.85, 0.95, 0.97, a * (1.0 - lost) * step(k, 1.0));
}
```
Budget 0.15 ms up, 0.4 ms break.

### 3.4 The other eight
| Ability | Frames (s) | Layers, light, feel | GPU ms |
|---|---|---|---|
| **The Click** | 0-1 ears fan to 60 deg, rings slow. On a reload: **brass ripple** 20 to 260 px from that player in .5; ears snap .1; 1.0 lane (122 px wide, marching dashes, locks solid + end-cap .25 before); dash 620 px/s with 5 ghosts at 30 ms; wall: .08 hitstop, cracks, bell, 8 orbiting birds | world audio -10 dB, reload +6 dB; magazine icon trembles < 25%; shake .6 on wall | .3 |
| **Blackout** | 0/.5/1.0 clank: a third of the light dies each; 1.5-13.5 dark; eye glints every 2.0 for .2; footsteps draw 24 px ripples; muzzle 320 px for .15; end: lamps buzz back over 1.0 | post uniform holes (§4), not Light2D; Strike/Pull outlines 100% bright; team tags on | .5 |
| **Hold Your Fire** | 0-1 jaw opens (red ring, **open-hand glyph**); 1-4 each absorbed bullet bends into the mouth, pips rise by shooter colour; 4-4.6 gulp scale 1.12; 4.6/4.95/5.3 pulses, .25 aim locks | bolts in shooter colour + dark outline + white core; burp ring | .25 |
| **Shell Game** | 0-1.2 domes rise, boss steps in (.8 hold, spotlight); 4 x .9 swaps on arcs with floor trails; 5 s pick: 3 spotlights; right: dome halves fall, confetti; wrong: orange R 140, 1.0 | **no screen effect, no shake** while swapping; seed only | .2 |
| **Supper** | 0-2 cloth polygon unrolls; plates slide; 2-8 thread to nearest enemy (catenary, gravy dots marching, fork icon ahead); 8.0 lunge .25, crunch, dish icon flies to boss bar | candle light r 180 flicker 3 Hz +-8%; menu card caption | .2 |
| **Runaway Heart** | 0 collapse; 1.5 silence; chest plates open .4; heart hops (squash .7/1.3); pulse ring per beat 96 to 150 bpm; edge arrow beats in time; body drags, grey | heart glow #E0485A r 120; returns: chest slam, shake .3 | .25 |
| **Late Self** | 0 bell; 1.5 shade peels off (player sprite, desaturated, a .55, 2 px white outline); 1.0 harmless = dotted outline; live = solid; ribbon 3.5 s, own a .7, others .25, dark scissors notches on crossings | no blur; footsteps replay at -8 dB | .3 |
| **Live Wire** | 0-1.2 needles + faint line; live: brass 3 px with sag by slack; taut = straight, white core, spark per cut; limits: line thins + beads crowd; snap: two whips retract .2 | brass #FFC857 + pictogram <-> / >< ; no blue | .2 |

## 4. Screen effects ("potion effects")

### 4.1 Where they live
| Layer | Node | Contents |
|---|---|---|
| 0 | world | z -10 floor, -6 decals, -5 fills, -4 vortex, 0 bodies, 40 tall FX |
| 5 | `ScreenFxLayer` | `BackBufferCopy` (viewport) + **one** full-rect ColorRect with `boss_post.gdshader`; hidden when all weights are 0 (cost 0) |
| 8 | `DangerOverlay` | `follow_viewport_enabled = true` (stays in world space [D]): outlines, arrows, name tags, revive rings, reticle aids |
| 10 | `BossHudLayer` | name card, timers, captions |
| 20 | existing `UI` | unchanged except `layer = 20` |

Layer order beats `z_index`, and equal layers are non-deterministic [D], hence distinct numbers. The OS cursor is the reticle (no drawn one exists [R]) and is always on top. One uber-shader, not a stack: each extra `hint_screen_texture` user needs its own back-buffer copy to see the previous result [D]. `CompositorEffect` is documented around 3D passes and marked experimental [D]: not used. FairView bars (`ViewMask`) stay in UI above all.

Dizzy's ghost copies would also warp layer 0 danger **fills**; the layer 8 outline is the truth and does not move.

### 4.2 Catalogue
Envelope: attack a, hold, release r. Dose rule: same kind refreshes only if longer, then **6 s immunity** from its end; kinds combine, but total full-screen weight is capped at 1.5 (dim the weaker). Priority: Pull > Dread > Dizzy > Static. Icon: 38 px round, shrinking ring, glyph + word, bottom left above HP.

| Effect | Cause (always earned, or the arena) | Recipe | Curve / time | Audio | Never hides | Default -> comfort |
|---|---|---|---|---|---|---|
| **Blackout** (arena) | Listener act | `mix(#03040A, scene, vis)`, vis = 1 inside 200 fading to 260 + muzzle holes; 10% floor light | a 1.5, 12 s, r 1.0 | LP 2.6 kHz | overlay, tags, HUD, pickups | min brightness 15%; "reduced": sight 350 |
| **Dread** | Blackout bite | vignette 180 px breathing -14 px per beat; desat 60%; dark red rim | a .4, 3.0, r .8 | heartbeat, LP 900 | overlay, 180 px round you | slider |
| **Dizzy** | own shade | 2 ghost samples +-13 px Lissajous, 62% mix; **aim untouched** | a .15, 1.5, r .6 | 330 to 240 Hz detune, LP 1.4k | 60 px round the cursor masked | off = icon + vignette |
| **Static** | Strike hit / wire snap | edge noise + scanlines from 35% out, row tearing <= 23 px at edges only | a .06, 1.5, r .5 | hiss | centre ellipse | reduced: frozen pattern, x.45 |
| **Shock** | own Strike hit | radial RGB split 4 px | 0, .35 decay | - | - | x.4 |
| **Pull smear** | Pull, by nearness | zoom +4%, vignette lilac, beat; floor warp | live | LP to 520 | PNR ring, arrows | slider; zoom off |
| **Devoured** | Pull contact | jaws close, 2 halves zigzag w 118 px | .25 in, until spat out | silence, clack | HUD, team markers | jaws become a fade |
| **Deafened** | bell / Click stance | audio only | a .2, 2.0, r .8 | world -10 dB, LP 1.2k; cues bus exempt | - | "keep full sound" |
| **Marked** | loudest (Blackout), locked (Click) | brackets round your body + edge pulses; no full-screen | while true | tick | - | always on |
| **Full** (comic) | Foster's spilled soup | 5 amber drops slide down screen edges | 2.0 | glug | centre 60% | off-able |

Rejected: *Chill* (reads as a slow; we have none), inverted controls, full white-out.

```glsl
shader_type canvas_item;       // boss_post.gdshader (excerpt; full GLSL runs in the lab)
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 view_px; uniform vec2 me_px; uniform float dizzy; uniform float dread; uniform float beat;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = texture(screen_tex, uv).rgb;
	if (dizzy > 0.0) {
		vec2 o = vec2(cos(TIME * 2.1) * 13.0, sin(TIME * 1.7) * 7.0) * dizzy / view_px;
		col = mix(col, 0.5 * (texture(screen_tex, uv + o).rgb + texture(screen_tex, uv - o * 0.8).rgb), 0.62 * dizzy);
	}
	float r = length(uv * view_px - me_px);
	float m = smoothstep(180.0 - 14.0 * beat, 480.0, r) * dread;
	COLOR = vec4(mix(col, col * vec3(0.09, 0.03, 0.045), 0.97 * m) + vec3(0.17, 0.0, 0.015) * m * beat * 0.5, 1.0);
}
```
`ScreenFx` (RefCounted, pure, tested) holds timers, immunity and weights; `screen_fx_layer.gd` only copies weights to uniforms. `view_px` is the FairView box scaled to the window, not 1152x648.

### 4.3 Glow and light
Tier A (default): **fake bloom** = additive soft sprites + 3-pass lines; works today, no project setting. Tier B ("High"): real glow. `WorldEnvironment` with background **Canvas**, `glow_enabled`, and `get_viewport().use_hdr_2d = true`, so only values > 1.0 bloom. Without HDR 2D the threshold must drop below 1 and our pale floor would bloom. HDR 2D uses an RGBA16 buffer and does 2D in linear values [D], so **alpha blends will look different across the whole game**: opt-in, screenshot-compare every map first; a default change touches `project.godot` (ask). Use `canvas_max_layer = 0` so UI does not glow. Light2D: cost follows covered pixels [D] and the floor is one polygon, so every light hits it; unlit maps need a darker base first. Use **additive sprites as lights** (docs recommend this for short effects [D]); reserve at most 2 shadowless PointLight2D for High.

## 5. Sound

**Buses** (new `default_bus_layout.tres`; Godot loads that path by default, so no project.godot edit [K, check]): Master > `Music`; `World` (LowPass, off at 20 kHz) > `Guns`, `Adds`; `BossCues` (never low-passed or ducked); `UI`. Ducking: `AudioEffectCompressor.sidechain = &"BossCues"` [D] on Music (-18 dB threshold, ratio 8, release 350 ms) and Adds (ratio 4). `SoundCue` gains `bus` (default World) and `priority`.

**Strike silence**: not a mute. `BossAudio` tweens Music, World and UI to -60 dB in 60 ms at 1.6 and stops the riser; BossCues stays open but empty; 2.0 restores in 20 ms under the thunder. Per client, driven by event time. [M: level 0.001 at 1.7-2.0 s versus 0.05 before and 0.17 at 2.1.] If a Pull bite or someone's down lands in the gap, the silence wins.

| Cue | Layers (pitch, time) | Source |
|---|---|---|
| Strike riser | saws 147/220 + sine 294 rising an octave, noise BP .5-4.3k, 1.6 s | baked synth |
| Beats | sine 110 to 52, .5 s + bell partials x1/2/2.76/5.4 on 294/330/349 | synth |
| Thunder | HP 2.2k crack .05; 4 crackles; LP 1400 to 55 noise 2.8 s; sub 95 to 26; bell 262 | synth; CC0 real thunder layer |
| Pull | inhale; drones 41/43.7; clack 74 to 30 at +.32 s; choke | synth |
| Heartbeat | 58 to 38 + 52 to 34 at +.2 s | synth |
| Shield | hum 196/294/589, +50% pitch; plinks 900-1500; glass: 34 sines 1.5-6.2k + HP noise | synth + Kenney Impact (CC0) glass |
| Vulnerable | 784/988/1175 at 70 ms | synth |
| Click | ratchet, ear servo, run, wall bell | Kenney + freesound CC0 |
| Blackout | 3 clanks 211/317/541 detuned down, breath, steps | synth + CC0 foley |
| Hold / Supper / Heart / Shell | gulps +1 semitone each, burp / cutlery, dinner bell / wet steps / drum roll, brass fall | CC0 foley, own recording |
| Late Self / Wire | reversed stab, delayed own steps / hum, twang, snap | synth |

**Bake synth to .ogg** with one committed offline Python script (numpy, stdlib wave) rather than `AudioStreamGenerator` live: real-time buffer pushing in GDScript risks underruns. Licences: own work and CC0 only, listed per file in `assets/boss_sounds/README.txt`; freesound files only if marked CC0.

**Music**: one `AudioStreamSynchronized` per boss (max 32 streams, `set_sync_stream_volume` [D]) with 5 equal-length stems at 96/104/112 BPM: bed, pulse, melody, choir, panic. Act n fades in stem n over 2 bars; Blackout leaves one string. An `AudioStreamInteractive` outside it switches intro > fight > last act > victory at `TRANSITION_FROM_TIME_NEXT_BAR` [D]. Stems must be made (we have none): ship v1 with bed + pulse, synthesised; commission or write the rest later. Motifs: Foster lullaby 3/4, Listener alarm minor third, Understudy quotes both backwards.

**Mix priority**: adds cue `max_at_once` 4 for hit, 3 for death; above 20 adds alive, Adds bus -4 dB; priority Pull > Strike > Shield break > own hurt > guns > adds. **Distance**: cues that can kill you are non-positional at fixed level plus a quiet positional twin for direction (`max_distance` 2400, attenuation .6); flavour uses 1400 as today [R]. `SoundPlayback.is_silent()` already covers headless.

**Captions**: every major gets one short bracketed line ("[the sound is gone]", "[everything leans inward]"), 18 px, above the boss bar, with a direction arrow for positional ones. Every sound-only fact has a picture: silence = desaturated world + white rim; loudness = meter by your HP; reload = ripple; heartbeat = rim pulse; footsteps = floor ripples.

## 6. Photosensitivity and settings

WCAG 2.2 [D]: at most 3 general flashes per second; a flash is a pair of opposing changes >= 10% relative luminance with the darker state < 0.80; small-area exemption below 25% of a 10 degree field (reference 341x256 CSS px). Saturated red: R/(R+G+B) >= .8. Our rules: (1) **at most one full-screen luminance change > 10% per second**, none brighter than +25%; (2) bolt restrikes (3 peaks in 1 s) are thin lines: under 8% of the view; their area light **decays monotonically, never restrikes**; (3) the 1.6 rim flash stays under 2% of the view; (4) no 3-30 Hz full-screen flicker; Static stays at the edges and its frame luminance is constant to 5%; (5) hurt and Dread reds stay under .75 saturation ratio; (6) two players' strikes or two effects share one limiter `FlashBudget` (pure, tested). Before release run captured footage through a checker (PEAT or Harding): **not done here.**

| Setting | Default | Reduced |
|---|---|---|
| Reduced flash | off (first launch asks) | one bolt fade .8 s, no re-seed, no RGB split x.4, shake x.5, static frozen, bloom x.75 |
| Screen effects | 100% | 0-100; 0 keeps icons and timers |
| Camera shake | 100% | 0-100 |
| Darkness | Full | Reduced (sight 350, 15% floor) |
| High-contrast danger | off | 2x lines |
| Captions | on | off |
| Boss cue volume / Music volume | 100 / 80 | 0-100 |
| Monitor-safe zoom | on | off |

Stored in `settings.cfg` next to the existing display settings. They never change radii, damage or timing (Reduced Darkness changes only what this client draws; the ideas doc's "boss a little faster" compensation would be gameplay and should be dropped).

## 7. Performance

Target: 1080p60 on a GTX 1650 / RX 570 class card with 40 enemies and 8 players: **boss FX <= 2.5 ms GPU, 1.0 ms CPU peak**, 0 when idle.

| Item | Peak |
|---|---|
| Draw calls added | 350 for the bolt (polylines) or 12 (ribbon mesh); otherwise <= 90 |
| Particles | 600 GPUParticles2D total; pool 6 emitters; pre-warm at intro (shader compile hitch) |
| Full-screen passes | 1 post; 1 floor warp; 2 back-buffer copies |
| Post shader | <= 1.2 ms, all effects on; branch on weights |
| Boss `_draw` | <= 0.25 ms CPU; redraw every frame only for the boss |
| Memory | <= 12 MB (audio ogg, 2 soft sprites, 1 noise texture) |

Measure: `RenderingServer.viewport_set_measure_render_time(rid, true)` then `viewport_get_measured_render_time_cpu/gpu`; `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`; a `tools/boss_lab.tscn` that loops each cast for 60 s and prints p50/p99, plus real runs on one integrated laptop at 1600x900. Quality drop if p99 GPU > 14 ms: particles x.5, warp off (arms only), glow off. Headless/dedicated: `BossFxPlayer`, `ScreenFxLayer`, `BossAudio` free themselves in `_ready` when `DisplayServer.get_name() == "headless"`; pure timelines stay testable.

## 8. Files (all under 350 LOC, functions under 40)

**New**: `bosses/fx/boss_fx_player.gd` (170, event to timeline), `boss_timeline.gd` (90, pure), `bolt_geometry.gd` (90, pure), `strike_fx.gd` (220), `pull_fx.gd` (200), `shield_fx.gd` (200), `lane_fx.gd` + `zone_fx.gd` (Click, bursts; 150 each), `shade_fx.gd`, `wire_fx.gd`, `supper_fx.gd`, `shell_fx.gd`, `heart_fx.gd`, `maw_fx.gd`, `blackout_fx.gd` (60-160 each), `danger_overlay.gd` (180), `fx_palette.gd` (60), `flash_budget.gd` (60, pure); `bosses/looks/boss_look.gd`, `foster_look.gd`, `listener_look.gd`, `understudy_look.gd` (180-280); `bosses/fx/shaders/{bolt,vortex,hex_shield,boss_post,spiral_streak,ribbon}.gdshader`; `ui/screen_fx.gd` (140, pure), `ui/screen_fx_layer.gd/.tscn` (110), `ui/boss_intro_card.gd/.tscn` (140), `ui/effect_icons.gd` (110), `ui/caption_line.gd` (70); `shared/feedback/boss_audio.gd` (180), `bosses/data/boss_sounds.tres`, `default_bus_layout.tres`, `tools/bake_boss_sounds.py`, `tools/boss_lab.gd/.tscn`; tests for timeline, bolts, screen fx, flash budget, captions. Split Strike into `strike_fx` (telegraph) and `strike_bolt` if it nears 300. Watch `boss_fx_player` fan-out (15): use a `Dictionary[int, GDScript]` registry.

**Changed**: `main.tscn` (UI layer 20, 3 nodes; **shared review**), `levels/level.gd` + 3 scenes (floor/walls exports), `enemies/enemy_visuals.gd` (hide sprite, boss look), `ui/boss_bar.gd` (multi-part, shield, act pips, dish icon), `ui/hud.gd` (icon dock; 275 lines now, so add a child, not code), `pets/pet_effects.gd` (boss-fight tints), `player/player_camera.gd` (zoom factor, shake setting; 115 lines), `shared/feedback/sound_cue.gd` + `sound_playback.gd` (bus, priority), `autoloads/game_settings.gd` (195 lines; put new options in `comfort_settings.gd`; **shared review**), `ui/game_menu.*`, `enemies/enemy_telegraph.gd` (bosses opt out). Net topics 1-4 are used [R]; boss events take 5. No project.godot change is needed for Tier A.

**Order**: floor mood + overlay layer, Strike, Shield, screen fx, Pull, audio buses, intro/death, the eight, music.

**Unverified**: all Godot sketches (uncompiled), millisecond figures (estimates), HDR 2D look, bus-layout default path, real audio quality, how it reads with 8 players and 40 adds.
