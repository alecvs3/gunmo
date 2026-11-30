class_name PathTree
extends Resource
## Every Path node, in a fixed order: nodes travel by index (bit i of a player's owned mask is
## the node at index i, in requests and the player snapshot), so every peer uses the default
## tree at DEFAULT_PATH. Append new nodes; never reorder or remove one.

const DEFAULT_PATH: String = "res://path/data/path_tree.tres"
const LEGACY_MASK_BITS: int = 64
const MAX_NODES: int = PathMask.MAX_BITS

@export var nodes: Array[PathNode] = []
@export var clusters: Array[PathCluster] = []

var _cache_size: int = -1
var _neighbors: Array[PackedInt32Array] = []
var _requires: Array[PackedInt32Array] = []
var _rivals: Array[PackedInt32Array] = []
var _origins: PackedInt32Array = PackedInt32Array()
var _id_to_index: Dictionary = {}


static func load_default() -> PathTree:
	return load(DEFAULT_PATH)


func is_node_index(index: int) -> bool:
	return index >= 0 and index < mini(nodes.size(), MAX_NODES) and nodes[index] != null


func node(index: int) -> PathNode:
	return nodes[index] if is_node_index(index) else null


## -1 if the node is not in this tree.
func index_of(path_node: PathNode) -> int:
	var index: int = nodes.find(path_node)
	return index if is_node_index(index) else -1


## -1 if no node in this tree has `node_id`.
func index_of_id(node_id: StringName) -> int:
	if node_id.is_empty():
		return -1
	_ensure_indexed()
	return int(_id_to_index.get(node_id, -1))


## Call after mutating edges or node IDs on an already-queried tree.
func invalidate_cache() -> void:
	_cache_size = -1


static func owns(owned: int, index: int) -> bool:
	return index >= 0 and index < LEGACY_MASK_BITS and owned & (1 << index) != 0


## The owned nodes' effects, in tree order (legacy 64-bit mask).
func owned_effects(owned: int) -> Array[PathEffect]:
	return owned_effects_mask(PathMask.from_u64(owned))


## The owned nodes' effects, in tree order (128-bit PathMask).
func owned_effects_mask(mask: PackedByteArray) -> Array[PathEffect]:
	var effects: Array[PathEffect] = []
	for i in mini(nodes.size(), MAX_NODES):
		if PathMask.has(mask, i) and nodes[i] != null:
			effects.append_array(nodes[i].effects)
	return effects


## One bonus per UpgradeData.Stat (index = the stat), summed over the owned nodes.
func stat_bonuses(owned: int) -> PackedFloat32Array:
	var bonuses := PackedFloat32Array()
	bonuses.resize(UpgradeData.Stat.size())
	for effect in owned_effects(owned):
		for stat in UpgradeData.Stat.values():
			bonuses[stat] += effect.stat_bonus(stat)
	return bonuses


func shop_price_multiplier(owned: int) -> float:
	var multiplier: float = 1.0
	for effect in owned_effects(owned):
		multiplier *= effect.shop_price_multiplier()
	return multiplier


func extra_boss_cores(owned: int) -> int:
	return extra_boss_cores_mask(PathMask.from_u64(owned))


func extra_boss_cores_mask(mask: PackedByteArray) -> int:
	var extra: int = 0
	for effect in owned_effects_mask(mask):
		extra += effect.extra_boss_cores()
	return extra


## The nodes that lock node `index` out (and that it locks out): `excludes` works both ways.
func rivals(index: int) -> Array[int]:
	var found: Array[int] = []
	if not is_node_index(index):
		return found
	_ensure_indexed()
	for rival in _rivals[index]:
		found.append(rival)
	return found


## Symmetrized undirected neighbor indices for node `index`, sorted ascending.
func neighbor_indices(index: int) -> PackedInt32Array:
	if not is_node_index(index):
		return PackedInt32Array()
	_ensure_indexed()
	return _neighbors[index]


## Hard AND-prerequisite indices for node `index`.
func requires_indices(index: int) -> PackedInt32Array:
	if not is_node_index(index):
		return PackedInt32Array()
	_ensure_indexed()
	return _requires[index]


## Indices of all nodes marked PathNode.Kind.ORIGIN, sorted ascending.
func origin_indices() -> PackedInt32Array:
	_ensure_indexed()
	return _origins


## The branches in the order their first node appears.
func branches() -> Array[String]:
	var names: Array[String] = []
	for path_node in nodes:
		if path_node != null and path_node.branch not in names:
			names.append(path_node.branch)
	return names


func _ensure_indexed() -> void:
	var count: int = mini(nodes.size(), MAX_NODES)
	if _cache_size == count:
		return
	_rebuild_cache(count)


func _rebuild_cache(count: int) -> void:
	_cache_size = count
	_neighbors.clear()
	_requires.clear()
	_rivals.clear()
	_origins = PackedInt32Array()
	_id_to_index.clear()
	for _i in count:
		_neighbors.append(PackedInt32Array())
		_requires.append(PackedInt32Array())
		_rivals.append(PackedInt32Array())
	for i in count:
		_index_node(i)
	for i in count:
		_neighbors[i].sort()
		_rivals[i].sort()


func _index_node(index: int) -> void:
	var path_node: PathNode = nodes[index]
	if path_node == null:
		return
	if not path_node.id.is_empty():
		_id_to_index[path_node.id] = index
	if path_node.kind == PathNode.Kind.ORIGIN:
		_origins.append(index)
	for other in path_node.neighbors:
		var other_index: int = index_of(other)
		if other_index >= 0 and other_index != index:
			_append_unique(_neighbors[index], other_index)
			_append_unique(_neighbors[other_index], index)
	for needed in path_node.requires:
		var needed_index: int = index_of(needed)
		if needed_index >= 0 and needed_index != index:
			_append_unique(_requires[index], needed_index)
	for rival in path_node.excludes:
		var rival_index: int = index_of(rival)
		if rival_index >= 0 and rival_index != index:
			_append_unique(_rivals[index], rival_index)
			_append_unique(_rivals[rival_index], index)


static func _append_unique(list: PackedInt32Array, value: int) -> void:
	if not list.has(value):
		list.append(value)
