class_name BankerData
extends PetData
## The Banker's numbers (BankerRules reads them). Prioritizes Credits, Interest, and Path Cores,
## sharing dividends with teammates while turning held wealth into lethal late-game leverage.

@export_group("Compound Ledger (tier 1, scales at 3 and 5)")
@export_range(0, 50) var interest_rate_t1: int = 5
@export_range(0, 50) var interest_rate_t3: int = 10
@export_range(0, 50) var interest_rate_t5: int = 15
@export_range(0, 5000) var interest_cap_t1: int = 100
@export_range(0, 5000) var interest_cap_t3: int = 350
@export_range(0, 5000) var interest_cap_t5: int = 1150
@export_range(1.0, 60.0) var mark_interval: float = 10.0
@export_range(1.0, 60.0) var mark_interval_t4: float = 7.0
@export_range(1, 5) var mark_count_t4: int = 3
@export_range(0.0, 3.0) var mark_bounty_bonus: float = 1.0
@export_range(0.0, 1.0) var mark_damage_bonus_t4: float = 0.20

@export_group("Syndicate Dividend & Core Priority (tier 2, scales at 3)")
@export_range(0.0, 1.0) var team_bounty_bonus: float = 0.20
@export_range(0.0, 1.0) var team_clear_bonus: float = 0.20
@export_range(0, 1000) var team_interest_cap: int = 50
@export_range(0, 1000) var team_interest_cap_fork_b: int = 200
@export_range(0.0, 1.0) var team_interest_dividend_fork_b: float = 0.25
@export_range(1, 20) var core_wave_cadence: int = 3
@export_range(1, 100) var core_siphon_kills: int = 30

@export_group("Bullion Reserve & Gilded Arsenal (tier 3-4)")
@export_range(1, 500) var bullion_credits_per_pct: int = 50
@export_range(0.0, 3.0) var bullion_damage_cap: float = 1.20
@export_range(0.5, 1.0) var owner_shop_discount_t4: float = 0.80
@export_range(0.5, 1.0) var team_shop_discount_t4: float = 0.90

@export_group("Midas Singularity (tier 5)")
@export_range(100, 10000) var interest_per_team_core: int = 1000
@export_range(5.0, 60.0) var barrage_interval: float = 18.0
@export_range(50.0, 1200.0) var barrage_radius: float = 220.0
@export_range(50, 5000) var barrage_base_damage: int = 180
@export_range(0.0, 2.0) var barrage_credit_ratio: float = 0.12
@export_range(1.0, 5.0) var barrage_jackpot_mult: float = 3.0
