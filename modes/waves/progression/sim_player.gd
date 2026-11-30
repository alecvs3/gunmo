class_name SimPlayer
extends RefCounted
## One player in the progression paper run: what they have bought (the same fields as in a
## match: gun, upgrade levels, pet tier, Path), their credits, and what they earned
## and spent. Stats come from PlayerStats, exactly as in a match.

const BASE_PLAYER: String = "res://player/data/default_player.tres"

## Income sources, for the graphs.
const BOUNTY := &"bounty"
const CLEAR := &"clear"
const INTEREST := &"interest"
const EARLY := &"early"
const SOURCES: Array[StringName] = [BOUNTY, CLEAR, INTEREST, EARLY]

var archetype: PlayerArchetype
## The route they commit to (null = they take what helps most now).
var plan: BuildPlan
var catalog: ShopCatalog
var pets: PetCatalog
var path_tree: PathTree
var base_player: PlayerData
var weapon_index: int = 0
var levels := PackedByteArray()
var pet_index: int = -1
var pet_tier: int = 0
## The tier 3 fork (0 = A, 1 = B).
var pet_branch: int = 0
## Leviathan: Soul-Forge stacks so far. Banker: part of the next siphoned Core, and Interest
## towards the next team Core.
var forge_stacks: float = 0.0
var siphon: float = 0.0
var interest_bank: float = 0.0
## A teammate's Banker makes the shop cheaper.
var discount_aura: float = 1.0
## This player's share of the last wave's kills, and source -> credits it paid them.
var kill_share: float = 1.0
var last_wave: Dictionary = {}
var path := PathProgress.new()
## Credits are averages over many matches, so they keep fractions.
var credits: float = 0.0
var spent: float = 0.0
## Source -> credits earned in the whole run so far.
var earned: Dictionary = {}


static func make(who: PlayerArchetype, pet: int) -> SimPlayer:
	var player := SimPlayer.new()
	player.archetype = who
	player.catalog = ShopCatalog.load_default()
	player.pets = PetCatalog.load_default()
	player.path_tree = PathTree.load_default()
	player.base_player = load(BASE_PLAYER)
	player.levels.resize(player.catalog.upgrades.size())
	player.pet_index = pet if player.pets.is_pet_index(pet) else -1
	for source in SOURCES:
		player.earned[source] = 0.0
	return player


## A copy to try a purchase on (catalogs shared, progress copied).
func copy() -> SimPlayer:
	var other: SimPlayer = SimPlayer.new()
	for field in ["archetype", "plan", "catalog", "pets", "path_tree", "base_player"]:
		other.set(field, get(field))
	other.weapon_index = weapon_index
	other.levels = levels.duplicate()
	other.pet_index = pet_index
	other.pet_tier = pet_tier
	other.pet_branch = pet_branch
	other.forge_stacks = forge_stacks
	other.discount_aura = discount_aura
	other.kill_share = kill_share
	other.last_wave = last_wave
	other.path.owned_mask = PathMask.normalized(path.owned_mask)
	other.path.cores = path.cores
	other.path.steps_used = path.steps_used
	other.credits = credits
	return other


func earn(source: StringName, amount: float) -> void:
	credits += amount
	earned[source] = earned.get(source, 0.0) + amount
	last_wave[source] = last_wave.get(source, 0.0) + amount


## A new wave's pay begins; `share` of its kills were this player's.
func start_wave(share: float) -> void:
	kill_share = share
	last_wave = {}


## Credits the last wave paid.
func last_income() -> float:
	var total: float = 0.0
	for source in SOURCES:
		total += last_wave.get(source, 0.0)
	return total


func path_mods() -> PathModifiers:
	return PathModifiers.compile(path_tree, path.owned_mask, catalog.weapon(weapon_index), pet())


func pet_mods() -> PetModifiers:
	return PetModifiers.compile(pet(), pet_tier, pet_branch)


func weapon() -> WeaponData:
	var mods: PathModifiers = path_mods()
	return PlayerStats.effective_weapon(
		catalog.weapon(weapon_index), catalog, levels, mods.stat_bonuses, mods, pet_mods()
	)


func stats() -> PlayerData:
	var mods: PathModifiers = path_mods()
	return PlayerStats.effective_player(base_player, catalog, levels, mods.stat_bonuses, pet_mods())


## Whether the pet this player buys tiers of is a Banker (owned or not yet).
func raises_banker() -> bool:
	var raised: PetData = pets.pet(pet_index)
	return raised != null and raised.kind == PetData.Kind.BANKER


## The pet's data (null = no pet or none bought yet).
func pet() -> PetData:
	return pets.pet(pet_index) if pet_index >= 0 and pet_tier > 0 else null


## What upgrades cost this player (1 = full price), and what guns do.
func shop_discount() -> float:
	return path_mods().shop_price_multiplier * pet_mods().shop_discount * discount_aura


func weapon_discount() -> float:
	return path_mods().weapon_price_multiplier * pet_mods().shop_discount * discount_aura
