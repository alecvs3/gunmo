class_name BossRoster
extends RefCounted
## Central registry mapping boss_id (1=Foster, 2=Listener, 3=Understudy) to profiles, factories,
## procedural looks, and duo HP targets.

const DUO_HP_BY_BOSS: Dictionary = {1: 9000, 2: 68000, 3: 236000}


## The revamped fight that takes over a boss with `data` (0 = none: a classic boss). A
## rehearsal always runs its own fight.
static func boss_id_for(data: EnemyData, rehearsal_boss_id: int = 0) -> int:
	if rehearsal_boss_id > 0:
		return rehearsal_boss_id
	return data.revamp_boss_id if data != null else 0


static func duo_hp_for(boss_id: int) -> int:
	return int(DUO_HP_BY_BOSS.get(boss_id, 9000))


static func load_profile(boss_id: int) -> BossProfile:
	if boss_id == 1:
		return FosterFactory.load_profile()
	if boss_id == 2:
		return ListenerFactory.load_profile()
	return UnderstudyFactory.load_profile()


static func configure_director(
	director: BossDirector, boss_id: int, players: int, force_fields: ForceFields
) -> BossProfile:
	if boss_id == 1:
		return FosterFactory.configure_director(director, players)
	if boss_id == 2:
		return ListenerFactory.configure_director(director, players, force_fields)
	return UnderstudyFactory.configure_director(director, players, force_fields)


static func create_look(boss_id: int) -> Node2D:
	if boss_id == 1:
		return FosterLook.new()
	if boss_id == 2:
		return ListenerLook.new()
	return UnderstudyLook.new()


static func pulse_look_hit(look: Node2D) -> void:
	if look == null or not is_instance_valid(look):
		return
	if look is FosterLook:
		(look as FosterLook).pulse_hit(Vector2.RIGHT)
	elif look is ListenerLook:
		(look as ListenerLook).pulse_hit()
	elif look is UnderstudyLook:
		(look as UnderstudyLook).pulse_hit()
