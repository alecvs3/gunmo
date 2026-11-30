class_name PlannedBuyer
extends RefCounted
## How a paper player with a BuildPlan differs from one without: which Path node is next, what
## they save for, and which guns they ignore. Everything else is Buyer's.

## next_node: every goal is owned or out of reach.
const NO_GOAL: int = -2


## The next Path step of the plan: a node index, -1 to hold Cores for it, or NO_GOAL.
static func next_node(player: SimPlayer, limit: int) -> int:
	for id in player.plan.goals:
		var goal: int = player.path_tree.index_of_id(id)
		var route: PackedInt32Array = PathGraph.shortest_path(
			player.path_tree, player.path.owned_mask, goal
		)
		if route.is_empty():
			continue
		var step: int = route[0]
		if PathRules.check(player.path_tree, player.path, step, true, limit).is_empty():
			return step
		return -1
	return NO_GOAL


## Takes the plan's purchase if it is time and affordable. Returns the credits still to keep
## back for it (0 = nothing to save for).
static func save_for(player: SimPlayer, wave: int, options: Array[Buyer.Option]) -> float:
	var saved: float = 0.0
	for option in options:
		if not _wants(player, option, wave):
			continue
		if option.price <= player.credits - saved:
			Buyer.apply(player, option)
			return save_for(player, wave, Buyer.options(player))
		saved += option.price
	return saved


## Whether the plan rules this purchase out (another gun than the build's).
static func refuses(player: SimPlayer, option: Buyer.Option) -> bool:
	var plan: BuildPlan = player.plan
	if option.kind != ShopRules.KIND_WEAPON or plan == null or plan.weapon < 0:
		return false
	return option.index != plan.weapon


static func _wants(player: SimPlayer, option: Buyer.Option, wave: int) -> bool:
	var plan: BuildPlan = player.plan
	if option.kind == ShopRules.KIND_WEAPON:
		return option.index == plan.weapon and wave >= plan.weapon_wave
	if option.kind == ShopRules.KIND_PET:
		return wave >= plan.pet_wave and player.pet_tier < plan.pet_goal
	return false
