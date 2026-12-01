class_name ShopSeen
extends RefCounted
## What the shop showed last refresh: the gun in each slot and every upgrade level. Comparing it
## with the next one tells which purchase the host just confirmed, so only that card or dot pops
## (switching guns with 1/2/3 changes no slot, so it pops nothing).

var slot_weapons := PackedByteArray()
var levels: Array[int] = []
## How many of the consumable in the utility slot (grenades) the player carried.
var utility_count: int = 0


static func from_loadout(loadout: PlayerLoadout, upgrade_count: int) -> ShopSeen:
	var seen := ShopSeen.new()
	seen.slot_weapons = loadout.arsenal.slots.weapons.duplicate()
	var utility: int = loadout.arsenal.slots.weapon(WeaponData.Slot.UTILITY)
	seen.utility_count = loadout.arsenal.count_of(utility, loadout.weapon)
	for i in upgrade_count:
		seen.levels.append(loadout.level(i))
	return seen


## The weapon index put in a slot since this was seen, or -1 if no slot changed.
func weapon_bought(now: ShopSeen) -> int:
	for slot in mini(slot_weapons.size(), now.slot_weapons.size()):
		var index: int = now.slot_weapons[slot]
		if index != slot_weapons[slot] and index != WeaponSlots.EMPTY:
			return index
	return -1


## Whether one more consumable (grenade) was bought since this was seen.
func supply_bought(now: ShopSeen) -> bool:
	return now.utility_count > utility_count


## Whether upgrade `index` gained a level since this was seen.
func level_bought(now: ShopSeen, index: int) -> bool:
	if index < 0 or index >= levels.size() or index >= now.levels.size():
		return false
	return now.levels[index] > levels[index]
