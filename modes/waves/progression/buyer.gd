class_name Buyer
extends RefCounted
## What a paper player does in a break: their Path step (one more with a tier 3 Banker), then
## the pet's fork and the shop, in the way their PlayerArchetype spends. Every purchase is
## checked with ShopRules and priced like the game (discounts included). A buy's worth is how much
## it raises the player's own progression score against the next wave.

## A safety stop: no break has more purchases than this.
const MAX_BUYS: int = 64


class Option:
	var kind: int = ShopRules.KIND_UPGRADE
	var index: int = 0
	var price: int = 0
	## Power gained per credit, and credits earned back per credit (Banker).
	var rate: float = 0.0
	var payback: float = 0.0


## The whole break for `player`, before `next_wave`.
static func take_break(
	player: SimPlayer,
	next_wave: WaveReport.Row,
	difficulty: DifficultyModel,
	model: ProgressionModel,
	settings: MatchSettings
) -> void:
	var against: WaveReport.Row = next_wave
	if player.archetype.counter_skill < 0.5:
		against = _plain(next_wave)
	take_path_step(player, against, difficulty, model, settings)
	pick_fork(player, against, difficulty, model)
	var reserve: float = reserve_for(player.archetype, settings, player)
	if player.plan != null and next_wave != null:
		reserve = PlannedBuyer.save_for(player, next_wave.wave, options(player))
		pick_fork(player, against, difficulty, model)
	for i in MAX_BUYS:
		var choice: Option = pick(player, against, difficulty, model, reserve, settings)
		if choice == null:
			return
		apply(player, choice)
		if choice.kind == ShopRules.KIND_PET:
			pick_fork(player, against, difficulty, model)


## Spends available Cores during a break, picking highest Core-efficiency reachable nodes.
static func take_path_step(
	player: SimPlayer,
	wave: WaveReport.Row = null,
	difficulty: DifficultyModel = null,
	model: ProgressionModel = null,
	settings: MatchSettings = null
) -> void:
	PathRules.start_break(player.path)
	var base_limit: int = settings.path_steps_per_break if settings != null else 1
	var limit: int = PathRules.steps_limit(base_limit, player.pet_mods().extra_path_steps)
	var max_steps: int = limit if limit > 0 else MAX_BUYS
	for _s in max_steps:
		var best: int = PlannedBuyer.NO_GOAL
		if player.plan != null:
			best = PlannedBuyer.next_node(player, limit)
		if best == PlannedBuyer.NO_GOAL:
			best = _pick_path_node(player, wave, difficulty, model, limit)
		if best < 0 or not PathRules.take(player.path_tree, player.path, best, true, limit):
			return


static func _pick_path_node(
	player: SimPlayer,
	wave: WaveReport.Row,
	difficulty: DifficultyModel,
	model: ProgressionModel,
	limit: int
) -> int:
	if difficulty == null or model == null:
		for i in player.path_tree.nodes.size():
			if PathRules.check(player.path_tree, player.path, i, true, limit).is_empty():
				return i
		return -1
	var base: float = worth(player, wave, difficulty, model)
	var best: int = -1
	var best_score: float = -1.0
	for i in player.path_tree.nodes.size():
		if not PathRules.check(player.path_tree, player.path, i, true, limit).is_empty():
			continue
		var trial: SimPlayer = player.copy()
		PathRules.take(trial.path_tree, trial.path, i, true, limit)
		var gain: float = worth(trial, wave, difficulty, model) - base
		var cost: float = float(maxi(player.path_tree.nodes[i].core_cost, 1))
		var score: float = gain / cost
		if best < 0 or score > best_score:
			best = i
			best_score = score
	return best


## Credits a saver keeps back: enough to earn the most interest.
static func reserve_for(
	who: PlayerArchetype, settings: MatchSettings, player: SimPlayer = null
) -> float:
	if who.spending != PlayerArchetype.Spending.SAVER or settings.interest_per_step <= 0:
		return 0.0
	var cap: int = settings.interest_cap
	var rate: int = settings.interest_per_step
	if player != null:
		var pm: PetModifiers = player.pet_mods()
		cap += player.path_mods().extra_interest_cap + pm.interest_cap_bonus
		rate += pm.interest_rate_bonus
	var steps: int = ceili(float(cap) / float(maxi(rate, 1)))
	return float(steps * settings.interest_step)


## The next purchase (null = nothing affordable helps). With `settings`, a Banker tier also
## counts for the credits it should earn back (economy_return).
static func pick(
	player: SimPlayer,
	wave: WaveReport.Row,
	difficulty: DifficultyModel,
	model: ProgressionModel,
	reserve: float,
	settings: MatchSettings = null
) -> Option:
	var base: float = worth(player, wave, difficulty, model)
	var found: Array[Option] = []
	for option in options(player):
		if option.price > player.credits - reserve or PlannedBuyer.refuses(player, option):
			continue
		var trial: SimPlayer = player.copy()
		apply(trial, option)
		var gain: float = worth(trial, wave, difficulty, model) - base
		option.rate = gain / maxi(option.price, 1) if gain > 0.0001 else 0.0
		if option.kind == ShopRules.KIND_PET and settings != null:
			option.payback = economy_return(player, trial, option.price, wave, model, settings)
		if option.rate > 0.0 or option.payback >= 1.0:
			found.append(option)
	return _best_of(found, player.archetype.spending)


