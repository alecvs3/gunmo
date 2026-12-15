class_name PathRules
extends RefCounted
## The Path's rules. Pure, so every rule is unit-tested; the host runs them on every Path
## request (clients only use them to show what can be taken).
## - Steps are taken during Phase.BREAK; `steps_per_break = 0` allows spending any banked Cores,
##   while `steps_per_break > 0` caps steps per break (default 1 for backwards compatibility).
## - In radial graph trees, a step must be an origin or adjacent to an owned node, satisfy any
##   optional hard `requires`, and not be excluded by an owned rival.
## - Optional refund / respec checks ensure remaining owned nodes stay connected to an origin.

enum Status { OWNED, AVAILABLE, LOCKED }


## "" if the player may take node `index` now, otherwise why not.
static func check(
	tree: PathTree, progress: PathProgress, index: int, in_break: bool, steps_per_break: int = 1
) -> String:
	if not tree.is_node_index(index):
		return "No such step."
	if progress.owns(index):
		return "Already on your Path."
	var blocked: String = locked_reason(tree, progress, index)
	if not blocked.is_empty():
		return blocked
	var timing_error: String = _break_error(progress, in_break, steps_per_break)
	if not timing_error.is_empty():
		return timing_error
	if progress.cores < tree.nodes[index].core_cost:
		return "Not enough Cores."
	return ""


## Why the node can't be reached yet (locked out, missing requirement, or disconnected), or "".
static func locked_reason(tree: PathTree, progress: PathProgress, index: int) -> String:
	var rival: int = owned_rival(tree, progress, index)
	if rival >= 0:
		return "Locked out by %s." % tree.nodes[rival].display_name
	for needed in tree.nodes[index].requires:
		if not progress.owns(tree.index_of(needed)):
			return "Needs %s first." % needed.display_name
	if not PathGraph.is_reachable(tree, progress.owned_mask, index):
		return "Connect from an adjacent node."
	return ""


## The owned node that locks node `index` out for good, or -1.
static func owned_rival(tree: PathTree, progress: PathProgress, index: int) -> int:
	for rival in tree.rivals(index):
		if progress.owns(rival):
			return rival
	return -1


## Shut for the rest of the run: not owned, and a node it excludes is owned.
static func is_locked_out(tree: PathTree, progress: PathProgress, index: int) -> bool:
	return not progress.owns(index) and owned_rival(tree, progress, index) >= 0


## Takes node `index` if the rules allow it: spends its Cores and records a step.
static func take(
	tree: PathTree, progress: PathProgress, index: int, in_break: bool, steps_per_break: int = 1
) -> bool:
	if not check(tree, progress, index, in_break, steps_per_break).is_empty():
		return false
	progress.cores -= tree.nodes[index].core_cost
	PathMask.set_bit(progress.owned_mask, index)
	progress.steps_used += 1
	return true


## Atomic validation for taking an ordered sequence of nodes in one request.
static func check_batch(
	tree: PathTree,
	progress: PathProgress,
	indices: PackedInt32Array,
	in_break: bool,
	steps_per_break: int = 0
) -> String:
	if indices.is_empty():
		return "No steps requested."
	var trial: PathProgress = progress.duplicate_progress()
	for index in indices:
		var problem: String = check(tree, trial, index, in_break, steps_per_break)
		if not problem.is_empty():
			return problem
		take(tree, trial, index, in_break, steps_per_break)
	return ""


## Atomically takes every node in `indices`, or leaves `progress` untouched if any step fails.
static func take_batch(
	tree: PathTree,
	progress: PathProgress,
	indices: PackedInt32Array,
	in_break: bool,
	steps_per_break: int = 0
) -> bool:
	if not check_batch(tree, progress, indices, in_break, steps_per_break).is_empty():
		return false
	for index in indices:
		take(tree, progress, index, in_break, steps_per_break)
	return true


## "" if node `index` may be refunded without orphaning other owned nodes, otherwise why not.
static func check_refund(
	tree: PathTree, progress: PathProgress, index: int, in_break: bool, allow_respec: bool = true
) -> String:
	if not allow_respec:
		return "Respec is disabled."
	if not in_break:
		return "The Path opens between waves."
	if not tree.is_node_index(index):
		return "No such step."
	if not progress.owns(index):
		return "Not on your Path."
	if not PathGraph.can_refund(tree, progress.owned_mask, index):
		return "Other nodes depend on this connection."
	return ""


## Refunds node `index` if allowed and returns its Cores.
static func refund(
	tree: PathTree, progress: PathProgress, index: int, in_break: bool, allow_respec: bool = true
) -> bool:
	if not check_refund(tree, progress, index, in_break, allow_respec).is_empty():
		return false
	PathMask.clear_bit(progress.owned_mask, index)
	progress.cores += tree.nodes[index].core_cost
	return true


## Clears every owned node during a break and refunds floor(spent * refund_ratio) Cores.
static func respec_all(
	tree: PathTree,
	progress: PathProgress,
	in_break: bool,
	allow_respec: bool = true,
	refund_ratio: float = 1.0
) -> bool:
	if not allow_respec or not in_break or PathMask.count(progress.owned_mask) == 0:
		return false
	var spent: int = 0
	for index in PathMask.indices(progress.owned_mask):
		if tree.is_node_index(index):
			spent += tree.nodes[index].core_cost
	progress.owned_mask = PathMask.empty()
	progress.cores += floori(float(spent) * clampf(refund_ratio, 0.0, 1.0))
	return true


## A new break: resets the step counter for this break.
static func start_break(progress: PathProgress) -> void:
	progress.steps_used = 0


## What the window shows: owned, can be taken right now, or not.
static func status(
	tree: PathTree, progress: PathProgress, index: int, in_break: bool, steps_per_break: int = 1
) -> Status:
	if progress.owns(index):
		return Status.OWNED
	if check(tree, progress, index, in_break, steps_per_break).is_empty():
		return Status.AVAILABLE
	return Status.LOCKED


## Cores each player gets for clearing `wave`: cores_per_wave, plus cores_solo_bonus every
## cores_solo_every waves when one human plays with no bots.
static func wave_cores(settings: MatchSettings, wave: int, solo: bool) -> int:
	var cores: int = settings.cores_per_wave
	var every: int = settings.cores_solo_every
	if solo and every > 0 and wave > 0 and wave % every == 0:
		cores += settings.cores_solo_bonus
	return cores


## Cores a player gets when a boss dies: cores_per_boss plus their own Path's extra.
static func boss_cores(settings: MatchSettings, tree: PathTree, progress: PathProgress) -> int:
	return settings.cores_per_boss + tree.extra_boss_cores_mask(progress.owned_mask)


## One human and no bots: the solo Core bonus applies.
static func is_solo(humans: int, bots: int) -> bool:
	return humans == 1 and bots == 0


## A player's step limit this break: the match's `base` (MatchSettings.path_steps_per_break) plus
## their own `extra` (the Banker's Mint tier). 0 means no limit, and extra steps keep it that way.
static func steps_limit(base: int, extra: int) -> int:
	return base + maxi(extra, 0) if base > 0 else 0


static func _break_error(progress: PathProgress, in_break: bool, steps_per_break: int) -> String:
	if not in_break:
		return "The Path opens between waves."
	if steps_per_break > 0 and progress.steps_used >= steps_per_break:
		if steps_per_break == 1:
			return "One step per break: wait for the next one."
		return "Step limit reached for this break."
	return ""
