class_name HitOrigin
extends RefCounted
## What produced a hit, so shields, boss damage gates, and per-origin caps can tell guns,
## blasts, pets, and Path procs apart without guessing from source_id.

enum Type {
	UNKNOWN,
	GUN,
	BLAST,
	PET,
	PET_PERCENT,
	PATH_PROC,
	ENEMY,
	BOSS,
}


static func is_pet(origin: int) -> bool:
	return origin == Type.PET or origin == Type.PET_PERCENT
