class_name PlayerArsenal
extends RefCounted
## The guns a player carries (WeaponSlots: one per slot, the slot in hand, holstered magazines)
## and every change to them: buying into a slot, one-gun modes, switching, snapshots. Owned by
## the PlayerLoadout, which recomputes the stats (`_restat`) whenever the gun in hand changes.
## The same calls run on the host and the predicting owner, so both switch alike.

## Owned guns fit a u32 in the owner's snapshot; guns past this are never free to re-equip.
const MAX_OWNED: int = 32

var slots := WeaponSlots.new()
var catalog: ShopCatalog
## Waves: every gun bought this run, one bit per catalog index. Equipping an owned gun again is
## free; a new run (PlayerLoadout.reset) forgets them.
var owned: int = 0

## Called with `true` when another gun is in hand (PlayerLoadout._apply: new stats, full
## magazine, pose).
var _restat: Callable


func _init(shop_catalog: ShopCatalog, restat: Callable) -> void:
	catalog = shop_catalog
	_restat = restat
	hold_starting_gun()


## The gun in hand (index into the ShopCatalog's weapons).
func weapon_index() -> int:
	return slots.active_weapon()


func current_weapon() -> WeaponData:
	return catalog.weapon(weapon_index())


## The gun in the primary slot (WeaponSlots.EMPTY if none): what bots shop against.
func primary() -> int:
	return slots.weapon(WeaponData.Slot.PRIMARY)


## Weapon 0 alone, in its own slot and in hand, and owning nothing else (no restat: the
## caller does it).
func hold_starting_gun() -> void:
	slots.hold_only(catalog.weapon(0).slot, 0)
	owned = _bit(0)


## Whether weapon `index` was bought this run (so equipping it again is free).
func owns(index: int) -> bool:
	return catalog.is_weapon_index(index) and owned & _bit(index) != 0


## Host: a gun into its slot and in hand with a full magazine; the gun put away keeps
## `ammo_now`, what the one in hand had left.
func equip(index: int, ammo_now: int) -> void:
	if catalog.is_weapon_index(index):
		slots.ammo[slots.active] = ammo_now
		slots.put(catalog.weapon(index).slot, index)
		slots.active = catalog.weapon(index).slot
		owned |= _bit(index)
		_restat.call(true)


## Host: hold only this gun, every other slot empty (a mode with one gun at a time).
func equip_only(index: int) -> void:
	if catalog.is_weapon_index(index):
		slots.hold_only(catalog.weapon(index).slot, index)
		owned = _bit(index)
		_restat.call(true)


## Host and predicting owner (Player.simulate): take the gun in `slot` in hand. It comes out
## with the ammo it was put away with and can't fire for `swap_time` seconds; a reload in
## progress is cancelled. Returns false when there's nothing to switch to.
func switch_to(slot: int, swap_time: float, weapon: WeaponComponent) -> bool:
	if not slots.can_switch(slot):
		return false
	slots.ammo[slots.active] = weapon.ammo
	slots.active = slot
	_restat.call(true)
	weapon.ammo = slots.ammo_in(slot, weapon.weapon_data.magazine_size)
	weapon.cooldown_left = swap_time
	return true


## The gun already in the slot weapon `index` goes in (WeaponSlots.EMPTY if none, -1 for no such
## weapon): buying it again is refused.
func held_in_slot_of(index: int) -> int:
	return slots.weapon(catalog.weapon(index).slot) if catalog.is_weapon_index(index) else -1


## Other clients: they only learn the gun in hand. Returns whether it changed (no restat).
func show_held(held: int) -> bool:
	if held == weapon_index() or not catalog.is_weapon_index(held):
		return false
	slots.hold_only(catalog.weapon(held).slot, held)
	return true


## Owner: every slot and the owned guns from the host's snapshot (slots ignored if the gun in
## hand isn't a real weapon). Returns whether the gun in hand changed (no restat: the caller
## does it).
func load_slots(
	state_weapons: PackedByteArray,
	state_active: int,
	state_ammo: PackedInt32Array,
	state_owned: int = 0
) -> bool:
	var before: int = weapon_index()
	var loaded := WeaponSlots.from_state(state_weapons, state_active, state_ammo)
	if catalog.is_weapon_index(loaded.active_weapon()):
		slots = loaded
	owned = state_owned
	return weapon_index() != before


static func _bit(index: int) -> int:
	return 1 << index if index >= 0 and index < MAX_OWNED else 0
