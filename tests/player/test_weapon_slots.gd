extends GutTest
## Weapon slots (#221): what goes where, switching with its delay and kept magazines, upgrades on
## both guns, and the slot request inside an InputCommand.

const SWAP_TIME: float = 0.3
const SMG: int = 1
const SHOTGUN: int = 2
const PRIMARY: int = WeaponData.Slot.PRIMARY
const SECONDARY: int = WeaponData.Slot.SECONDARY
const UTILITY: int = WeaponData.Slot.UTILITY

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


func test_only_sidearms_are_secondary() -> void:
	for index in catalog.weapons.size():
		var data: WeaponData = catalog.weapon(index)
		var sidearm: bool = data.display_name in ["Pistol", "Revolver", "Machine Pistol"]
		var expected: int = SECONDARY if sidearm else PRIMARY
		if data.consumable:
			expected = UTILITY
		assert_eq(int(data.slot), expected, data.display_name)


func test_start_with_the_pistol_in_hand_and_no_primary() -> void:
	assert_eq(loadout.arsenal.slots.active, SECONDARY)
	assert_eq(loadout.weapon_index, 0)
	assert_eq(loadout.arsenal.slots.weapon(PRIMARY), WeaponSlots.EMPTY)
	assert_false(loadout.arsenal.switch_to(PRIMARY, SWAP_TIME, weapon), "nothing to switch to")


func test_buying_a_primary_keeps_the_pistol() -> void:
	weapon.ammo = 5
	loadout.equip_weapon(SMG)
	assert_eq(loadout.arsenal.slots.active, PRIMARY, "a bought gun comes out in hand")
	assert_eq(loadout.weapon_index, SMG)
	assert_eq(loadout.arsenal.slots.weapon(SECONDARY), 0)
	assert_eq(weapon.ammo, catalog.weapon(SMG).magazine_size)
	assert_true(loadout.arsenal.switch_to(SECONDARY, SWAP_TIME, weapon))
	assert_eq(weapon.ammo, 5, "the pistol kept its magazine")


func test_switching_keeps_each_magazine_and_waits() -> void:
	loadout.equip_weapon(SMG)
	weapon.ammo = 7
	assert_true(loadout.arsenal.switch_to(SECONDARY, SWAP_TIME, weapon))
	assert_eq(loadout.weapon_index, 0)
	assert_eq(weapon.ammo, catalog.weapon(0).magazine_size, "never-fired pistol: full")
	assert_almost_eq(weapon.cooldown_left, SWAP_TIME, 0.0001)
	assert_false(weapon.can_fire(), "swap delay")
	weapon.ammo = 3
	assert_true(loadout.arsenal.switch_to(PRIMARY, SWAP_TIME, weapon))
	assert_eq(weapon.ammo, 7, "SMG came back with what it had")
	assert_true(loadout.arsenal.switch_to(SECONDARY, SWAP_TIME, weapon))
	assert_eq(weapon.ammo, 3, "and so did the pistol")


func test_switching_cancels_a_reload() -> void:
	loadout.equip_weapon(SMG)
	weapon.ammo = 1
	weapon.start_reload()
	assert_true(weapon.is_reloading())
	loadout.arsenal.switch_to(SECONDARY, SWAP_TIME, weapon)
	loadout.arsenal.switch_to(PRIMARY, SWAP_TIME, weapon)
	assert_false(weapon.is_reloading())
	assert_eq(weapon.ammo, 1, "no free reload from swapping")


func test_can_fire_again_after_the_swap_time() -> void:
	loadout.equip_weapon(SMG)
	loadout.arsenal.switch_to(SECONDARY, SWAP_TIME, weapon)
	var tick: float = 1.0 / 60.0
	var ticks: int = 0
	while not weapon.step(tick, true, false):
		ticks += 1
		assert_lt(ticks, 60, "fires within a second")
		if ticks >= 60:
			return
	assert_almost_eq(ticks, roundi(SWAP_TIME * 60.0), 1)


func test_switching_to_the_slot_in_hand_or_an_empty_one_does_nothing() -> void:
	loadout.equip_weapon(SMG)
	weapon.ammo = 4
	assert_false(loadout.arsenal.switch_to(PRIMARY, SWAP_TIME, weapon))
	assert_false(loadout.arsenal.switch_to(UTILITY, SWAP_TIME, weapon))
	assert_false(loadout.arsenal.switch_to(9, SWAP_TIME, weapon))
	assert_eq(weapon.ammo, 4)
	assert_almost_eq(weapon.cooldown_left, 0.0, 0.0001)


func test_a_new_primary_replaces_the_old_one() -> void:
	loadout.equip_weapon(SMG)
	loadout.equip_weapon(SHOTGUN)
	assert_eq(loadout.arsenal.slots.weapon(PRIMARY), SHOTGUN)
	assert_false(loadout.arsenal.slots.holds(SMG))
	assert_eq(loadout.arsenal.held_in_slot_of(SMG), SHOTGUN)
	assert_eq(loadout.arsenal.held_in_slot_of(0), 0)


