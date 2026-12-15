class_name WaveShopHandler
extends RefCounted
## Host: validates and applies shop purchases, Path step requests, and periodic bot shopping
## through the same ShopRules and WavePath checks as human players.

## Bots buy at most one thing this often while the shop is open (ticks).
const BOT_SHOP_TICKS: int = 30

## Ticks until bots next look at the shop (they buy one thing at a time).
var _bot_shop_ticks: int = 0


## Whether `index` can be sent as a Path node request byte.
static func is_valid_path_index(index: int) -> bool:
	return index >= 0 and index < PathTree.MAX_NODES


## Host: while the shop is open, each bot buys what BotShopping picks, one thing every
## BOT_SHOP_TICKS, through the same rules as a human's purchase. During breaks, bots also
## advance along their planned radial Path route via BotPathPlanner.
func step_bots_shop(
	players: Array[Player],
	level: Level,
	shop_open: bool,
	is_break: bool = false,
	settings: MatchSettings = null
) -> void:
	_bot_shop_ticks -= 1
	if not shop_open or _bot_shop_ticks > 0:
		return
	_bot_shop_ticks = BOT_SHOP_TICKS
	var base_steps: int = settings.path_steps_per_break if settings != null else 1
	for player in players:
		if not player.is_bot:
			continue
		var loadout: PlayerLoadout = player.get_loadout()
		if is_break:
			_step_bot_path(level, player, base_steps)
		var choice: Array[int] = BotShopping.choose(
			loadout.catalog, loadout.arsenal.primary(), loadout.levels, player.get_wallet().credits
		)
		var pet_choice: int = BotShopping.pet_tier_to_buy(
			loadout, player.get_wallet().credits, absi(player.peer_id) % loadout.pets.pets.size()
		)
		if pet_choice >= 0 and (choice.is_empty() or choice[0] != ShopRules.KIND_WEAPON):
			choice = [ShopRules.KIND_PET, pet_choice]
		if not choice.is_empty():
			buy(level, player.peer_id, choice[0], choice[1], shop_open)


## Host, in a break: the bot's next step along its planned Path route (BotPathPlanner), within
## its own step limit (the match's plus its pet's extra steps).
func _step_bot_path(level: Level, player: Player, base_steps: int) -> void:
	var loadout: PlayerLoadout = player.get_loadout()
	var steps_limit: int = PathRules.steps_limit(base_steps, loadout.pet_mods.extra_path_steps)
	var step_idx: int = BotPathPlanner.choose_step(
		loadout.path_tree,
		loadout.path,
		loadout.arsenal.current_weapon(),
		loadout.pet(),
		[] as Array[StringName],
		player.peer_id,
		true,
		steps_limit
	)
	if step_idx >= 0:
		take_path_step(level, player.peer_id, step_idx, true, steps_limit)


## Host: Path rules decide (a step only in a break, configurable steps per break).
func take_path_step(
	level: Level, peer_id: int, index: int, is_break: bool, steps_per_break: int = 1
) -> void:
	var player: Player = level.player(peer_id)
	if player == null:
		return
	var problem: String = WavePath.take(player, index, is_break, steps_per_break)
	if not problem.is_empty():
		NetLog.write("Path step %d by %d refused: %s" % [index, peer_id, problem])


## Host: validate and apply any REQUEST_PATH sub-op (take, batch, refund, respec).
func handle_path_request(
	level: Level, peer_id: int, data: PackedByteArray, is_break: bool, settings: MatchSettings
) -> void:
	var player: Player = level.player(peer_id)
	if player == null:
		return
	var problem: String = WavePath.handle_request(player, data, is_break, settings)
	if not problem.is_empty():
		NetLog.write("Path request by %d refused: %s" % [peer_id, problem])


## Host: the rules decide; only then are credits taken and the item applied.
func buy(level: Level, peer_id: int, kind: int, index: int, shop_open: bool) -> void:
	var buyer: Player = level.player(peer_id)
	if buyer == null:
		return
	var loadout: PlayerLoadout = buyer.get_loadout()
	var wallet: WalletComponent = buyer.get_wallet()
	var reason: String = _purchase_problem(loadout, wallet, kind, index, shop_open)
	if not reason.is_empty():
		NetLog.write("purchase by %d refused: %s" % [peer_id, reason])
		return
	if kind == ShopRules.KIND_PET_BRANCH:
		loadout.load_pet(loadout.pet_index + 1, loadout.pet_tier, index)
		return
	if kind == ShopRules.KIND_PET:
		var pet_disc: float = loadout.path_mods.pet_price_multiplier
		wallet.spend(
			ShopRules.pet_price(loadout.pets, index, loadout.pet_index, loadout.pet_tier, pet_disc)
		)
		loadout.buy_pet_tier(index)
		return
	if kind == ShopRules.KIND_UPGRADE:
		var disc: float = loadout.shop_price_multiplier()
		wallet.spend(ShopRules.price(loadout.catalog, kind, index, loadout.level(index), disc))
		loadout.add_level(index)
	else:
		var owned: bool = loadout.arsenal.owns(index)
		wallet.spend(
			ShopRules.weapon_cost(loadout.catalog, index, _weapon_discount(loadout), owned)
		)
		loadout.equip_weapon(index)


## Path, pet and aura discounts on guns (1 = full price).
static func _weapon_discount(loadout: PlayerLoadout) -> float:
	return (
		loadout.path_mods.weapon_price_multiplier
		* loadout.pet_mods.shop_discount
		* loadout.shop_discount_aura
	)


func _purchase_problem(
	loadout: PlayerLoadout, wallet: WalletComponent, kind: int, index: int, shop_open: bool
) -> String:
	var catalog: ShopCatalog = loadout.catalog
	if kind == ShopRules.KIND_UPGRADE:
		return ShopRules.check_upgrade(
			shop_open,
			catalog,
			index,
			loadout.level(index),
			wallet.credits,
			loadout.shop_price_multiplier()
		)
	if kind == ShopRules.KIND_WEAPON:
		return _weapon_problem(loadout, wallet.credits, index, shop_open)
	if kind == ShopRules.KIND_PET:
		return ShopRules.check_pet(
			shop_open,
			loadout.pets,
			index,
			loadout.pet_index,
			loadout.pet_tier,
			wallet.credits,
			loadout.path_mods.pet_price_multiplier
		)
	if kind == ShopRules.KIND_PET_BRANCH:
		return ShopRules.check_pet_branch(shop_open, loadout.pet_index, loadout.pet_tier, index)
	return "Unknown purchase."


## A gun: refused if already in its slot, free if owned; a consumable: one more, up to its cap.
static func _weapon_problem(
	loadout: PlayerLoadout, credits: int, index: int, shop_open: bool
) -> String:
	var catalog: ShopCatalog = loadout.catalog
	var arsenal: PlayerArsenal = loadout.arsenal
	if catalog.is_weapon_index(index) and catalog.weapon(index).consumable:
		var count: int = arsenal.count_of(index, loadout.weapon)
		return ShopRules.check_consumable(
			shop_open, catalog, index, count, credits, _weapon_discount(loadout)
		)
	return ShopRules.check_weapon(
		shop_open,
		catalog,
		index,
		arsenal.held_in_slot_of(index),
		credits,
		_weapon_discount(loadout),
		arsenal.owns(index)
	)
