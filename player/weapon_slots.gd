class_name WeaponSlots
extends RefCounted
## Which gun a player carries in each slot (primary, secondary, utility), which slot is in its
## hands, and the ammo left in the holstered guns. Pure, so the host and the predicting owner
## switch the same way. The gun in hand keeps its live ammo in the WeaponComponent; its entry in
## `ammo` is only written when it is put away.

const COUNT: int = 3
## No gun in this slot (fits the u8 the snapshot uses).
const EMPTY: int = 255
## A holstered gun that has never been fired since it was put in: full magazine.
const FULL: int = 65535

## Weapon index (ShopCatalog) per WeaponData.Slot, EMPTY when there's none.
var weapons := PackedByteArray()
## Ammo per slot while holstered (FULL = a full magazine).
var ammo := PackedInt32Array()
## The slot in hand (a WeaponData.Slot).
var active: int = 0


func _init() -> void:
	weapons.resize(COUNT)
	ammo.resize(COUNT)
	clear()


## Slots as a snapshot carries them (sizes and the active slot are checked, so a short or odd
## state can't break the loadout).
static func from_state(
	state_weapons: PackedByteArray, state_active: int, state_ammo: PackedInt32Array
) -> WeaponSlots:
	var slots := WeaponSlots.new()
	for slot in mini(COUNT, state_weapons.size()):
		slots.weapons[slot] = state_weapons[slot]
	for slot in mini(COUNT, state_ammo.size()):
		slots.ammo[slot] = clampi(state_ammo[slot], 0, FULL)
	slots.active = state_active if is_slot(state_active) else 0
	return slots


## Nothing in any slot.
func clear() -> void:
	weapons.fill(EMPTY)
	ammo.fill(FULL)
	active = 0


## Puts weapon `index` in `slot` with a full magazine (replacing what was there).
func put(slot: int, index: int) -> void:
	if is_slot(slot):
		weapons[slot] = clampi(index, 0, EMPTY)
		ammo[slot] = FULL


## Only weapon `index`, in `slot` and in hand.
func hold_only(slot: int, index: int) -> void:
	clear()
	put(slot, index)
	active = slot if is_slot(slot) else 0


static func is_slot(slot: int) -> bool:
	return slot >= 0 and slot < COUNT


## The weapon index in `slot`, or EMPTY.
func weapon(slot: int) -> int:
	return weapons[slot] if is_slot(slot) else EMPTY


func active_weapon() -> int:
	return weapon(active)


func holds(index: int) -> bool:
	return index != EMPTY and weapons.has(index)


## Whether switching to `slot` would do anything: a real slot, not the one in hand, not empty.
func can_switch(slot: int) -> bool:
	return is_slot(slot) and slot != active and weapons[slot] != EMPTY


## The next filled slot after the active one going `step` (+1 or -1) round, or the active slot
## when no other slot holds a gun (mouse wheel).
func cycled(step: int) -> int:
	for i in range(1, COUNT):
		var slot: int = posmod(active + step * i, COUNT)
		if weapons[slot] != EMPTY:
			return slot
	return active


## The holstered ammo for `slot` within `magazine` (FULL becomes a full magazine).
func ammo_in(slot: int, magazine: int) -> int:
	if not is_slot(slot) or ammo[slot] == FULL:
		return magazine
	return mini(ammo[slot], magazine)
