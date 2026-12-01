class_name PlayerLoadout
extends Node
## What a player carries and has bought: its guns (PlayerArsenal) and its upgrade levels.
## PlayerStats turns them into the numbers the components use, the same way on
## every peer, so the predicting owner always uses exactly the host's stats. The host changes
## the loadout; clients load it from snapshots.

@export var weapon: WeaponComponent
@export var health: HealthComponent
## Shows the weapon's pose and held model, so everyone can see what you carry.
@export var look: PlayerLook

var catalog: ShopCatalog = ShopCatalog.load_default()
var pets: PetCatalog = PetCatalog.load_default()
var path_tree: PathTree = PathTree.load_default()
## Waves: the Path nodes owned, the Cores to spend and steps used this break. The owned nodes'
## effects change the stats, so they travel in the snapshot like upgrades.
var path := PathProgress.new()
## Compiled Path & Pet modifiers for the current weapon & pet (rebuilt inside _apply).
var path_mods := PathModifiers.new()
var pet_mods := PetModifiers.new()
## Waves: the pet (index into the PetCatalog, -1 = none), tier, and Tier 3 fork (0 = A, 1 = B).
var pet_index: int = -1
var pet_tier: int = 0
var pet_branch: int = 0
## Timed buffs from pets and Path procs (0.15 = 15% more): fire rate and move speed travel in
## the snapshot to the predicting owner; damage_bonus / damage_multiplier are host-only.
var fire_rate_bonus: float = 0.0
var move_bonus: float = 0.0
var damage_bonus: float = 0.0
var damage_multiplier: float = 1.0
var shop_discount_aura: float = 1.0
var aura_flags: int = 0
## The guns in each slot and which one is in hand (the owner's snapshot carries all of it).
var arsenal: PlayerArsenal
## The gun in hand (index into the ShopCatalog's weapons); what others see you carry.
var weapon_index: int:
	get:
		return arsenal.weapon_index()
## One level per catalog upgrade (fixed size, so it fits the snapshot).
var levels := PackedByteArray()
## The player's base data with upgrades applied (move speed, max health).
var effective_player: PlayerData

var _base_player: PlayerData
## source StringName -> [fire_rate: float, move: float, damage: float].
var _buff_sources: Dictionary = {}


func _init() -> void:
	levels.resize(ShopCatalog.MAX_UPGRADES)
	arsenal = PlayerArsenal.new(catalog, _apply)


## Called by the player with its base data, before anything reads effective_player.
func configure(base_player: PlayerData) -> void:
	_base_player = base_player
	_apply(true)


## Host: a gun into its slot and in hand, full magazine (PlayerArsenal.equip); a consumable
## (grenade) adds one more instead and leaves the gun in hand alone.
func equip_weapon(index: int) -> void:
	if catalog.is_weapon_index(index) and catalog.weapon(index).consumable:
		arsenal.add_one(index, weapon)
	else:
		arsenal.equip(index, weapon.ammo)


## Host: one more level of an upgrade. Returns false at the cap. More max health heals by the
## amount gained.
func add_level(upgrade_index: int) -> bool:
	if level(upgrade_index) >= max_level(upgrade_index):
		return false
	var old_max: int = health.max_health
	levels[upgrade_index] += 1
	_apply(false)
	health.heal(health.max_health - old_max)
	return true


## Host: the pet's next tier; a different pet starts again at tier 1.
func buy_pet_tier(index: int) -> void:
	if not pets.is_pet_index(index):
		return
	if index == pet_index:
		pet_tier = mini(pet_tier + 1, PetData.TIERS)
	else:
		pet_index = index
		pet_tier = 1
		pet_branch = 0
		_clear_pet_buffs()
	_apply(false)


func _clear_pet_buffs() -> void:
	_buff_sources.erase(&"soldier")
	_buff_sources.erase(&"pet_aura")
	damage_multiplier = 1.0
	shop_discount_aura = 1.0
	_recompute_buff_totals()


