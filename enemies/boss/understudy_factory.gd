class_name UnderstudyFactory
extends RefCounted
## Configures a BossDirector for The Understudy (Wave 25, 5 acts, full theatrical kit).

const PROFILE_PATH: String = "res://enemies/boss/data/understudy_profile.tres"
const STRIKE_RADIUS: float = 280.0
const STRIKE_FLAT: int = 75
const STRIKE_SHARE: float = 0.69
const STRIKE_COOLDOWN: float = 7.0
const SHIELD_DUO_HP: int = 18000
const PULL_STRENGTH: float = 1.2
const PULL_INTERRUPT_DUO: int = 5500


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
	pull.configure(PULL_STRENGTH, PULL_INTERRUPT_DUO, player_count, false, false)
	director.register_ability(strike)
	director.register_ability(SupperAbility.new())
	director.register_ability(ShellGameAbility.new())
	director.register_ability(shield)
	director.register_ability(LateSelfAbility.new())
	director.register_ability(TheClickAbility.new())
	director.register_ability(pull)
	director.register_ability(EncoreAbility.new())
	director.register_ability(LiveWireAbility.new())
	return profile
