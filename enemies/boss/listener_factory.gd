class_name ListenerFactory
extends RefCounted
## Configures a BossDirector for The Listener (Wave 20, 5 acts, all 7 Listener abilities).

const PROFILE_PATH: String = "res://enemies/boss/data/listener_profile.tres"
const STRIKE_RADIUS: float = 270.0
const STRIKE_FLAT: int = 60
const STRIKE_SHARE: float = 0.64
const STRIKE_COOLDOWN: float = 8.0
const SHIELD_DUO_HP: int = 7000
const PULL_INTERRUPT_DUO: int = 2500


static func load_profile() -> BossProfile:
	return load(PROFILE_PATH) as BossProfile


static func configure_director(
	director: BossDirector,
	player_count: int = 2,
	force_fields: ForceFields = null,
	add_spawner: Callable = Callable()
) -> BossProfile:
	var profile: BossProfile = load_profile()
	var strike := StrikeAbility.new()
	strike.configure(STRIKE_RADIUS, STRIKE_FLAT, STRIKE_SHARE, STRIKE_COOLDOWN)
	var shield := ShieldAbility.new()
	shield.configure(SHIELD_DUO_HP, player_count)
	shield.add_spawner = add_spawner
	var pull := PullAbility.new()
	pull.force_fields = force_fields
	pull.configure(1.0, PULL_INTERRUPT_DUO, player_count, true, true)
	director.register_ability(strike)
	director.register_ability(HaloStrikeAbility.new())
	director.register_ability(shield)
	director.register_ability(pull)
	director.register_ability(TheClickAbility.new())
	director.register_ability(HoldYourFireAbility.new())
	director.register_ability(BlackoutAbility.new())
	return profile
