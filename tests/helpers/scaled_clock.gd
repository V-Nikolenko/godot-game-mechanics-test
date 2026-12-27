## The sped-up test clock of tests/README.md -> Gate time rule 1: time scale, tick rate and the step cap are multiplied
## together, so a physics tick stays 1/60 game-second and a counted wait is the same ticks, in less wall time.
## `_clock = SCALED_CLOCK.new()` before the wait, `_clock.restore()` in `after_each` (a second call does nothing).
extends RefCounted

var _time_scale: float
var _ticks: int
var _max_steps: int
var _restored: bool = false


func _init(speedup: int = 16) -> void:
	_time_scale = Engine.time_scale
	_ticks = Engine.physics_ticks_per_second
	_max_steps = Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = _ticks * speedup
	Engine.max_physics_steps_per_frame = _max_steps * speedup
	Engine.time_scale = _time_scale * speedup


func restore() -> void:
	if _restored:
		return
	_restored = true
	Engine.time_scale = _time_scale
	Engine.physics_ticks_per_second = _ticks
	Engine.max_physics_steps_per_frame = _max_steps
