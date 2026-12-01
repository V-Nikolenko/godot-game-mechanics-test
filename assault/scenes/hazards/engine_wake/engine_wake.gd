## One puff of the Dreadnought's engine wake (Phase 12 plan §2.5): a short-lived stress field, the `ReactorField` precedent. A `HazardField`
## with the numbers set in the scene (no pull, no slow; only hull stress), a code-drawn exhaust disc and ring, and three additions: the
## stress stops `damage_cutoff` seconds before the puff frees itself (the drawing fades over exactly that window, so it hurts only while
## drawn bright), `set_owner_group()` (the puff never burns, or steers away, its own ship) and `set_scale_factors()` (a listing ship
## overburns). The stress is the base script's, by centre distance through `Hazards.pulse_damage`; nothing here touches a ship.
class_name EngineWake
extends HazardField

const DISC_COLOR := Color(1.0, 0.62, 0.25, 0.45)
const CORE_COLOR := Color(1.0, 0.95, 0.8, 0.55)
const RING_COLOR := Color(1.0, 0.5, 0.15, 0.9)
const RING_WIDTH := 2.0
const RING_POINTS := 32

## No stress in the last this many seconds of the puff's life; the drawing fades to nothing over the same window.
@export var damage_cutoff: float = 0.5


## Writes the owner group before `spawn_into()`: the field's stress and the avoidance info both skip it.
func set_owner_group(group: StringName) -> void:
	damage_exempt_group = group
	_info.exempt_group = group


## Multiplies the footprint (`radius`, `damage_radius`) and the life before spawning. Call once, before `spawn_into()`.
func set_scale_factors(radius_factor: float, life_factor: float) -> void:
	radius *= radius_factor
	damage_radius *= radius_factor
	duration *= life_factor


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	queue_redraw()


func _stress_enabled() -> bool:
	return super() and _age < duration - damage_cutoff


## 1.0 until `damage_cutoff` before the end of the puff's life, then linear to 0. Always 1.0 for a permanent puff.
func fade_alpha() -> float:
	if duration <= 0.0 or damage_cutoff <= 0.0:
		return 1.0
	return clampf((duration - _age) / damage_cutoff, 0.0, 1.0)


## The radius the ring is drawn at: the damage radius, so what you see burning is what burns.
func drawn_radius() -> float:
	return damage_radius


func _draw() -> void:
	var a := fade_alpha()
	var r := drawn_radius()
	draw_circle(Vector2.ZERO, r, Color(DISC_COLOR, DISC_COLOR.a * a))
	draw_circle(Vector2.ZERO, r * 0.5, Color(CORE_COLOR, CORE_COLOR.a * a))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, RING_POINTS, Color(RING_COLOR, RING_COLOR.a * a), RING_WIDTH, true)
