class_name FosterFactory
extends RefCounted
## Configures a BossDirector for The Foster (Wave 10 slice: Strike R=240 + Shield 2,100 duo HP).
## Supper and Runaway Heart plug in during PR 19.

const PROFILE_PATH: String = "res://enemies/boss/data/foster_profile.tres"
const STRIKE_RADIUS: float = 240.0
const STRIKE_FLAT: int = 45
const STRIKE_SHARE: float = 0.70
const STRIKE_COOLDOWN: float = 10.0
const SHIELD_DUO_HP: int = 2100


static func load_profile() -> BossProfile:
	return load(PROFILE_PATH) as BossProfile


static func configure_director(
	director: BossDirector, player_count: int = 2, add_spawner: Callable = Callable()
) -> BossProfile:
	var profile: BossProfile = load_profile()
	var strike := StrikeAbility.new()
	strike.configure(STRIKE_RADIUS, STRIKE_FLAT, STRIKE_SHARE, STRIKE_COOLDOWN)
	var shield := ShieldAbility.new()
	shield.configure(SHIELD_DUO_HP, player_count)
	shield.add_spawner = add_spawner
	var heart := RunawayHeartAbility.new()
	heart.player_count = maxi(player_count, 1)
	director.register_ability(strike)
	director.register_ability(shield)
	director.register_ability(SupperAbility.new())
	director.register_ability(heart)
	return profile