## Host: take a Path node (PathRules.take decides). More max health heals by the amount gained.
func take_path_node(index: int, in_break: bool, steps_per_break: int = 1) -> bool:
	var old_max: int = health.max_health
	if not PathRules.take(path_tree, path, index, in_break, steps_per_break):
		return false
	_apply(false)
	health.heal(health.max_health - old_max)
	return true


## Host: atomically take an ordered sequence of Path nodes; heals by any max health gained.
func take_path_batch(indices: PackedInt32Array, in_break: bool, steps_per_break: int = 0) -> bool:
	var old_max: int = health.max_health
	if not PathRules.take_batch(path_tree, path, indices, in_break, steps_per_break):
		return false
	_apply(false)
	health.heal(health.max_health - old_max)
	return true


## Host: refund one owned Path node if connectivity and rules allow.
func refund_path_node(index: int, in_break: bool, allow_respec: bool = true) -> bool:
	if not PathRules.refund(path_tree, path, index, in_break, allow_respec):
		return false
	_apply(false)
	return true


## Host: refund the whole Path if respec is enabled.
func respec_path(in_break: bool, allow_respec: bool = true, refund_ratio: float = 1.0) -> bool:
	if not PathRules.respec_all(path_tree, path, in_break, allow_respec, refund_ratio):
		return false
	_apply(false)
	return true


## Clients: the Path from a snapshot; recomputes the stats when the owned nodes changed.
func load_path(owned_mask: PackedByteArray, cores: int, steps_used: int) -> void:
	path.cores = cores
	path.steps_used = steps_used
	if path.apply_owned_mask(owned_mask):
		_apply(false)


## What shop upgrades cost this player (Path + Banker discounts), 1 = full price.
func shop_price_multiplier() -> float:
	return path_mods.shop_price_multiplier * pet_mods.shop_discount * shop_discount_aura


## Clients (from snapshots) or single-source callers: set the default buff source.
func set_buffs(fire_rate: float, move: float) -> void:
	set_buff_source(&"default", fire_rate, move, 0.0)


## Host: register or clear one named buff source (e.g. &"soldier", &"path") without clobbering
## others. Recomputes stats only when predicted fire_rate_bonus or move_bonus changes.
func set_buff_source(
	source: StringName, fire_rate: float, move: float, damage: float = 0.0
) -> void:
	if is_zero_approx(fire_rate) and is_zero_approx(move) and is_zero_approx(damage):
		_buff_sources.erase(source)
	else:
		_buff_sources[source] = [fire_rate, move, damage]
	if _recompute_buff_totals():
		_apply(false)


## The pet, or null.
func pet() -> PetData:
	return pets.pet(pet_index)


## Clients: the pet from a snapshot (`pet` = index + 1, 0 = none).
func load_pet(pet_code: int, tier: int, branch: int = 0) -> void:
	var new_index: int = pet_code - 1 if pets.is_pet_index(pet_code - 1) else -1
	var new_tier: int = clampi(tier, 0, PetData.TIERS) if new_index >= 0 else 0
	var new_branch: int = clampi(branch, 0, 1) if new_tier >= PetData.FORK_TIER else 0
	if new_index == pet_index and new_tier == pet_tier and new_branch == pet_branch:
		return
	pet_index = new_index
	pet_tier = new_tier
	pet_branch = new_branch
	_apply(false)


## Back to the starting weapon (alone, in its slot) with no upgrades, no pet and an empty Path.
func reset() -> void:
	arsenal.hold_starting_gun()
	levels.fill(0)
	pet_index = -1
	pet_tier = 0
	pet_branch = 0
	aura_flags = 0
	damage_multiplier = 1.0
	shop_discount_aura = 1.0
	_buff_sources.clear()
	fire_rate_bonus = 0.0
	move_bonus = 0.0
	damage_bonus = 0.0
	path.reset()
	_apply(true)


## Other clients: the gun in hand and the upgrades from a snapshot (only does work when they
## changed). Others don't learn the other slots.
func load_state(held: int, state_levels: PackedByteArray) -> void:
	var weapon_changed: bool = arsenal.show_held(held)
	if not weapon_changed and state_levels == levels:
		return
	levels = state_levels.duplicate()
	levels.resize(ShopCatalog.MAX_UPGRADES)
	_apply(weapon_changed)


