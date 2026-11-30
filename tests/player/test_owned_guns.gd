extends GutTest
## Owned guns (#222): a gun bought this Waves run can be equipped again for free, the host
## refuses a free equip of a gun you never bought, and a new run forgets them.

const SMG: int = 1
const SHOTGUN: int = 2

var catalog: ShopCatalog
var weapon: WeaponComponent
var loadout: PlayerLoadout


func before_each() -> void:
	catalog = ShopCatalog.load_default()
	weapon = WeaponComponent.new()
	weapon.weapon_data = catalog.weapon(0)
	var health := HealthComponent.new()
	var look := PlayerLook.new()
	loadout = PlayerLoadout.new()
	loadout.weapon = weapon
	loadout.health = health
	loadout.look = look
	for node: Node in [weapon, health, look, loadout]:
		add_child_autofree(node)


func _check(index: int, credits: int) -> String:
	var arsenal: PlayerArsenal = loadout.arsenal
	return ShopRules.check_weapon(
		true, catalog, index, arsenal.held_in_slot_of(index), credits, 1.0, arsenal.owns(index)
	)


func test_start_owning_only_the_pistol() -> void:
	assert_true(loadout.arsenal.owns(0))
	assert_false(loadout.arsenal.owns(SMG))
	assert_false(loadout.arsenal.owns(-1), "no such gun")
	assert_false(loadout.arsenal.owns(999), "no such gun")


func test_a_replaced_gun_stays_owned_and_is_free_again() -> void:
	loadout.equip_weapon(SMG)
	loadout.equip_weapon(SHOTGUN)
	assert_eq(loadout.arsenal.primary(), SHOTGUN, "the shotgun replaced the SMG")
	assert_true(loadout.arsenal.owns(SMG))
	assert_eq(_check(SMG, 0), "", "equipping it again needs no credits")
	assert_eq(ShopRules.weapon_cost(catalog, SMG, 1.0, true), 0)


func test_a_gun_never_bought_still_costs_credits() -> void:
	loadout.equip_weapon(SMG)
	assert_eq(_check(SHOTGUN, 0), "Not enough credits.", "no free equip of a gun not owned")
	assert_eq(ShopRules.weapon_cost(catalog, SHOTGUN), catalog.weapon(SHOTGUN).price)


func test_an_owned_gun_in_its_slot_is_still_equipped() -> void:
	loadout.equip_weapon(SMG)
	assert_eq(_check(SMG, 99999), "Already equipped.")


func test_a_new_run_forgets_owned_guns() -> void:
	loadout.equip_weapon(SMG)
	loadout.reset()
	assert_false(loadout.arsenal.owns(SMG))
	assert_true(loadout.arsenal.owns(0))
	assert_eq(loadout.arsenal.primary(), WeaponSlots.EMPTY)


func test_owned_guns_travel_in_the_owner_snapshot() -> void:
	loadout.equip_weapon(SMG)
	loadout.equip_weapon(SHOTGUN)
	var state := PlayerNetState.new()
	state.slot_weapons = loadout.arsenal.slots.weapons.duplicate()
	state.active_slot = loadout.arsenal.slots.active
	state.slot_ammo = loadout.arsenal.slots.ammo.duplicate()
	state.owned_weapons = loadout.arsenal.owned
	var buffer := StreamPeerBuffer.new()
	state.encode(buffer)
	buffer.seek(0)
	var back := PlayerNetState.new()
	back.decode(buffer)
	var other := PlayerArsenal.new(catalog, func(_new_weapon: bool) -> void: pass)
	other.load_slots(back.slot_weapons, back.active_slot, back.slot_ammo, back.owned_weapons)
	assert_true(other.owns(SMG))
	assert_true(other.owns(SHOTGUN))
	assert_eq(other.primary(), SHOTGUN)


func test_every_shop_gun_fits_the_owned_mask() -> void:
	assert_true(catalog.weapons.size() <= PlayerArsenal.MAX_OWNED, "grow the u32 in the snapshot")


func test_card_says_owned_guns_can_be_equipped() -> void:
	var smg: WeaponData = catalog.weapon(SMG)
	assert_eq(ShopWeaponCard.price_text(smg, false, true), "Owned: Equip")
	assert_eq(ShopWeaponCard.price_text(smg, true, true), "Equipped", "in its slot wins")
	assert_eq(ShopWeaponCard.price_text(smg, false, false), "%d" % smg.price)