func test_upgrades_apply_to_both_guns() -> void:
	loadout.equip_weapon(SMG)
	loadout.add_level(0)  # Damage
	var smg: WeaponData = catalog.weapon(SMG)
	assert_eq(weapon.weapon_data.damage, smg.damage + smg.damage_per_level)
	loadout.arsenal.switch_to(SECONDARY, SWAP_TIME, weapon)
	var pistol: WeaponData = catalog.weapon(0)
	assert_eq(weapon.weapon_data.damage, pistol.damage + pistol.damage_per_level)


func test_equip_only_leaves_one_gun() -> void:
	loadout.equip_weapon(SMG)
	loadout.arsenal.equip_only(0)
	assert_eq(loadout.weapon_index, 0)
	assert_eq(loadout.arsenal.slots.weapon(PRIMARY), WeaponSlots.EMPTY)
	loadout.arsenal.equip_only(SHOTGUN)
	assert_eq(
		loadout.arsenal.slots.weapon(SECONDARY), WeaponSlots.EMPTY, "Gun Game: ladder gun only"
	)
	assert_false(loadout.arsenal.switch_to(SECONDARY, SWAP_TIME, weapon))


func test_reset_goes_back_to_the_pistol_alone() -> void:
	loadout.equip_weapon(SMG)
	loadout.reset()
	assert_eq(loadout.weapon_index, 0)
	assert_eq(loadout.arsenal.slots.weapon(PRIMARY), WeaponSlots.EMPTY)


func test_owner_snapshot_restores_every_slot() -> void:
	loadout.equip_weapon(SMG)
	weapon.ammo = 6
	loadout.arsenal.switch_to(SECONDARY, SWAP_TIME, weapon)
	var slots: WeaponSlots = loadout.arsenal.slots
	var saved_weapons: PackedByteArray = slots.weapons.duplicate()
	var saved_ammo: PackedInt32Array = slots.ammo.duplicate()
	var saved_active: int = slots.active
	loadout.reset()
	var changed: bool = loadout.arsenal.load_slots(saved_weapons, saved_active, saved_ammo)
	assert_false(changed, "the pistol is in hand on both sides")
	assert_eq(loadout.arsenal.slots.weapon(PRIMARY), SMG)
	assert_true(loadout.arsenal.switch_to(PRIMARY, SWAP_TIME, weapon))
	assert_eq(weapon.ammo, 6)


func test_others_learn_only_the_gun_in_hand() -> void:
	loadout.load_state(SMG, loadout.levels)
	assert_eq(loadout.weapon_index, SMG)
	assert_eq(weapon.weapon_data.display_name, catalog.weapon(SMG).display_name)


func test_cycling_skips_empty_slots() -> void:
	var slots := WeaponSlots.new()
	slots.put(PRIMARY, SMG)
	slots.put(SECONDARY, 0)
	slots.active = PRIMARY
	assert_eq(slots.cycled(1), SECONDARY)
	assert_eq(slots.cycled(-1), SECONDARY, "the utility slot is empty")
	slots.put(UTILITY, SHOTGUN)
	assert_eq(slots.cycled(-1), UTILITY, "wraps round")
	var alone := WeaponSlots.new()
	alone.put(SECONDARY, 0)
	alone.active = SECONDARY
	assert_eq(alone.cycled(1), SECONDARY, "nothing else to go to")


func test_odd_snapshot_slots_are_made_safe() -> void:
	var slots := WeaponSlots.from_state(PackedByteArray([1]), 99, PackedInt32Array([-5]))
	assert_eq(slots.active, 0)
	assert_eq(slots.weapon(0), 1)
	assert_eq(slots.weapon(2), WeaponSlots.EMPTY)
	assert_eq(slots.ammo_in(0, 10), 0)
	assert_eq(slots.ammo_in(1, 10), 10, "missing entries are full")


func test_slot_request_round_trips_in_a_command() -> void:
	for request in [
		InputCommand.NO_SLOT, 0, 1, 2, InputCommand.NEXT_SLOT, InputCommand.PREVIOUS_SLOT
	]:
		var command := InputCommand.new()
		command.buttons = InputCommand.FIRE | InputCommand.REVIVE
		command.request_slot(request)
		var back: InputCommand = InputCommand.decode_batch(InputCommand.encode_batch([command]))[0]
		assert_eq(back.sanitized().slot_request(), request)
		assert_true(back.has(InputCommand.FIRE), "other buttons untouched")
		assert_true(back.has(InputCommand.REVIVE))


func test_unknown_slot_values_mean_no_switch() -> void:
	var command := InputCommand.new()
	command.buttons = 7 << InputCommand.SLOT_SHIFT
	assert_eq(command.sanitized().slot_request(), InputCommand.NO_SLOT)


func test_a_held_slot_cant_be_bought_again() -> void:
	loadout.equip_weapon(SMG)
	var problem: String = ShopRules.check_weapon(
		true, catalog, SMG, loadout.arsenal.held_in_slot_of(SMG), 99999
	)
	assert_eq(problem, "Already equipped.")
	var pistol: String = ShopRules.check_weapon(
		true, catalog, 0, loadout.arsenal.held_in_slot_of(0), 99999
	)
	assert_eq(pistol, "Already equipped.", "the pistol is still in its slot")
	var other: String = ShopRules.check_weapon(
		true, catalog, SHOTGUN, loadout.arsenal.held_in_slot_of(SHOTGUN), 99999
	)
	assert_eq(other, "")
