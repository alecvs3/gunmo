class_name PetForkPower
extends RefCounted
## What the older pets' tier 3 forks change on paper (the game's numbers are in WizardPowers,
## SoldierPowers and HealerPowers). Effects only teammates feel (Bastion Link) add nothing here.

## HealerPowers: the most shield Blood Siphon gives, as a share of max health. (Copied: loading
## the powers scripts needs autoloads the balance tool does not have.)
const BLOOD_SIPHON_CAP: float = 0.75


## Whether `player` has their tier 3 fork and took `branch` (0 = A, 1 = B).
static func on_fork(player: SimPlayer, branch: int) -> bool:
	return player.pet_tier >= PetData.FORK_TIER and player.pet_branch == branch


## Soldier fork B (Warhorn): how much longer a Rally lasts.
static func rally_scale(player: SimPlayer) -> float:
	return 2.0 if on_fork(player, 1) else 1.0


## Soldier: the covering fire's damage type (Pierce with fork A, Breacher).
static func cover_type(player: SimPlayer, data: SoldierData) -> int:
	return DamageType.Type.PIERCE if on_fork(player, 0) else data.damage_type


## Wizard: the chance a hit arcs, doubled by fork A (Chain Storm).
static func arc_chance(player: SimPlayer, data: WizardData) -> float:
	var chance: float = WizardRules.arc_chance(data, player.pet_tier)
	return minf(chance * 2.0, 0.95) if on_fork(player, 0) else chance


## Wizard: seconds between arcs, shorter from tier 3 (WizardPowers) and halved by fork A.
static func arc_cooldown(player: SimPlayer, data: WizardData) -> float:
	var base: float = 0.15 if player.pet_tier >= WizardRules.CONDUCTION else data.arc_cooldown
	if on_fork(player, 0):
		base *= 0.5
	return maxf(base * player.path_mods().arc_cooldown_multiplier, 0.05)


## Wizard fork B (Rift Detonator): hexed enemies blow up for 25% of their health when they die,
## as a share of the owner's damage.
static func rift_bonus(player: SimPlayer, model: ProgressionModel) -> float:
	if not player.pet() is WizardData or player.pet_tier < WizardRules.HEX:
		return 0.0
	return 0.25 * model.blast_targets * model.hex_focus_share if on_fork(player, 1) else 0.0


## Healer fork A (Blood Siphon): damage dealt turned into shield, as a share of max health.
static func shield_share(
	player: SimPlayer, data: HealerData, power: PlayerPower, model: ProgressionModel
) -> float:
	if not on_fork(player, 0):
		return 0.0
	var dealt: float = power.dps * model.clear_seconds * data.siphon_share
	return minf(dealt / maxf(player.stats().max_health, 1.0), BLOOD_SIPHON_CAP)
