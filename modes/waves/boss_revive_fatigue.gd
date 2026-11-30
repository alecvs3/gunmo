class_name BossReviveFatigue
extends RefCounted
## Pure boss-wave revive fatigue rules (DECISIONS.md + approved post-audit safety caps):
## - Bleed-out shortens per down on that player: 20, 16, 12, floor 8 s.
## - Team revive hold time increases +1 s per revive past the 3rd, capped at 4.5 s so revives
##   always remain possible between 7 s Strikes.
## - 1.5 s post-revive Strike/Pull grace; Foster revives return 50% HP (30% elsewhere).

const BASE_BLEED_OUT: float = 20.0
const BLEED_STEP: float = 4.0
const MIN_BLEED_OUT: float = 8.0
const BASE_REVIVE_HOLD: float = 3.0
const FREE_TEAM_REVIVES: int = 3
const MAX_REVIVE_HOLD: float = 4.5
const POST_REVIVE_GRACE_SECONDS: float = 1.5
const FOSTER_REVIVE_HP_SHARE: float = 0.50
const DEFAULT_REVIVE_HP_SHARE: float = 0.30


static func bleed_out_seconds(player_downs_this_fight: int) -> float:
	var downs: int = maxi(player_downs_this_fight, 0)
	return maxf(BASE_BLEED_OUT - BLEED_STEP * float(downs), MIN_BLEED_OUT)


static func revive_hold_seconds(team_revives_completed: int) -> float:
	var extra: int = maxi(team_revives_completed - FREE_TEAM_REVIVES, 0)
	return minf(BASE_REVIVE_HOLD + float(extra), MAX_REVIVE_HOLD)


static func revive_hp_share(boss_id: int) -> float:
	return FOSTER_REVIVE_HP_SHARE if boss_id == 1 else DEFAULT_REVIVE_HP_SHARE


static func exhaustion_caption(act_machine: ActMachine) -> String:
	if act_machine != null and act_machine.is_exhaustion_active():
		return "Exhaustion: healing faded"
	return ""
