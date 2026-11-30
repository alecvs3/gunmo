# pets/: Waves pets

One pet per player in Waves (**Warden**, **Arcanist**, **Vanguard**, **Banker**, **Leviathan**).
Each has five tiers with asymmetric cost curves and a **Tier 3 Specialization Fork** (Branch A / B)
bought in the Pets window (`ui/pet_panel.gd`, P).

## Key files
| File | Job |
|---|---|
| `pet_data.gd`, `pet_tier.gd`, `pet_catalog.gd` | Pet definition (name, role, colour, kind, 5 tiers, Tier 3 fork metadata) and append-only catalog |
| `data/*.tres` | The five pets (`healer`, `wizard`, `soldier`, `banker`, `leviathan`) and `pet_catalog.tres`. Append only; never reorder |
| `pet_modifiers.gd` | Deterministic passive stat & economy compilation via `StatModifiers` (runs in `PlayerLoadout._apply()`) |
| `pet_power_handler.gd`, `pet_aura_system.gd` | Host ability module interface and non-stacking (`MAX`) team aura aggregator |
| `pet_powers.gd` | Host only: thin dispatcher owning all five `*Powers` handlers + economy/interest/Core hooks |
| `pet_look.gd` | 2-pass procedural 5-tier evolving pet renderer (shared by world `PetFollower` and UI `PetPortrait`) |
| `pet_follower.gd` | Every peer draws a player's pet with additive glow, Tier 3+ trail ribbon, local evolution burst, and co-op opacity |
| `pet_effects.gd` | Every peer (child of each Level): draws broadcast ability VFX (event topic 4, capped at 48 active) |
| `healer_data.gd`, `healer_rules.gd`, `healer_powers.gd` | Warden: Aegis Shield overheal, Aegis Conduit offense aura, Sanctuary Dome, team Seraphim cheat-death |
| `wizard_data.gd`, `wizard_rules.gd`, `wizard_powers.gd` | Arcanist: deterministic Arc Resonance, Gravity Frost Rune, Prism Conduit, Sovereign Hex, Astral Singularity |
| `soldier_data.gd`, `soldier_rules.gd`, `soldier_powers.gd` | Vanguard: Tier 1 Covering Fire, Rally/Warhorn, Twin-Gunship, Overdrive rockets, 3-lane Valkyrie Airstrike |
| `banker_data.gd`, `banker_rules.gd`, `banker_powers.gd` | Banker: Compound Ledger interest, Syndicate Dividend team money/interest/discount aura, Core Priority, Midas Barrage |
| `leviathan_data.gd`, `leviathan_rules.gd`, `leviathan_powers.gd` | Leviathan: permanent Soul-Forge stacks, Adaptive Chassis, Rail-Pylons, Obliteration Beam, World-Ender Supernova |

## Rules that aren't obvious
- **Ownership lives on the loadout:** `PlayerLoadout.pet_index` / `pet_tier` / `pet_branch`, bought with
  `ShopRules.KIND_PET` and `ShopRules.KIND_PET_BRANCH` through WaveMode's purchase request.
- **Abilities run on the host only** (rule 1). Passive stat multipliers compile deterministically in
  `PetModifiers` on every peer; dynamic buffs travel in `PlayerNetState` (`u16` `buff_fire`, `buff_move`, `u8` `aura_flags`).
- **Team effects don't stack:** `PetAuraSystem` and Banker/Warden team hooks apply `MAX` (highest-tier-wins).

## Tests
`tests/pets/` (`test_pets.gd`, `test_healer.gd`, `test_wizard.gd`, `test_soldier.gd`,
`test_banker_and_leviathan.gd`), `tests/ui/test_ui_layout.gd`, and `tests/shared/network/test_net_state_fields.gd`.
