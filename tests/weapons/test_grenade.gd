extends GutTest
## The frag grenade (#223): a consumable in the utility slot, bought one at a time up to its cap,
## thrown with left click, gliding to a stop and exploding on its fuse.

const UTILITY: int = WeaponData.Slot.UTILITY
const PRIMARY: int = WeaponData.Slot.PRIMARY
const SECONDARY: int = WeaponData.Slot.SECONDARY
const SMG: int = 1

var catalog: ShopCatalog
var grenade: int = -1
var weapon: WeaponComponent
var loadout: PlayerLoadout


func before_each() -> void:
	catalog = ShopCatalog.load_default()
	grenade = -1
	for i in catalog.weapons.size():
		if catalog.weapon(i).consumable:
			grenade = i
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


func _count() -> int:
	return loadout.arsenal.count_of(grenade, weapon)


func test_the_shop_sells_a_frag_grenade() -> void:
	assert_gt(grenade, 0, "a consumable is in the catalog")
	var data: WeaponData = catalog.weapon(grenade)
	assert_eq(int(data.slot), UTILITY)
	assert_true(data.explodes(), "it explodes")
	assert_eq(data.damage_type, DamageType.Type.BLAST)
	assert_gt(data.bullet_drag_time, 0.0, "it glides to a stop")
	var ladder: MatchSettings = load("res://modes/data/gun_game_match.tres")
	assert_false(data in ladder.ladder, "not in Gun Game")


func test_buying_adds_one_up_to_the_cap_without_changing_hands() -> void:
	var cap: int = catalog.weapon(grenade).magazine_size
	for i in cap:
		assert_eq(ShopRules.check_consumable(true, catalog, grenade, _count(), 99999), "")
		loadout.equip_weapon(grenade)
		assert_eq(_count(), i + 1)
	assert_eq(loadout.arsenal.slots.active, SECONDARY, "the pistol stays in hand")
	assert_eq(
		ShopRules.check_consumable(true, catalog, grenade, _count(), 99999), "Carrying the most."
	)
	assert_eq(ShopRules.check_consumable(true, catalog, grenade, 0, 0), "Not enough credits.")
	assert_eq(ShopRules.check_consumable(false, catalog, grenade, 0, 99999).is_empty(), false)
	assert_eq(ShopRules.check_consumable(true, catalog, SMG, 0, 99999), "No such item.")
	assert_false(loadout.arsenal.owns(grenade), "grenades are never free")


func test_buying_while_holding_it_adds_to_the_hand() -> void:
	loadout.equip_weapon(grenade)
	loadout.arsenal.switch_to(UTILITY, 0.0, weapon)
	assert_eq(weapon.ammo, 1)
	loadout.equip_weapon(grenade)
	assert_eq(weapon.ammo, 2)
	assert_eq(_count(), 2)


func test_it_never_reloads() -> void:
	loadout.equip_weapon(grenade)
	loadout.arsenal.switch_to(UTILITY, 0.0, weapon)
	assert_true(weapon.step(0.016, true, false), "thrown")
	assert_eq(weapon.ammo, 0)
	weapon.step(10.0, false, true)
	assert_eq(weapon.ammo, 0, "no reload, even when asked")
	assert_false(weapon.is_reloading())


func test_the_last_throw_empties_the_slot_and_goes_back() -> void:
	loadout.equip_weapon(SMG)
	loadout.equip_weapon(grenade)
	loadout.arsenal.switch_to(UTILITY, 0.0, weapon)
	assert_true(weapon.step(0.016, true, false))
	loadout.arsenal.after_shot(weapon)
	assert_eq(loadout.arsenal.slots.weapon(UTILITY), WeaponSlots.EMPTY)
	assert_eq(loadout.arsenal.slots.active, PRIMARY, "the primary comes back")
	assert_eq(weapon.weapon_data.display_name, catalog.weapon(SMG).display_name)
	assert_gt(weapon.cooldown_left, 0.0, "the throw's cooldown carries over")


func test_a_throw_with_more_left_keeps_the_grenade() -> void:
	loadout.equip_weapon(grenade)
	loadout.equip_weapon(grenade)
	loadout.arsenal.switch_to(UTILITY, 0.0, weapon)
	weapon.step(0.016, true, false)
	loadout.arsenal.after_shot(weapon)
	assert_eq(loadout.arsenal.slots.active, UTILITY)
	assert_eq(weapon.ammo, 1)


func test_upgrades_never_reach_grenades() -> void:
	loadout.levels.fill(3)
	loadout.equip_weapon(grenade)
	loadout.arsenal.switch_to(UTILITY, 0.0, weapon)
	assert_eq(weapon.weapon_data.damage, catalog.weapon(grenade).damage)
	assert_eq(weapon.weapon_data.magazine_size, catalog.weapon(grenade).magazine_size)


func test_flight_glides_to_a_stop() -> void:
	var shot := Shot.from_weapon(catalog.weapon(grenade), Vector2.ZERO, Vector2.RIGHT)
	var furthest: float = shot.speed * shot.drag_time
	var early: float = shot.travelled(0.1)
	assert_gt(early, 0.0)
	assert_lt(shot.travelled(0.2) - early, early, "it slows down")
	assert_lt(shot.travelled(shot.lifetime), furthest)
	assert_almost_eq(shot.travelled(shot.lifetime), furthest, furthest * 0.05, "nearly stopped")
	var ticks: float = shot.ticks_to_travel(early)
	assert_almost_eq(ticks, 0.1 * NetClock.tick_rate(), 0.01, "ticks_to_travel inverts it")
	assert_eq(shot.ticks_to_travel(furthest * 2.0), INF, "never gets that far")


func test_guns_still_fly_at_constant_speed() -> void:
	var shot := Shot.from_weapon(catalog.weapon(0), Vector2.ZERO, Vector2.RIGHT)
	assert_eq(shot.drag_time, 0.0)
	assert_almost_eq(shot.travelled(0.5), shot.speed * 0.5, 0.001)
	assert_almost_eq(shot.ticks_to_travel(shot.speed), NetClock.tick_rate(), 0.001)


func test_drag_travels_with_the_shot() -> void:
	var shot := Shot.from_weapon(catalog.weapon(grenade), Vector2(5, 6), Vector2.UP)
	var buffer := StreamPeerBuffer.new()
	shot.encode(buffer)
	var back: Shot = Shot.decode(NetCodec.buffer_from(buffer.data_array))
	assert_almost_eq(back.drag_time, shot.drag_time, 0.0001)
	assert_eq(back.projectile, WeaponData.Projectile.GRENADE)
	assert_eq(back.point_at(30.0), shot.point_at(30.0), "host and peers draw the same arc")


func test_holstered_count_travels_in_the_snapshot() -> void:
	loadout.equip_weapon(grenade)
	loadout.equip_weapon(grenade)
	var arsenal := PlayerArsenal.new(catalog, func(_new_weapon: bool) -> void: pass)
	var slots: WeaponSlots = loadout.arsenal.slots
	arsenal.load_slots(slots.weapons, slots.active, slots.ammo, loadout.arsenal.owned)
	assert_eq(arsenal.count_of(grenade, weapon), 2)
