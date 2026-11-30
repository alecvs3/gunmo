class_name PathProcPower
extends RefCounted
## What the Path's combat procs (CombatProcEffect, run by WavePathRuntime in a match) are worth on
## paper, as averages over a wave: timed buffs (they add up, like in the game), novas, heals and
## credits. How often one goes off comes from the player's kills or hits and its cooldown.

## Average bonus to fire rate, damage and move speed (0.1 = 10%).
var fire: float = 0.0
var damage: float = 0.0
var move: float = 0.0
## Nova damage per second, share of max health healed over the wave, and credits.
var nova_dps: float = 0.0
var heal: float = 0.0
var credits: float = 0.0


static func of(
	player: SimPlayer,
	mods: PathModifiers,
	weapon: WeaponData,
	wave: WaveReport.Row,
	model: ProgressionModel
) -> PathProcPower:
	var power := PathProcPower.new()
	for effect in mods.procs:
		var proc := effect as CombatProcEffect
		if proc != null:
			var nova: float = PlayerPower.dealt(proc.magnitude * weapon.damage, wave)
			power._add(proc, _rate(proc, player, weapon, wave, model), nova, model)
	if wave != null and wave.counter != null:
		var kinetic: float = wave.counter.multiplier(DamageType.Type.KINETIC)
		power.nova_dps *= wave.counter.multiplier(DamageType.Type.BLAST) / maxf(kinetic, 0.01)
	return power


## Times a second the proc goes off.
static func _rate(
	proc: CombatProcEffect,
	player: SimPlayer,
	weapon: WeaponData,
	wave: WaveReport.Row,
	model: ProgressionModel
) -> float:
	if proc.trigger == CombatProcEffect.Trigger.ON_WAVE_START:
		return 1.0 / model.clear_seconds
	var tries: float = 0.0
	if proc.trigger == CombatProcEffect.Trigger.ON_KILL:
		tries = wave.enemies * player.kill_share / model.clear_seconds if wave != null else 0.0
	else:
		var cycle: float = weapon.magazine_size / weapon.fire_rate + weapon.reload_time
		var aim: float = player.archetype.accuracy * player.archetype.uptime
		tries = weapon.magazine_size * weapon.pellets / cycle * aim
	tries *= proc.chance
	return 1.0 / (proc.cooldown_seconds + 1.0 / tries) if tries > 0.0 else 0.0


func _add(proc: CombatProcEffect, rate: float, nova: float, model: ProgressionModel) -> void:
	match proc.action:
		CombatProcEffect.Action.TEMP_BUFF_FIRE_RATE:
			fire += proc.magnitude * rate * proc.duration_seconds
		CombatProcEffect.Action.TEMP_BUFF_DAMAGE:
			damage += proc.magnitude * rate * proc.duration_seconds
		CombatProcEffect.Action.TEMP_BUFF_MOVE:
			move += proc.magnitude * rate * proc.duration_seconds
		CombatProcEffect.Action.BLAST_NOVA:
			nova_dps += nova * model.blast_targets * rate
		CombatProcEffect.Action.HEAL_SHARE:
			heal += proc.magnitude * rate * model.clear_seconds
		CombatProcEffect.Action.GRANT_CREDITS:
			credits += proc.magnitude * rate * model.clear_seconds
