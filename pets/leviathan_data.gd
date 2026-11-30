class_name LeviathanData
extends PetData
## The Leviathan's numbers (LeviathanRules reads them). High-cost late-game hyper-carry that
## permanently accumulates Forge Stacks from kills and ascends into an Apex war-engine at Tier 5.

@export_group("Soul-Forge & Void Lance (tier 1, scales at 2-5)")
@export_range(0.0005, 0.05) var forge_pct_per_stack: float = 0.003
@export_range(0.0005, 0.05) var forge_pct_t4: float = 0.006
@export_range(1, 50) var forge_boss_stacks: int = 15
@export_range(0.2, 5.0) var lance_interval_t1: float = 1.8
@export_range(0.2, 5.0) var lance_interval_t2: float = 1.2
@export_range(0.5, 5.0) var lance_damage_share: float = 1.5
@export_range(50.0, 1500.0) var lance_reach: float = 550.0
@export_range(1, 10) var lance_pierce: int = 2
@export_range(10.0, 200.0) var annihilator_blast_radius: float = 95.0
@export_range(0.1, 2.0) var annihilator_blast_share: float = 0.65

@export_group("Awakened Dreadnought (tier 3)")
@export_range(0.0, 1.0) var owner_forge_share: float = 0.50
@export_range(0.0, 2.0) var boss_bonus_fork_a: float = 1.0
@export_range(0.0, 0.5) var execute_threshold_fork_a: float = 0.20

@export_group("Titan Engine (tier 4)")
@export_range(3.0, 45.0) var beam_interval: float = 12.0
@export_range(100.0, 1500.0) var beam_length: float = 650.0
@export_range(10.0, 120.0) var beam_width: float = 34.0
@export_range(50, 5000) var beam_base_damage: int = 240
@export_range(0, 500) var beam_damage_per_wave: int = 28
@export_range(0.05, 1.0) var beam_boss_share: float = 0.45

@export_group("World-Ender Ascension (tier 5)")
@export_range(1.0, 5.0) var apex_weapon_multiplier: float = 2.5
@export_range(1.0, 5.0) var apex_pet_multiplier: float = 2.5
@export_range(5, 100) var supernova_kills: int = 25
@export_range(100.0, 1200.0) var supernova_radius: float = 420.0
@export_range(100, 10000) var supernova_damage: int = 500
@export_range(0.05, 1.0) var supernova_boss_share: float = 0.30
