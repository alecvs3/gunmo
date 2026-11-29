class_name PlayerLoadout
extends Node
## What a player carries and has bought: its weapon (index into the ShopCatalog) and its
## upgrade levels. PlayerStats turns them into the numbers the components use, the same way on
## every peer, so the predicting owner always uses exactly the host's stats. The host changes
## the loadout; clients load it from snapshots.

@export var weapon: WeaponComponent
@export var health: HealthComponent
## Shows the weapon's pose and held model, so everyone can see what you carry.
@export var look: PlayerLook

var catalog: ShopCatalog = ShopCatalog.load_default()
var pets: PetCatalog = PetCatalog.load_default()
var path_tree: PathTree = PathTree.load_default()
## Waves: the Path nodes owned, the Cores to spend and whether this break's step is used. The
## owned nodes' StatEffects change the stats, so they travel in the snapshot like upgrades.
var path := PathProgress.new()
## Waves: the pet (index into the PetCatalog, -1 = none) and how many of its tiers are bought.
var pet_index: int = -1
var pet_tier: int = 0
## Timed buffs from pets (0.15 = 15% more): fire rate and move speed. They change simulate(), so
## the snapshot carries them to the predicting owner.
var fire_rate_bonus: float = 0.0
var move_bonus: float = 0.0
## The gun in each slot and which one is in hand (the owner's snapshot carries all of it).
var slots := WeaponSlots.new()
## The gun in hand (index into the ShopCatalog's weapons); what others see you carry.
var weapon_index: int:
	get:
		return slots.active_weapon()
## One level per catalog upgrade (fixed size, so it fits the snapshot).
var levels := PackedByteArray()
## The player's base data with upgrades applied (move speed, max health).
var effective_player: PlayerData

var _base_player: PlayerData


func _init() -> void:
	levels.resize(ShopCatalog.MAX_UPGRADES)
	_hold_starting_gun()


## Called by the player with its base data, before anything reads effective_player.
func configure(base_player: PlayerData) -> void:
	_base_player = base_player
	_apply(true)


## Host: put a gun in its slot (replacing what was there) and take it in hand, with a full
## magazine; upgrades carry over. The gun put away keeps its ammo.
func equip_weapon(index: int) -> void:
	if not catalog.is_weapon_index(index):
		return
	var slot: int = catalog.weapon(index).slot
	slots.ammo[slots.active] = weapon.ammo
	slots.put(slot, index)
	slots.active = slot
	_apply(true)


## Host: hold only this gun, every other slot empty (a mode with one gun at a time).
func equip_only(index: int) -> void:
	if catalog.is_weapon_index(index):
		slots.clear()
		equip_weapon(index)


## Host and predicting owner (Player.simulate): take the gun in `slot` in hand. It comes out
## with the ammo it was put away with and can't fire for `swap_time` seconds; a reload in
## progress is cancelled. Returns false when there's nothing to switch to.
func switch_to(slot: int, swap_time: float) -> bool:
	if not slots.can_switch(slot):
		return false
	slots.ammo[slots.active] = weapon.ammo
	slots.active = slot
	_apply(true)
	weapon.ammo = slots.ammo_in(slot, weapon.weapon_data.magazine_size)
	weapon.cooldown_left = swap_time
	return true


## The gun already in the slot weapon `index` goes in (WeaponSlots.EMPTY if none): buying it
## again is refused.
func held_in_slot_of(index: int) -> int:
	return slots.weapon(catalog.weapon(index).slot) if catalog.is_weapon_index(index) else -1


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


## Host: take a Path node (PathRules.take decides). More max health heals by the amount gained.
func take_path_node(index: int, in_break: bool) -> bool:
	var old_max: int = health.max_health
	if not PathRules.take(path_tree, path, index, in_break):
		return false
	_apply(false)
	health.heal(health.max_health - old_max)
	return true


## Clients: the Path from a snapshot; recomputes the stats when the owned nodes changed.
func load_path(owned: int, cores: int, stepped: bool) -> void:
	path.cores = cores
	path.stepped = stepped
	if owned != path.owned:
		path.owned = owned
		_apply(false)


## What shop upgrades cost this player (the Path's discounts), 1 = full price.
func shop_price_multiplier() -> float:
	return path_tree.shop_price_multiplier(path.owned)


## Host (from pets) and clients (from snapshots): the buffs; recomputes the stats on a change.
func set_buffs(fire_rate: float, move: float) -> void:
	if is_equal_approx(fire_rate, fire_rate_bonus) and is_equal_approx(move, move_bonus):
		return
	fire_rate_bonus = fire_rate
	move_bonus = move
	_apply(false)


## The pet, or null.
func pet() -> PetData:
	return pets.pet(pet_index)


## Clients: the pet from a snapshot (`pet` = index + 1, 0 = none).
func load_pet(pet: int, tier: int) -> void:
	pet_index = pet - 1 if pets.is_pet_index(pet - 1) else -1
	pet_tier = clampi(tier, 0, PetData.TIERS) if pet_index >= 0 else 0


## Back to the starting weapon (alone, in its slot) with no upgrades, no pet and an empty Path.
func reset() -> void:
	_hold_starting_gun()
	levels.fill(0)
	pet_index = -1
	pet_tier = 0
	path.reset()
	_apply(true)


## Clients: take the host's loadout from a snapshot (only does work when it changed). Others
## only learn the gun in hand (`held`); the owner also gets every slot (`state_slots`).
func load_state(held: int, state_levels: PackedByteArray, state_slots: WeaponSlots = null) -> void:
	var before: int = weapon_index
	if state_slots != null and catalog.is_weapon_index(state_slots.active_weapon()):
		slots = state_slots
	elif state_slots == null and held != weapon_index and catalog.is_weapon_index(held):
		slots.clear()
		slots.put(catalog.weapon(held).slot, held)
		slots.active = catalog.weapon(held).slot
	var weapon_changed: bool = weapon_index != before
	if not weapon_changed and state_levels == levels:
		return
	levels = state_levels.duplicate()
	levels.resize(ShopCatalog.MAX_UPGRADES)
	_apply(weapon_changed)


func level(upgrade_index: int) -> int:
	return levels[upgrade_index] if upgrade_index >= 0 and upgrade_index < levels.size() else 0


func max_level(upgrade_index: int) -> int:
	if upgrade_index < 0 or upgrade_index >= catalog.upgrades.size():
		return 0
	return catalog.upgrades[upgrade_index].max_level


func current_weapon() -> WeaponData:
	return catalog.weapon(weapon_index)


## Weapon 0 alone, in its own slot and in hand.
func _hold_starting_gun() -> void:
	var slot: int = catalog.weapon(0).slot
	slots.clear()
	slots.put(slot, 0)
	slots.active = slot


func _apply(new_weapon: bool) -> void:
	var bonuses: PackedFloat32Array = path_tree.stat_bonuses(path.owned)
	var stats: WeaponData = PlayerStats.effective_weapon(current_weapon(), catalog, levels, bonuses)
	stats.fire_rate *= 1.0 + fire_rate_bonus
	if new_weapon:
		weapon.equip(stats)
	else:
		weapon.set_stats(stats)
	look.pose = stats.pose
	look.held_model = stats.held_model
	if _base_player != null:
		effective_player = PlayerStats.effective_player(_base_player, catalog, levels, bonuses)
		effective_player.move_speed *= 1.0 + move_bonus
		health.max_health = effective_player.max_health
