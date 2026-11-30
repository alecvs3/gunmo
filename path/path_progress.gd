class_name PathProgress
extends RefCounted
## One player's Path in a run: the 128-bit owned mask, Cores to spend, and steps taken this break.
## Legacy `owned` (u64) and `stepped` (bool) properties bridge existing callers until PR 2 switches
## PlayerNetState directly to `owned_mask` and `steps_used`.

var owned_mask: PackedByteArray = PathMask.empty()
var cores: int = 0
## Number of steps taken in the current break (PathRules.start_break clears it).
var steps_used: int = 0

var owned: int:
	get:
		return PathMask.to_u64(owned_mask)
	set(value):
		owned_mask = PathMask.from_u64(value)

var stepped: bool:
	get:
		return steps_used > 0
	set(value):
		steps_used = 1 if value else 0


func owns(index: int) -> bool:
	return PathMask.has(owned_mask, index)


func duplicate_progress() -> PathProgress:
	var copy := PathProgress.new()
	copy.owned_mask = PathMask.normalized(owned_mask)
	copy.cores = cores
	copy.steps_used = steps_used
	return copy


func apply_owned_mask(mask: PackedByteArray) -> bool:
	var normalized: PackedByteArray = PathMask.normalized(mask)
	if normalized == owned_mask:
		return false
	owned_mask = normalized
	return true


func reset() -> void:
	owned_mask = PathMask.empty()
	cores = 0
	steps_used = 0
