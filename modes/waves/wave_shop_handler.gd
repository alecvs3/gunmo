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
## BOT_SHOP_TICKS, through the same rules as a human's purchase.
func step_bots_shop(players: Array[Player], level: Level, shop_open: bool) -> void:
	_bot_shop_ticks -= 1
	if not shop_open or _bot_shop_ticks > 0:
		return
	_bot_shop_ticks = BOT_SHOP_TICKS
	for player in players:
		if not player.is_bot:
			continue
		var loadout: PlayerLoadout = player.get_loadout()
		var choice: Array[int] = BotShopping.choose(
			loadout.catalog, loadout.weapon_index, loadout.levels, player.get_wallet().credits
		)
		var pet_choice: int = BotShopping.pet_tier_to_buy(
			loadout, player.get_wallet().credits, absi(player.peer_id) % loadout.pets.pets.size()
		)
		if pet_choice >= 0 and (choice.is_empty() or choice[0] != ShopRules.KIND_WEAPON):
			choice = [ShopRules.KIND_PET, pet_choice]
		if not choice.is_empty():
			buy(level, player.peer_id, choice[0], choice[1], shop_open)


## Host: Path rules decide (a step only in a break, one per break).
func take_path_step(level: Level, peer_id: int, index: int, is_break: bool) -> void:
	var player: Player = level.player(peer_id)
	if player == null:
		return
	var problem: String = WavePath.take(player, index, is_break)
	if not problem.is_empty():
		NetLog.write("Path step %d by %d refused: %s" % [index, peer_id, problem])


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
	if kind == ShopRules.KIND_PET:
		wallet.spend(ShopRules.pet_price(loadout.pets, index, loadout.pet_index, loadout.pet_tier))
		loadout.buy_pet_tier(index)
		return
	var discount: float = loadout.shop_price_multiplier()
	wallet.spend(ShopRules.price(loadout.catalog, kind, index, loadout.level(index), discount))
	if kind == ShopRules.KIND_UPGRADE:
		loadout.add_level(index)
	else:
		loadout.equip_weapon(index)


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
		return ShopRules.check_weapon(
			shop_open, catalog, index, loadout.held_in_slot_of(index), wallet.credits
		)
	if kind == ShopRules.KIND_PET:
		return ShopRules.check_pet(
			shop_open, loadout.pets, index, loadout.pet_index, loadout.pet_tier, wallet.credits
		)
	return "Unknown purchase."
