class_name BuildPlan
extends Resource
## A route a paper player commits to (PlannedBuyer follows it): which pet, which gun, which Path
## nodes to head for, and when to save up. Skill still comes from the PlayerArchetype, so a planned
## and an unplanned player differ only in strategy. Real values live in
## modes/waves/data/progression/builds/*.tres (found with tools/build_search.gd).

@export var display_name: String = ""
## PetCatalog index (-1 = no pet).
@export_range(-1, 15) var pet: int = -1
## The tier 3 fork: -1 = whichever makes the player stronger.
@export_range(-1, 1) var branch: int = -1
## From the break before this wave they save for pet tiers, up to `pet_goal`.
@export_range(1, 255) var pet_wave: int = 1
@export_range(0, 5) var pet_goal: int = 5
## ShopCatalog weapon index the build is about (-1 = any gun), and the wave they save for it by.
@export_range(-1, 15) var weapon: int = -1
@export_range(1, 255) var weapon_wave: int = 1
## PathNode ids in order: they take the cheapest route to each, holding Cores when the next
## step costs more than they have. After the last one they take what helps most.
@export var goals: Array[StringName] = []
