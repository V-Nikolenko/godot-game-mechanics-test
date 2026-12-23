## TorpedoTubeMount - the TORPEDO_TUBE variant of `TurretMount` (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.4; Phase 12 t4).
##
## TELEGRAPH is the tube's lock glow (`charge_seconds`; the host's light goes CHARGING and the muzzle lamp goes white = "locked"), then ONE energy
## torpedo (`EnemyOrdnanceScenes.ENERGY_TORPEDO`, a PURSUIT_BOMB `EnemyOrdnance`) leaves along the barrel at `launch_speed` with the mount's predicted
## aim point as its fallback target; it steers itself from there. One torpedo per cycle: `charge_seconds` + `cooldown_seconds`.
##
## **Fires past cover** (`fires_past_cover()` true): the torpedo steers, so the brain never holds this mount for want of line of sight.
##
## **Pool.** One persistent `TorpedoPool` (the host's root child, `persist_after_owner_death`), so a torpedo in flight outlives its tube's part and frees
## itself on `expired`. Size `ceil(max_time / (period * pool_period_factor)) + 1`, `max_time` read from the torpedo scene's `ProjectileLifetime`.
##
## Tuning is this scene's exports (`torpedo_tube_mount.tscn`) and the torpedo scene's; gates read them through `TurretMountScenes.export_of()`.
class_name TorpedoTubeMount
extends TurretMount

## Phase 16 t7: beside `TurretMount`'s maps (a subclass constant needs its own name).
const DIFFICULTY_LEVERS_TORPEDO_TUBE := {
	&"charge_seconds": &"telegraph",
}

const TORPEDO_POOL := &"TorpedoPool"
## The lock glow at the muzzle: white-blue, "locked".
const GLOW_COLOR := Color(0.85, 0.95, 1.0, 0.9)

## TELEGRAPH: the lock glow before the launch, s.
@export var charge_seconds: float = 1.0
## The torpedo's launch speed, px/s (it accelerates to its own `final_speed` after its steer window).
@export var launch_speed: float = 160.0

## Torpedoes not launched because the pool was exhausted.
var torpedoes_refused: int = 0


func pool_specs() -> Array[Dictionary]:
	var max_time := float(EnemyBeamScenes.export_of_scene(EnemyOrdnanceScenes.ENERGY_TORPEDO, &"max_time", 10.0, ^"ProjectileLifetime"))
	var period := maxf(_period() * pool_period_factor, 0.001)
	var specs: Array[Dictionary] = []
	specs.append({
		"name": TORPEDO_POOL,
		"scene": EnemyOrdnanceScenes.ENERGY_TORPEDO,
		"size": ceili(max_time / period) + 1,
		"persist": true,
	})
	return specs


func _ready() -> void:
	phase_changed.connect(func(_p: int) -> void: queue_redraw())
	queue_redraw()


func fires_past_cover() -> bool:
	return true


# --- hooks -------------------------------------------------------------------------------------------------------------------------------------

func _shot_speed() -> float:
	return launch_speed


func _telegraph_seconds() -> float:
	return charge_seconds


func _fire_tick(_delta: float, can_fire: bool) -> bool:
	if not can_fire:
		_stop_weapon()
		return true
	var pool := _pools.get(TORPEDO_POOL) as BulletPool
	var torpedo: EnemyOrdnance = pool.acquire(muzzle_position()) as EnemyOrdnance if pool != null else null
	if torpedo == null:
		torpedoes_refused += 1
		return true
	torpedo.launch(Vector2.RIGHT.rotated(global_rotation), launch_speed, _aim_point)
	round_fired.emit(torpedo)
	return true


func _stop_weapon() -> void:
	queue_redraw()


# --- internals ---------------------------------------------------------------------------------------------------------------------------------

## Shortest time between two launches: the glow plus the cooldown.
func _period() -> float:
	return charge_seconds + cooldown_seconds


## The muzzle lamp glows through TELEGRAPH (a code-drawn light; the head is the `Head` sprite).
func _draw() -> void:
	if _phase == Phase.TELEGRAPH:
		draw_circle(Vector2(_muzzle.position.x if _muzzle != null else 28.0, 0.0), 6.0, GLOW_COLOR)
