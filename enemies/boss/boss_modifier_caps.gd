class_name BossModifierCaps
extends RefCounted
## Pure wave-modifier caps for bosses (DECISIONS.md #5):
## HP and speed at most 1.15x, Armored at least 0.85 damage taken, Regenerating off on bosses.
## Adds keep full modifiers; boss waves cap filler enemies at 12 (within wave's 40 total).

const MAX_HEALTH_MULT: float = 1.15
const MAX_SPEED_MULT: float = 1.15
const MIN_DAMAGE_TAKEN: float = 0.85
const MAX_BOSS_WAVE_FILLER: int = 12


## Returns a clamped copy of `combined` safe for a boss (never mutates the original modifier).
static func clamp_for_boss(combined: WaveModifier) -> WaveModifier:
	var out := WaveModifier.new()
	if combined == null:
		return out
	out.display_name = combined.display_name
	out.color = combined.color
	out.health_multiplier = minf(combined.health_multiplier, MAX_HEALTH_MULT)
	out.speed_multiplier = minf(combined.speed_multiplier, MAX_SPEED_MULT)
	out.damage_taken_multiplier = maxf(combined.damage_taken_multiplier, MIN_DAMAGE_TAKEN)
	out.regen_per_second = 0.0
	out.adds_traits = combined.adds_traits.duplicate()
	return out
