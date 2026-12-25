## WreckSparks — the short orange-white bursts a wrecked weapon bank throws (IDEAS §23; docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.14).
## A host adds one under each weapon part with `attach()`; it is off until that part is destroyed, and freed with the part.
## Presentation only. Its intervals and particle seeds come from its own generator: `use_fixed_seed` is what keeps `restart()` from drawing
## on the global random stream.
class_name WreckSparks
extends CPUParticles2D

const INTERVAL_MIN := 0.6
const INTERVAL_MAX := 1.4

var _rng := RandomNumberGenerator.new()
var _running := false
var _left := 0.0


func _init() -> void:
	use_fixed_seed = true
	emitting = false
	one_shot = true
	explosiveness = 1.0
	amount = 6
	lifetime = 0.3
	direction = Vector2.UP
	spread = 180.0
	gravity = Vector2.ZERO
	initial_velocity_min = 40.0
	initial_velocity_max = 110.0
	scale_amount_min = 1.5
	scale_amount_max = 2.5
	var colours := Gradient.new()
	colours.set_color(0, Color(1.0, 0.97, 0.85))
	colours.set_color(1, Color(1.0, 0.55, 0.15))
	color_initial_ramp = colours


## One emitter under each WEAPON part of [param parts], started by that part's destruction.
static func attach(parts: Array[EnemyModule]) -> void:
	for part in parts:
		if part.role != EnemyModule.Role.WEAPON:
			continue
		var sparks := WreckSparks.new()
		sparks.name = "WreckSparks"
		part.add_child(sparks)
		part.destroyed.connect(sparks.start.unbind(1))


func _ready() -> void:
	set_process(_running)


func start() -> void:
	_running = true
	set_process(true)
	_burst()


func stop() -> void:
	_running = false
	set_process(false)
	emitting = false


func is_running() -> bool:
	return _running


func _process(delta: float) -> void:
	if not _running:
		return
	_left -= delta
	if _left <= 1e-6:
		_burst()


func _burst() -> void:
	_left = _rng.randf_range(INTERVAL_MIN, INTERVAL_MAX)
	seed = _rng.randi()
	restart()
