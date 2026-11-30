class_name BankerRules
extends RefCounted
## Pure rules for The Banker (reads BankerData). All economy hooks are discrete (wave clear,
## kills, boss death) with hard tiered caps to prevent wave-stalling or runaway exploits.

const LEDGER: int = 1
const DIVIDEND: int = 2
const MINT: int = 3
const ARSENAL: int = 4
const MIDAS: int = 5


static func interest_rate_bonus(data: BankerData, tier: int) -> int:
	if tier >= MIDAS:
		return data.interest_rate_t5
	if tier >= MINT:
		return data.interest_rate_t3
	return data.interest_rate_t1 if tier >= LEDGER else 0


static func interest_cap_bonus(data: BankerData, tier: int) -> int:
	if tier >= MIDAS:
		return data.interest_cap_t5
	if tier >= MINT:
		return data.interest_cap_t3
	return data.interest_cap_t1 if tier >= LEDGER else 0


static func owner_bounty_bonus(data: BankerData, tier: int) -> float:
	return data.team_bounty_bonus if tier >= DIVIDEND else 0.0


static func team_bounty_bonus(data: BankerData, tier: int) -> float:
	return data.team_bounty_bonus if tier >= DIVIDEND else 0.0


static func team_clear_bonus(data: BankerData, tier: int) -> float:
	return data.team_clear_bonus if tier >= DIVIDEND else 0.0


static func team_interest_cap(data: BankerData, tier: int, branch: int) -> int:
	if tier < DIVIDEND:
		return 0
	if tier >= MINT and branch == 1:
		return data.team_interest_cap_fork_b
	return data.team_interest_cap


static func extra_path_steps(data: BankerData, tier: int) -> int:
	return 1 if data != null and tier >= MINT else 0


static func owner_shop_discount(data: BankerData, tier: int) -> float:
	return data.owner_shop_discount_t4 if tier >= ARSENAL else 1.0


static func team_shop_discount(data: BankerData, tier: int) -> float:
	return data.team_shop_discount_t4 if tier >= ARSENAL else 1.0


## Branch A (Bullion Reserve): converts held Credits into weapon damage bonus (capped).
static func bullion_damage_bonus(data: BankerData, tier: int, branch: int, credits: int) -> float:
	if tier < MINT or branch != 0 or credits <= 0:
		return 0.0
	var pct: float = float(credits) / float(maxi(data.bullion_credits_per_pct, 1)) * 0.01
	return minf(pct, data.bullion_damage_cap)


static func mark_interval(data: BankerData, tier: int) -> float:
	if tier < LEDGER:
		return 0.0
	return data.mark_interval_t4 if tier >= ARSENAL else data.mark_interval


static func mark_count(data: BankerData, tier: int) -> int:
	return data.mark_count_t4 if tier >= ARSENAL else 1


static func barrage_damage(data: BankerData, credits: int, boss: bool) -> int:
	var raw: float = data.barrage_base_damage + float(credits) * data.barrage_credit_ratio
	var scaled: float = raw * (0.35 if boss else 1.0)
	return maxi(roundi(scaled), 1)
