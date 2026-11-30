# path/: the Path (Waves)

A run-long route of nodes in branches, bought with **Cores** (a scarce second currency). At most
one step per break, deeper nodes need earlier ones, some nodes lock each other out, and nothing
can be undone. Recipe: `add-path-node`.

## Key files
| File | Job |
|---|---|
| `path_mask.gd` | Fixed 16-byte (128-bit) owned-node bitmask helpers + u64 bridge |
| `path_cluster.gd` | Radial archetype spoke / cluster metadata (id, family, color, angle) |
| `path_node.gd` | One node: id, name, description, kind, family, cluster, ring, `core_cost`, undirected `neighbors`, optional hard `requires`, `excludes`, `tags`, `effects`, `board_position`, optional `icon` |
| `path_tree.gd` | Every node in a fixed order (up to 128), `clusters`, cached adjacency/rivals/origins, owned effects |
| `path_graph.gd` | Pure deterministic graph queries: radial neighbor reachability, refund connectivity BFS, Dijkstra shortest Core-cost route, reachability & cycle checks |
| `path_effect.gd` | Base effect: `apply_to(mods, weapon, pet)` plus legacy scalar hooks |
| `path_modifiers.gd`, `path_damage.gd` | Compiled per-loadout `PathModifiers` snapshot and deterministic host-only hit damage resolver |
| `stat_effect.gd`, `economy_effect.gd`, `effects/*.gd` | Typed effects: stat bonuses (optional `weapon_tags`), economy, weapon mods, defense, pet mods, combat procs |
| `path_progress.gd` | One player's Path: 128-bit `owned_mask` (with legacy `owned` u64 bridge), Cores, `steps_used` (with legacy `stepped` bridge) |
| `path_rules.gd` | Pure rules: take, atomic batch take, connectivity-checked refund/respec, configurable `steps_per_break`, new break, Cores paid |
| `data/tree_spec.json`, `data/node_index_lock.json`, `data/path_tree.tres` | Single-source JSON spec + index stability lock compiled via `python tools/build_path_tree.py --write` (verify with `--check`) |

## Rules that aren't obvious
- **Nodes travel by index:** bit i of the owned mask is `PathTree.nodes[i]`, in the request and
  the player snapshot. Appending is safe; reordering or removing breaks saved masks and old peers.
  The owner's snapshot has the whole mask; everyone else's carries one 1-byte piece per tick in
  turn (`PathMask.piece`, 16 pieces), and `PlayerNetSync` puts them together, so others see a
  new node within 16 ticks (about 0.27 s).
- **The host decides** (rule 1): `WaveMode` turns `EventBus.path_step_requested` into
  `REQUEST_PATH`, `modes/waves/wave_path.gd` checks it with `PathRules` and pays Cores. Clients
  only use PathRules to show what can be taken.
- **A step needs a break** (`Phase.BREAK`, not the lobby). An early call never starts a break,
  so that break's step is skipped.
- **Effects that change `simulate()`** (move speed, fire rate, reload) are worked out from the
  owned mask in `PlayerLoadout._apply`, on the host and in the owner's prediction alike.
- `excludes` works both ways: listing it on one of the two nodes is enough.
- Numbers belong in the node's `.tres` (rule 6); Core payouts in `MatchSettings`.

## Tests
`tests/path/`, `tests/ui/test_path_text.gd`, the layout test, and smoke D (a client takes
Fortitude over the network).
