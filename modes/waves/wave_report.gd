class_name WaveReport
extends RefCounted
## The difficulty curve on paper: for every wave of a schedule, what the host spawns with a
## given match seed. Uses the same functions as WaveMode and WaveSpawner (wave seed,
## WaveComposer, modifier pick, scaled health), so the numbers are the game's. Printed by
## tools/wave_report.ps1; later balance PRs paste it before and after.


## One wave's numbers.
class Row:
	var wave: int = 0
	var enemies: int = 0
	## Enemy display name -> how many of that type this wave has.
	var counts: Dictionary = {}
	## Sum of the enemies' max health after the wave's modifiers, splits included (a Splitter's
	## children are health the players must also chew through).
	var total_health: int = 0
	## Each enemy's health divided by its damage-taken multipliers (its own armor and the
	## wave's): the damage it takes to kill them all (regeneration doesn't count).
	var effective_health: int = 0
	var modifier_mask: int = 0
	var modifiers: String = ""
	## Credits the wave's kills pay (EnemyData.bounty, splits included; not the clear bonus).
	var bounty: int = 0
	## Most enemies alive at once if nobody kills anything: the schedule's cap, not a prediction.
	var peak_alive: int = 0
	## Seconds from the first spawn to the last when max_alive never holds one back.
	var spawn_seconds: float = 0.0
	## The difficulty the schedule's curve aims for (0 = no curve) and the one this wave has
	## (DifficultyModel), with each axis's score.
	var target: float = 0.0
	var difficulty: float = 0.0
	var axis_scores := PackedFloat32Array()
	## Which damage types work against the wave (the progression run buys guns for it).
	var counter: CounterProfile
	## Average max health of one body (splits included), after the wave's modifiers.
	var average_health: float = 0.0


## Every wave for `players` players (DifficultyCurve.player_scale; 0 = unscaled).
static func build(
	schedule: WaveSchedule,
	catalog: ModifierCatalog,
	model: DifficultyModel,
	match_seed: int,
	players: int = 0
) -> Array[Row]:
	var rows: Array[Row] = []
	for wave in range(1, schedule.total_waves + 1):
		rows.append(row(schedule, catalog, model, match_seed, wave, players))
	return rows


static func row(
	schedule: WaveSchedule,
	catalog: ModifierCatalog,
	model: DifficultyModel,
	match_seed: int,
	wave: int,
	players: int = 0
) -> Row:
	var result := Row.new()
	result.wave = wave
	result.modifier_mask = catalog.pick_for_wave(schedule, match_seed, wave)
	result.modifiers = catalog.names(result.modifier_mask)
	var combined: WaveModifier = catalog.combined(result.modifier_mask)
	var planned: Array[EnemyData] = WaveComposer.plan_wave(
		schedule, model, catalog, match_seed, wave, players
	)
	var effective: float = 0.0
	var bodies: int = 0
	for type in planned:
		result.counts[type.display_name] = result.counts.get(type.display_name, 0) + 1
		for each in with_splits(type):
			var health: int = combined.scaled_health(each.max_health)
			result.total_health += health
			bodies += 1
			result.bounty += each.bounty
			var kinetic: int = DamageType.Type.KINETIC
			effective += health / (combined.taken(kinetic) * each.taken(kinetic))
	result.effective_health = roundi(effective)
	result.average_health = float(result.total_health) / bodies if bodies > 0 else 0.0
	result.counter = CounterProfile.of(planned, combined)
	result.enemies = planned.size()
	result.peak_alive = mini(planned.size(), SquadScaling.alive_cap(schedule.max_alive, players))
	result.spawn_seconds = maxi(planned.size() - 1, 0) * schedule.spawn_interval(wave)
	_measure(result, schedule, model, planned, combined, players)
	return result


## The wave's difficulty (DifficultyModel) and the target its schedule's curve aims for.
static func _measure(
	result: Row,
	schedule: WaveSchedule,
	model: DifficultyModel,
	planned: Array[EnemyData],
	combined: WaveModifier,
	players: int
) -> void:
	if schedule.difficulty != null:
		result.target = schedule.difficulty.target(result.wave, schedule, players)
	result.axis_scores = model.scores(model.sheet_for(planned), combined)
	result.difficulty = model.length(result.axis_scores)


## `type` and every enemy it splits into when it dies (and they into theirs, a few levels deep).
static func with_splits(type: EnemyData, depth: int = 0) -> Array[EnemyData]:
	var found: Array[EnemyData] = [type]
	if depth < 3 and type.split_into != null:
		for i in type.split_count:
			found.append_array(with_splits(type.split_into, depth + 1))
	return found


## The rows as a markdown table: target and difficulty, one column per axis of `model`, then
## one per enemy type of the schedule.
static func format(schedule: WaveSchedule, model: DifficultyModel, rows: Array[Row]) -> String:
	var names := PackedStringArray()
	for type in schedule.enemy_types + schedule.bosses:
		if type != null and not names.has(type.display_name):
			names.append(type.display_name)
	var header := PackedStringArray(["Wave", "Target", "Difficulty"])
	for axis in model.axes:
		header.append(axis.short_name)
	header.append_array(["Bounty", "Enemies"])
	header.append_array(names)
	header.append_array(["Health", "Effective", "Peak alive", "Spawn s", "Modifiers"])
	var lines := PackedStringArray([table_line(header), table_line(table_rule(header.size()))])
	for each in rows:
		lines.append(table_line(_cells(each, names)))
	return "\n".join(lines)


static func _cells(each: Row, names: PackedStringArray) -> PackedStringArray:
	var cells := PackedStringArray(["%d" % each.wave])
	cells.append("%.2f" % each.target if each.target > 0.0 else "-")
	cells.append("%.2f" % each.difficulty)
	for score in each.axis_scores:
		cells.append("%.1f" % score)
	cells.append_array(["%d" % each.bounty, "%d" % each.enemies])
	for name in names:
		cells.append("%d" % each.counts.get(name, 0))
	(
		cells
		. append_array(
			[
				"%d" % each.total_health,
				"%d" % each.effective_health,
				"%d" % each.peak_alive,
				"%.1f" % each.spawn_seconds,
				each.modifiers if not each.modifiers.is_empty() else "-",
			]
		)
	)
	return cells


static func table_rule(count: int) -> PackedStringArray:
	var cells := PackedStringArray()
	for i in count:
		cells.append("---")
	return cells


static func table_line(cells: PackedStringArray) -> String:
	return "| " + " | ".join(cells) + " |"