## Owner client: atomically apply weapon, upgrades, pet, Path, and buffs from a snapshot in one
## pass so max_health and weapon stats are current before health/weapon restore runs.
func apply_snapshot(state: PlayerNetState) -> void:
	var weapon_changed: bool = arsenal.load_slots(
		state.slot_weapons, state.active_slot, state.slot_ammo, state.owned_weapons
	)
	var dirty: bool = weapon_changed or state.upgrade_levels != levels
	if state.upgrade_levels != levels:
		levels = state.upgrade_levels.duplicate()
		levels.resize(ShopCatalog.MAX_UPGRADES)
	var new_pet: int = state.pet - 1 if pets.is_pet_index(state.pet - 1) else -1
	var new_tier: int = clampi(state.pet_tier, 0, PetData.TIERS) if new_pet >= 0 else 0
	var new_branch: int = clampi(state.pet_branch, 0, 1) if new_tier >= PetData.FORK_TIER else 0
	if new_pet != pet_index or new_tier != pet_tier or new_branch != pet_branch:
		pet_index = new_pet
		pet_tier = new_tier
		pet_branch = new_branch
		dirty = true
	aura_flags = state.aura_flags
	path.cores = state.cores
	path.steps_used = state.path_steps_used
	if path.apply_owned_mask(state.path_owned):
		dirty = true
	_buff_sources.clear()
	var fire: float = state.buff_fire / 100.0
	var move: float = state.buff_move / 100.0
	if not is_zero_approx(fire) or not is_zero_approx(move):
		_buff_sources[&"default"] = [fire, move, 0.0]
	if _recompute_buff_totals():
		dirty = true
	if dirty:
		_apply(weapon_changed)


func level(upgrade_index: int) -> int:
	return levels[upgrade_index] if upgrade_index >= 0 and upgrade_index < levels.size() else 0


func max_level(upgrade_index: int) -> int:
	if upgrade_index < 0 or upgrade_index >= catalog.upgrades.size():
		return 0
	return catalog.upgrades[upgrade_index].max_level


func _recompute_buff_totals() -> bool:
	var fire: float = 0.0
	var move: float = 0.0
	var damage: float = 0.0
	for entry in _buff_sources.values():
		fire += float(entry[0])
		move += float(entry[1])
		damage += float(entry[2])
	fire = maxf(fire, 0.0)
	move = maxf(move, 0.0)
	damage = maxf(damage, 0.0)
	var changed: bool = (
		not is_equal_approx(fire, fire_rate_bonus) or not is_equal_approx(move, move_bonus)
	)
	fire_rate_bonus = fire
	move_bonus = move
	damage_bonus = damage
	return changed


func _apply(new_weapon: bool) -> void:
	var base_weapon := arsenal.current_weapon()
	path_mods = PathModifiers.compile(path_tree, path.owned_mask, base_weapon, pet())
	pet_mods = PetModifiers.compile(pet(), pet_tier, pet_branch)
	var bonuses: PackedFloat32Array = path_mods.stat_bonuses
	var stats := PlayerStats.effective_weapon(
		base_weapon, catalog, levels, bonuses, path_mods, pet_mods
	)
	stats.fire_rate *= 1.0 + fire_rate_bonus
	if weapon != null:
		if new_weapon:
			weapon.equip(stats)
		else:
			weapon.set_stats(stats)
	if look != null:
		look.pose = stats.pose
		look.held_model = stats.held_model
	if _base_player != null:
		effective_player = PlayerStats.effective_player(
			_base_player, catalog, levels, bonuses, pet_mods
		)
		effective_player.move_speed *= 1.0 + move_bonus
		if health != null:
			health.max_health = effective_player.max_health
			health.damage_taken_multiplier = (
				path_mods.damage_taken_multiplier * pet_mods.damage_taken_mult
			)
