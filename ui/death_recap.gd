class_name DeathRecap
extends RefCounted
## Pure one-cause, one-verb death recap + near-miss progress formatter for boss wipes.

const TIPS: Dictionary = {
	BossEvents.AbilityWire.STRIKE: "Strike. Leave the blue ring before the silence ends.",
	BossEvents.AbilityWire.SHIELD: "Shield. Focus the glass dome to expose the boss.",
	BossEvents.AbilityWire.PULL: "Pull. Walk away during the inhale.",
	BossEvents.AbilityWire.THE_CLICK: "The Click. Reload behind a wall and sidestep.",
	BossEvents.AbilityWire.LATE_SELF: "Late Self. Walk wide loops and never retrace your steps.",
	BossEvents.AbilityWire.SHELL_GAME: "Shell Game. Track the real dome and call it out.",
	BossEvents.AbilityWire.SUPPER: "Supper. Kill the dangerous dish before she eats.",
	BossEvents.AbilityWire.RUNAWAY_HEART:
	"Runaway Heart. Chase the heart while one baits the body.",
	BossEvents.AbilityWire.HOLD_YOUR_FIRE: "Hold Your Fire. Fire only as much as you can dodge.",
	BossEvents.AbilityWire.BLACKOUT: "Blackout. Flash, move, and go quiet.",
	BossEvents.AbilityWire.LIVE_WIRE: "Live Wire. Stay in the safe distance band together.",
}


static func tip_for(ability_wire_id: int) -> String:
	return str(TIPS.get(ability_wire_id, "Watch the danger ring and reposition early."))


static func near_miss_line(act_index: int, act_name: String, hp_share: float) -> String:
	var pct: int = clampi(roundi(hp_share * 100.0), 0, 100)
	var label: String = act_name if not act_name.is_empty() else ("Act %d" % (act_index + 1))
	return "%s · %d%% HP left" % [label, pct]


## Subtle one-line foreshadowing hint shown on waves 9, 19, and 24.
static func foreshadow_for_wave(wave: int) -> String:
	match wave:
		9:
			return "Something heavy is setting a table in the next room..."
		19:
			return "A distant alarm bell swings in the dark..."
		24:
			return "Footsteps echo behind you—matching your own."
	return ""