## The best of `found` for this way of spending. Credits that come back are worth what they
## would buy: a payback of 2 counts as twice the best power buy here.
static func _best_of(found: Array[Option], spending: PlayerArchetype.Spending) -> Option:
	var best_rate: float = 0.000001
	for option in found:
		best_rate = maxf(best_rate, option.rate)
	var best: Option = null
	var best_value: float = 0.0
	for option in found:
		var value: float = option.rate
		if option.payback >= 1.0:
			value += option.payback * best_rate
		if spending == PlayerArchetype.Spending.CHEAPEST:
			value = -option.price
		if best == null or value > best_value:
			best = option
			best_value = value
	return best


## Credits a Banker tier earns back over the model's horizon, for each credit of its price.
static func economy_return(
	before: SimPlayer,
	after: SimPlayer,
	price: int,
	wave: WaveReport.Row,
	model: ProgressionModel,
	settings: MatchSettings
) -> float:
	if wave == null or not before.raises_banker():
		return 0.0
	var left: int = settings.wave_schedule.total_waves - wave.wave + 1
	var more: float = (
		PetIncome.expected(after, wave, settings, model)
		- PetIncome.expected(before, wave, settings, model)
	)
	return more * clampi(left, 0, model.economy_horizon) / maxi(price, 1)


## The tier 3 fork is free: the plan's, or whichever makes the player stronger (a tie keeps the
## one they have). Effects only teammates feel don't count, so a Banker takes Bullion Reserve.
static func pick_fork(
	player: SimPlayer, wave: WaveReport.Row, difficulty: DifficultyModel, model: ProgressionModel
) -> void:
	var pet: PetData = player.pet()
	if pet == null or not pet.has_fork():
		return
	var other: int = 1 - player.pet_branch
	if player.plan != null and player.plan.branch >= 0:
		player.pet_branch = player.plan.branch if player.pet_tier >= PetData.FORK_TIER else 0
		return
	if ShopRules.check_pet_branch(true, player.pet_index, player.pet_tier, other) != "":
		return
	var trial: SimPlayer = player.copy()
	trial.pet_branch = other
	var now: float = worth(player, wave, difficulty, model)
	if worth(trial, wave, difficulty, model) > now + 0.0001:
		player.pet_branch = other


## Every purchase the shop allows `player` now (credits not checked).
static func options(player: SimPlayer) -> Array[Option]:
	var found: Array[Option] = []
	var catalog: ShopCatalog = player.catalog
	var many: int = 1 << 30
	for i in catalog.upgrades.size():
		if ShopRules.check_upgrade(true, catalog, i, player.levels[i], many).is_empty():
			var price: int = catalog.upgrades[i].cost(player.levels[i], player.shop_discount())
			found.append(_option(ShopRules.KIND_UPGRADE, i, price))
	var gun_discount: float = player.weapon_discount()
	for i in catalog.weapons.size():
		if ShopRules.check_weapon(true, catalog, i, player.weapon_index, many).is_empty():
			var wprice: int = ShopRules.weapon_price(catalog, i, gun_discount)
			found.append(_option(ShopRules.KIND_WEAPON, i, wprice))
	var pet: int = player.pet_index
	if (
		pet >= 0
		and ShopRules.check_pet(true, player.pets, pet, pet, player.pet_tier, many).is_empty()
	):
		var discount: float = player.path_mods().pet_price_multiplier
		var price: int = ShopRules.pet_price(player.pets, pet, pet, player.pet_tier, discount)
		found.append(_option(ShopRules.KIND_PET, pet, price))
	return found


static func apply(player: SimPlayer, option: Option) -> void:
	match option.kind:
		ShopRules.KIND_UPGRADE:
			player.levels[option.index] += 1
		ShopRules.KIND_WEAPON:
			player.weapon_index = option.index
		ShopRules.KIND_PET:
			player.pet_tier += 1
	player.credits -= option.price
	player.spent += option.price


## `player`'s own progression score against `wave`, as a team of one.
static func worth(
	player: SimPlayer, wave: WaveReport.Row, difficulty: DifficultyModel, model: ProgressionModel
) -> float:
	var powers: Array[PlayerPower] = [PlayerPower.of(player, wave, model)]
	return difficulty.length(difficulty.handled_scores(TeamPower.of(powers), model))


static func _option(kind: int, index: int, price: int) -> Option:
	var option := Option.new()
	option.kind = kind
	option.index = index
	option.price = price
	return option


## `wave` without its counters: what a player who ignores the forecast plans for.
static func _plain(wave: WaveReport.Row) -> WaveReport.Row:
	if wave == null:
		return null
	var plain := WaveReport.Row.new()
	plain.wave = wave.wave
	plain.average_health = wave.average_health
	return plain
