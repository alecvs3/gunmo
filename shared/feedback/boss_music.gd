class_name BossMusic
extends RefCounted
## Pure 5-stem boss music controller (Foster 96 BPM, Listener 104 BPM, Understudy 112 BPM).
## Act n fades in stem n; Blackout isolates only stem 0 (the solo string).

const STEM_COUNT: int = 5
const BPM_BY_BOSS: Dictionary = {1: 96, 2: 104, 3: 112}


static func bpm_for(boss_id: int) -> int:
	return int(BPM_BY_BOSS.get(boss_id, 104))


## Linear target weights (0..1) for each of the 5 stems given `act_index` and `in_blackout`.
static func stem_weights(act_index: int, in_blackout: bool = false) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(STEM_COUNT)
	if in_blackout:
		out[0] = 1.0
		for i in range(1, STEM_COUNT):
			out[i] = 0.0
		return out
	var active_stems: int = clampi(act_index + 1, 1, STEM_COUNT)
	for i in STEM_COUNT:
		out[i] = 1.0 if i < active_stems else 0.0
	return out
