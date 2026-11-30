class_name FxPalette
extends RefCounted
## Locked boss visual palette, floor dimming math, and pet-effect boss-fight recoloring.
## Strike blue (#5CCBFF) and Pull lilac (#C9A6FF) are reserved exclusively for boss danger.

const STRIKE_BLUE := Color("#5CCBFF")
const STRIKE_DEEP := Color("#164A7A")
const PULL_LILAC := Color("#C9A6FF")
const PULL_VOID := Color("#0B0714")
const SHIELD_GLASS := Color("#D8ECF0")
const VULNERABLE_GOLD := Color("#FFD34D")
const OTHER_DANGER := Color("#FF5A36")
const SAFE_AMBER := Color("#FFC94A")

const REDUCED_DARKNESS_FLOOR: float = 0.62


## Floor modulation color during a boss fight (dims pale concrete to 38-50% for 4.6-5.3:1 contrast).
static func floor_dim_color(dim_level: float, reduced_darkness: bool) -> Color:
	var target: float = clampf(dim_level, 0.35, 1.0)
	if reduced_darkness:
		target = maxf(target, REDUCED_DARKNESS_FLOOR)
	return Color(target, target, clampf(target + 0.04, 0.0, 1.0), 1.0)


## Recolors blue/violet pet FX during boss fights so they never collide with Strike or Pull hues.
static func boss_pet_tint(kind: int, base: Color) -> Color:
	match kind:
		PetEffects.Kind.ARC, PetEffects.Kind.TEMPEST_WARNING:
			return Color(1.0, 0.78, 0.42, base.a)
		PetEffects.Kind.RUNE:
			return Color(0.45, 0.92, 0.76, base.a)
		PetEffects.Kind.HEX:
			return Color(0.98, 0.52, 0.62, base.a)
	return base
