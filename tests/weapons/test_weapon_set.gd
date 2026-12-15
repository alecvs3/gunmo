extends GutTest

const GUN_GAME_MATCH: MatchSettings = preload("res://modes/data/gun_game_match.tres")

var catalog: ShopCatalog


func before_each() -> void:
	catalog = ShopCatalog.load_default()


func _named(display_name: String) -> WeaponData:
	for weapon in catalog.weapons:
		if weapon.display_name == display_name:
			return weapon
	return null


func test_everyone_starts_with_a_free_pistol() -> void:
	assert_eq(catalog.weapon(0).display_name, "Pistol")
	assert_eq(catalog.weapon(0).price, 0)


func test_damage_types() -> void:
	for weapon in catalog.weapons:
		var expected: int = DamageType.Type.KINETIC
		if weapon.display_name in ["Rocket Launcher", "Frag Grenade"]:
			expected = DamageType.Type.BLAST
		elif weapon.display_name in ["Marksman DMR", "Revolver", "Slug Shotgun"]:
			expected = DamageType.Type.PIERCE
		assert_eq(weapon.damage_type, expected, weapon.display_name)


func test_weapons_play_differently() -> void:
	var pistol: WeaponData = _named("Pistol")
	var smg: WeaponData = _named("SMG")
	var shotgun: WeaponData = _named("Shotgun")
	var rifle: WeaponData = _named("Rifle")
	assert_gt(smg.fire_rate, pistol.fire_rate, "SMG fires fastest")
	assert_gt(smg.spread, pistol.spread, "SMG is less accurate")
	assert_gt(shotgun.pellets, 1, "shotgun fires pellets")
	assert_lt(shotgun.bullet_lifetime, pistol.bullet_lifetime, "shotgun is short range")
	assert_gt(rifle.pierce, 0, "rifle pierces")
	assert_gt(rifle.damage, pistol.damage * 2, "rifle hits hard")
	for weapon in [smg, shotgun, rifle]:
		assert_gt(weapon.price, 0, weapon.display_name + " costs credits")


## A full blast up close (every pellet hits) out-damages the free pistol, kills a grunt, and
## pushes it only a little: pushes add up per pellet, and a big one threw targets out of range.
func test_shotgun_wins_up_close() -> void:
	var shotgun: WeaponData = _named("Shotgun")
	var pistol: WeaponData = _named("Pistol")
	var grunt: EnemyData = load("res://enemies/data/grunt.tres")
	var blast: int = shotgun.damage * shotgun.pellets
	assert_gt(blast * shotgun.fire_rate, pistol.damage * pistol.fire_rate, "beats the pistol")
	assert_gte(blast, grunt.max_health, "a full blast kills a grunt")
	var push: float = shotgun.knockback * shotgun.pellets * grunt.knockback_taken
	var slide: float = push * push / (2.0 * grunt.knockback_friction)
	var shotgun_range: float = shotgun.bullet_speed * shotgun.bullet_lifetime
	assert_lt(slide, shotgun_range * 0.25, "a blast keeps the grunt in range")


## The pistol's paid upgrade: over twice the damage per shot at a slower fire rate, and
## more damage per second than the free pistol because it costs credits (#340).
func test_revolver_is_a_slow_heavy_pistol() -> void:
	var revolver: WeaponData = _named("Revolver")
	var pistol: WeaponData = _named("Pistol")
	assert_not_null(revolver)
	assert_eq(revolver.slot, pistol.slot, "swaps with the pistol")
	assert_gt(revolver.price, pistol.price, "costs more than the pistol")
	assert_gte(revolver.damage, pistol.damage * 2, "about twice the damage per shot")
	assert_lt(revolver.fire_rate, pistol.fire_rate * 0.75, "clearly slower fire rate")
	var dps_ratio: float = (
		(revolver.damage * revolver.fire_rate) / (pistol.damage * pistol.fire_rate)
	)
	assert_gt(dps_ratio, 1.1, "an upgrade over the free pistol")
	assert_lt(revolver.magazine_size, pistol.magazine_size, "smaller magazine")
	assert_gt(revolver.reload_time, pistol.reload_time, "slower reload")
	assert_eq(revolver.pierce, 1, "goes through one enemy")
	assert_gt(revolver.price, 0, "costs credits")
	assert_lt(revolver.price, _named("SMG").price, "cheaper than the primaries")


