class_name FlashBudget
extends RefCounted
## Photosensitivity limiter (WCAG 2.2): allows at most 1 full-screen brightness change > 10%
## per second across all simultaneous strikes and screen effects.

const WINDOW_SECONDS: float = 1.0
const BRIGHTNESS_THRESHOLD: float = 0.10

var _elapsed: float = 0.0
var _last_flash_time: float = -10.0


func step(delta: float) -> void:
	if delta > 0.0:
		_elapsed += delta


## Requests a full-screen brightness change of `delta_luma` (0..1). Returns the allowed delta.
func request(delta_luma: float, reduced_flash: bool = false) -> float:
	var mag: float = clampf(delta_luma, 0.0, 1.0)
	if reduced_flash:
		mag *= 0.4
	if mag <= BRIGHTNESS_THRESHOLD:
		return mag
	if _elapsed - _last_flash_time < WINDOW_SECONDS:
		return BRIGHTNESS_THRESHOLD * 0.5
	_last_flash_time = _elapsed
	return mag
