class_name ShopRules
extends RefCounted
## When a purchase is allowed. Pure, so every rule is unit-tested; the host runs these on
## every purchase request (clients only use them to grey out buttons).

const KIND_UPGRADE: int = 0
const KIND_WEAPON: int = 1
## Buy a pet's next tier (a different pet starts again at tier 1).
const KIND_PET: int = 2
## Select the Tier 3 specialization fork (index 0 = Branch A, 1 = Branch B).
const KIND_PET_BRANCH: int = 3


## "" if the next level may be bought, otherwise why not. `discount` multiplies upgrade prices
## (the Path's EconomyEffects; 1 = full price).
static func check_upgrade(
	shop_open: bool,
	catalog: ShopCatalog,
	index: int,
	level: int,
	credits: int,
	discount: float = 1.0
) -> String:
	if not shop_open:
		return "The shop is only open between waves."
	if not catalog.is_upgrade_index(index):
		return "No such upgrade."
	var upgrade: UpgradeData = catalog.upgrades[index]
	if level >= upgrade.max_level:
		return "Already at the highest level."
	if credits < upgrade.cost(level, discount):
		return "Not enough credits."
	return ""


## "" if the weapon may be bought, otherwise why not. `current_index` is the gun already in the
## slot this weapon goes in (PlayerArsenal.held_in_slot_of); an `owned` gun (bought earlier this
## run, PlayerArsenal.owns) is equipped again for free.
static func check_weapon(
	shop_open: bool,
	catalog: ShopCatalog,
	index: int,
	current_index: int,
	credits: int,
	discount: float = 1.0,
	owned: bool = false
) -> String:
	if not shop_open:
		return "The shop is only open between waves."
	if not catalog.is_weapon_index(index):
		return "No such weapon."
	if index == current_index:
		return "Already equipped."
	if credits < weapon_cost(catalog, index, discount, owned):
		return "Not enough credits."
	return ""


## What equipping the weapon takes from the wallet: nothing for an owned gun.
static func weapon_cost(
	catalog: ShopCatalog, index: int, discount: float = 1.0, owned: bool = false
) -> int:
	return 0 if owned else weapon_price(catalog, index, discount)


## "" if one more of consumable `index` (a grenade) may be bought, otherwise why not. `count` is
## how many the player carries (PlayerArsenal.count_of); at most its magazine_size.
static func check_consumable(
	shop_open: bool,
	catalog: ShopCatalog,
	index: int,
	count: int,
	credits: int,
	discount: float = 1.0
) -> String:
	if not shop_open:
		return "The shop is only open between waves."
	if not catalog.is_weapon_index(index) or not catalog.weapons[index].consumable:
		return "No such item."
	if count >= catalog.weapons[index].magazine_size:
		return "Carrying the most."
	if credits < weapon_price(catalog, index, discount):
		return "Not enough credits."
	return ""


static func weapon_price(catalog: ShopCatalog, index: int, discount: float = 1.0) -> int:
	var base: int = catalog.weapons[index].price
	return maxi(roundi(base * discount), 1) if base > 0 else 0


## Credits the purchase costs (assumes it was allowed); `discount` applies to upgrades only.
static func price(
	catalog: ShopCatalog, kind: int, index: int, level: int, discount: float = 1.0
) -> int:
	if kind == KIND_UPGRADE:
		return catalog.upgrades[index].cost(level, discount)
	return catalog.weapons[index].price


## "" if the pet's next tier may be bought, otherwise why not. `current_pet` and `tier` are
## the pet you have now (-1 and 0 = none); another pet starts again at its first tier.
static func check_pet(
	shop_open: bool,
	pets: PetCatalog,
	index: int,
	current_pet: int,
	tier: int,
	credits: int,
	discount: float = 1.0
) -> String:
	if not shop_open:
		return "The shop is only open between waves."
	if not pets.is_pet_index(index):
		return "No such pet."
	var cost: int = pet_price(pets, index, current_pet, tier, discount)
	if cost < 0:
		return "Already at the highest tier."
	if credits < cost:
		return "Not enough credits."
	return ""


## "" if the player may pick Tier 3 fork `branch` (0 or 1).
static func check_pet_branch(shop_open: bool, current_pet: int, tier: int, branch: int) -> String:
	if not shop_open:
		return "The shop is only open between waves."
	if current_pet < 0 or tier < PetData.FORK_TIER:
		return "Requires Tier 3 pet."
	if branch != 0 and branch != 1:
		return "Invalid specialization."
	return ""


## Credits the pet's next tier costs (-1 = all bought).
static func pet_price(
	pets: PetCatalog, index: int, current_pet: int, tier: int, discount: float = 1.0
) -> int:
	var owned: int = tier if index == current_pet else 0
	return pets.pets[index].next_price(owned, discount)