## The DMR sits between the pistol and the rifle: more steady damage than the pistol, less than
## the rifle, but faster and with a bigger magazine than the rifle, and it counters Armored.
func test_marksman_dmr_sits_between_pistol_and_rifle() -> void:
	var dmr: WeaponData = _named("Marksman DMR")
	var pistol: WeaponData = _named("Pistol")
	var rifle: WeaponData = _named("Rifle")
	assert_not_null(dmr)
	var model := ProgressionModel.new()
	var dmr_dps: float = PlayerPower.gun_dps(dmr, model)
	assert_gt(dmr_dps, PlayerPower.gun_dps(pistol, model), "out-damages the pistol")
	assert_lt(dmr_dps, PlayerPower.gun_dps(rifle, model), "the rifle still hits harder")
	assert_between(dmr.damage, pistol.damage + 1, rifle.damage - 1, "damage per shot")
	assert_gt(dmr.fire_rate, rifle.fire_rate, "fires faster than the rifle")
	assert_gt(dmr.magazine_size, rifle.magazine_size, "bigger magazine than the rifle")
	assert_lt(dmr.spread, pistol.spread, "more accurate than the pistol")
	assert_gt(dmr.pierce, 0, "pierces")
	assert_gt(
		dmr.bullet_speed * dmr.bullet_lifetime,
		pistol.bullet_speed * pistol.bullet_lifetime,
		"longer range than the pistol"
	)
	assert_between(dmr.price, pistol.price + 1, rifle.price - 1, "priced below the rifle")
	var armored: EnemyTrait = load("res://enemies/data/traits/armored.tres")
	assert_gt(
		armored.multiplier(DamageType.Type.PIERCE),
		armored.multiplier(DamageType.Type.KINETIC),
		"Pierce counters Armored"
	)


func test_marksman_dmr_is_on_the_gun_game_ladder_after_the_rifle() -> void:
	var settings: MatchSettings = GUN_GAME_MATCH
	var rifle_at: int = settings.ladder.find(_named("Rifle"))
	assert_eq(settings.ladder.find(_named("Marksman DMR")), rifle_at + 1)


func test_index_is_clamped() -> void:
	assert_eq(catalog.weapon(-5), catalog.weapons[0])
	assert_eq(catalog.weapon(999), catalog.weapons.back())
	assert_false(catalog.is_weapon_index(catalog.weapons.size()))


func test_loadout_equips_with_full_magazine_and_pose() -> void:
	var weapon := WeaponComponent.new()
	weapon.weapon_data = catalog.weapon(0)
	var look := PlayerLook.new()
	var health := HealthComponent.new()
	var loadout := PlayerLoadout.new()
	loadout.weapon = weapon
	loadout.health = health
	loadout.look = look
	for node: Node in [weapon, health, look, loadout]:
		add_child_autofree(node)
	weapon.ammo = 1
	loadout.equip_weapon(2)
	assert_eq(weapon.weapon_data.display_name, catalog.weapon(2).display_name)
	assert_ne(weapon.weapon_data, catalog.weapon(2), "an upgraded copy, never the shared file")
	assert_eq(weapon.ammo, catalog.weapon(2).magazine_size)
	assert_eq(look.pose, catalog.weapon(2).pose)
	loadout.load_state(2, loadout.levels)
	assert_eq(weapon.ammo, catalog.weapon(2).magazine_size, "same weapon: no change")
	loadout.reset()
	assert_eq(loadout.weapon_index, 0)


func test_rocket_launcher_is_a_slow_exploding_rocket() -> void:
	var rocket: WeaponData = _named("Rocket Launcher")
	var pistol: WeaponData = _named("Pistol")
	assert_not_null(rocket)
	assert_true(rocket.explodes())
	assert_false(pistol.explodes(), "plain guns don't explode")
	assert_eq(rocket.projectile, WeaponData.Projectile.ROCKET)
	assert_not_null(rocket.held_model, "drawn as a tube")
	assert_lt(rocket.bullet_speed, pistol.bullet_speed, "rockets are slow")
	assert_gt(rocket.bullet_radius, pistol.bullet_radius, "rockets are big")
	assert_gt(rocket.price, 0)


func test_rocket_launcher_and_revolver_are_on_the_gun_game_ladder() -> void:
	var settings: MatchSettings = GUN_GAME_MATCH
	assert_has(settings.ladder, _named("Rocket Launcher"))
	var revolver_step: int = settings.ladder.find(_named("Revolver"))
	assert_eq(revolver_step, settings.ladder.size() - 2, "revolver: the step before the pistol")
	assert_eq(settings.ladder.back().display_name, "Pistol", "the ladder still ends on the pistol")


func test_every_projectile_kind_has_a_scene() -> void:
	assert_eq(ProjectileSystem.PROJECTILE_SCENES.size(), WeaponData.Projectile.size())
	for scene: PackedScene in ProjectileSystem.PROJECTILE_SCENES:
		var projectile: Node = scene.instantiate()
		assert_true(projectile is Bullet, scene.resource_path + " flies as a Bullet")
		projectile.free()


func test_guns_draw_their_own_model_and_bullet() -> void:
	var expected: Dictionary = {
		"Pistol": WeaponData.Projectile.BULLET,
		"SMG": WeaponData.Projectile.BULLET,
		"Shotgun": WeaponData.Projectile.PELLET,
		"Rifle": WeaponData.Projectile.RIFLE_ROUND,
		"Marksman DMR": WeaponData.Projectile.RIFLE_ROUND,
		"Revolver": WeaponData.Projectile.BULLET,
	}
	for display_name: String in expected:
		var weapon: WeaponData = _named(display_name)
		assert_not_null(weapon.held_model, display_name + " has its own model")
		assert_eq(weapon.projectile, expected[display_name], display_name + " bullet look")


## The sidearm that sprays: the pistol's damage per second from many small shots, with a
## bigger magazine, wider spread and a modest price below the Revolver (#349).
func test_machine_pistol_is_a_fast_light_sidearm() -> void:
	var machine: WeaponData = _named("Machine Pistol")
	var pistol: WeaponData = _named("Pistol")
	var revolver: WeaponData = _named("Revolver")
	assert_not_null(machine)
	assert_eq(machine.slot, pistol.slot, "swaps with the pistol")
	assert_gt(machine.price, pistol.price, "costs credits")
	assert_lt(machine.price, revolver.price, "cheaper than the revolver")
	assert_gte(machine.fire_rate, pistol.fire_rate * 2, "fires at least twice as fast")
	assert_lt(machine.damage, pistol.damage, "each shot is weaker")
	assert_gt(machine.magazine_size, pistol.magazine_size, "bigger magazine")
	assert_gt(machine.spread, pistol.spread, "less accurate")
	assert_eq(machine.pierce, 0, "stops at the first enemy")


## The automatic for medium range: an SMG's fire rate and magazine with more reach, accuracy
## and damage per shot; the most damage per second of any bullet gun, so it costs more (#351).
func test_assault_rifle_is_a_long_range_automatic() -> void:
	var assault: WeaponData = _named("Assault Rifle")
	var smg: WeaponData = _named("SMG")
	var rifle: WeaponData = _named("Rifle")
	assert_not_null(assault)
	assert_gt(assault.price, rifle.price, "a top-tier gun")
	assert_gte(assault.magazine_size, smg.magazine_size * 0.75, "a big magazine")
	assert_gt(assault.fire_rate, rifle.fire_rate * 2, "automatic")
	assert_lt(assault.spread, smg.spread, "more accurate than the SMG")
	var assault_range: float = assault.bullet_speed * assault.bullet_lifetime
	assert_gt(assault_range, smg.bullet_speed * smg.bullet_lifetime, "reaches further")
	var rifle_range: float = rifle.bullet_speed * rifle.bullet_lifetime
	assert_lt(assault_range, rifle_range, "the Rifle still outranges it")
	assert_eq(assault.pierce, 0, "stops at the first enemy, unlike the Rifle")


## Sustained fire for big waves: the largest magazine and a high damage per second, paid for
## with the slowest reload of any gun and a wide spread (#353).
func test_lmg_trades_reload_for_a_huge_magazine() -> void:
	var lmg: WeaponData = _named("LMG")
	var smg: WeaponData = _named("SMG")
	var rocket: WeaponData = _named("Rocket Launcher")
	assert_not_null(lmg)
	assert_gt(lmg.price, rocket.price, "a top-tier gun")
	for weapon in catalog.weapons:
		if weapon == lmg or weapon.consumable:
			continue
		var other: String = weapon.display_name
		assert_gt(lmg.magazine_size, weapon.magazine_size, "bigger magazine than " + other)
		assert_gt(lmg.reload_time, weapon.reload_time, "slower reload than " + other)
	assert_gt(lmg.magazine_size / lmg.fire_rate, 6.0, "over six seconds of fire per magazine")
	assert_gt(lmg.spread, 5.0, "sprays")
	assert_lt(lmg.spread, smg.spread, "but less than the SMG")


## One strong Pierce slug instead of a spread of pellets: more damage per trigger pull than a
## full buckshot blast, twice the reach, goes through one enemy and counters Armored (#355).
func test_slug_shotgun_fires_one_strong_slug() -> void:
	var slug: WeaponData = _named("Slug Shotgun")
	var shotgun: WeaponData = _named("Shotgun")
	assert_not_null(slug)
	assert_eq(slug.pellets, 1, "one slug")
	assert_eq(slug.pose, shotgun.pose, "held like a shotgun")
	assert_gt(slug.damage, shotgun.damage * shotgun.pellets, "beats a full buckshot blast")
	assert_lt(slug.spread, shotgun.spread / 4.0, "tight")
	var slug_range: float = slug.bullet_speed * slug.bullet_lifetime
	var buckshot_range: float = shotgun.bullet_speed * shotgun.bullet_lifetime
	assert_gte(slug_range, buckshot_range * 2.0, "twice the reach")
	assert_eq(slug.pierce, 1, "goes through one enemy")
	assert_gt(slug.knockback, shotgun.knockback * shotgun.pellets * 0.9, "a strong push")
	assert_gt(slug.price, shotgun.price, "costs more than the shotgun")
