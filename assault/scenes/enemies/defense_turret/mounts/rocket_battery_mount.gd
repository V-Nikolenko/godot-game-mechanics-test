## RocketBatteryMount - the ROCKET_BATTERY variant of `TurretMount` (docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md §2.8; Phase 8 t8).
##
## TELEGRAPH is the tube glow (`charge_seconds`; the host's light goes CHARGING and the muzzle lamp swells), then a salvo of `salvo_count` Phase 5
## `EnemyRocket`s `salvo_gap` apart from a `BurstClock`, the first on the tick the glow ends. Each rocket is PURSUIT with probability
## `pursuit_chance` (a draw from the mount's `rng`, the brain's), else DUMB; a PURSUIT draw at a player in a lit jammer field is DUMB, and a DUMB one
## whose line is blocked is PURSUIT in a battery that draws any (`pick_kind()`). A rocket leaves along the barrel with the mount's predicted aim point
## (`launch(dir, aim_point, host)`): a DUMB one flies the barrel's line, a PURSUIT one steers on the aim point itself.
##
## **Fires past cover** (`fires_past_cover()` true): ordnance that curves round a wreck, the Missile Corvette's rule, so the brain never holds this
## mount for want of line of sight. Losing `can_fire` (power, perception) still stops the salvo.
##
## **Launcher contract.** The host answers the rocket's duck-typed questions: `launch_velocity()` (ZERO: a static host) and `rocket_clear_radius()`
## (its body radius + 4), so a rocket opens its impact box only once clear of the hull and never hits its own turret. The mount reads no host type.
##
## **Pools.** One `BulletPool` per kind, as the host's root children with `persist_after_owner_death`, so a rocket in flight outlives its turret
## and frees itself on `expired`. Sizes come from `EnemyRocketScenes.pool_size_for()` over a stand-in for the salvo (every rocket of a salvo may be of
## one kind, so each pool holds a whole salvo, times the salvos that can still be in flight).
##
## Tuning is this scene's exports (`rocket_battery_mount.tscn`) and the rocket scenes'; gates read them through `TurretMountScenes.export_of()` /
## `EnemyRocketScenes.export_of()`.
class_name RocketBatteryMount
extends TurretMount

## Phase 16 t7: beside `TurretMount`'s maps (a subclass constant needs its own name).
const DIFFICULTY_LEVERS_ROCKET_BATTERY := {
	&"charge_seconds": &"telegraph",
}

const DUMB_POOL := &"DumbPool"
const PURSUIT_POOL := &"PursuitPool"
const GLOW_COLOR := Color(1.0, 0.45, 0.2, 0.85)

## TELEGRAPH: the tube glow before the salvo, s.
@export var charge_seconds: float = 0.5
@export var salvo_count: int = 2
## Seconds between rockets of one salvo.
@export var salvo_gap: float = 0.35
## Chance each rocket of a salvo is a PURSUIT rocket; DUMB otherwise.
@export_range(0.0, 1.0) var pursuit_chance: float = 1.0 / 3.0
## Rockets launched on one salvo step, spread evenly over `fan_spread_deg` about the barrel (1 / 0: the one rocket along the barrel, the original battery).
@export var fan_count: int = 1
@export var fan_spread_deg: float = 0.0

## Rockets not launched because a pool was exhausted.
var rockets_refused: int = 0
## A fixed kind for every rocket (`EnemyRocket.Kind.DUMB` / `PURSUIT`), with no draw from `rng`; -1 (default) = today's draw. A route action
## sets it for its cue (Phase 15 t15: a route ship draws no random numbers) and puts -1 back.
var kind_override: int = -1

var _salvo := BurstClock.new()
var _firing: bool = false


func pool_specs() -> Array[Dictionary]:
	var stand_in := {"salvo_count": salvo_count * maxi(fan_count, 1), "warhead_salvo_count": 0, "salvo_period_min": _period() * pool_period_factor}
	var specs: Array[Dictionary] = []
	for entry in [[DUMB_POOL, EnemyRocket.Kind.DUMB], [PURSUIT_POOL, EnemyRocket.Kind.PURSUIT]]:
		var kind: EnemyRocket.Kind = entry[1]
		specs.append({
			"name": entry[0],
			"scene": EnemyRocketScenes.scene_for(kind),
			"size": EnemyRocketScenes.pool_size_for(kind, stand_in),
			"persist": true,
		})
	return specs


func _ready() -> void:
	phase_changed.connect(func(_p: int) -> void: queue_redraw())
	queue_redraw()


func fires_past_cover() -> bool:
	return true


# --- hooks -------------------------------------------------------------------------------------------------------------------------------------

## The rocket's cruise speed, for the lead estimate (a rocket boosts first, so this is a slight over-lead; `lead_blend` damps it).
func _shot_speed() -> float:
	return float(EnemyRocketScenes.export_of(EnemyRocket.Kind.DUMB, &"cruise_speed", 520.0))


func _telegraph_seconds() -> float:
	return charge_seconds


func _fire_tick(delta: float, can_fire: bool) -> bool:
	if not can_fire:
		_stop_weapon()
		return true
	if not _firing:
		_salvo.start(salvo_count, salvo_gap)
		_firing = true
	for _i in _salvo.advance(delta):
		_launch_step()
	if _salvo.is_running():
		return false
	_firing = false
	return true


func _stop_weapon() -> void:
	_salvo.stop()
	_firing = false
	queue_redraw()


# --- internals ---------------------------------------------------------------------------------------------------------------------------------


## Shortest time between two salvos' first rockets: glow + the salvo + the cooldown.
func _period() -> float:
	return charge_seconds + (salvo_count - 1) * salvo_gap + cooldown_seconds


## The kind of the next rocket: one draw from `rng` (PURSUIT with probability `pursuit_chance`, else DUMB). Public so a row can read the distribution.
## A seeker flies straight in a lit jammer, so a PURSUIT draw at a player standing in one is DUMB instead (Phase 19 §2.4). A DUMB rocket would die
## on cover, so otherwise a battery that mixes in guided ones (`pursuit_chance > 0`) sends a PURSUIT one down a blocked line (§2.5). Both are decided
## after the draw, so no seed moves. An ordered `kind_override` stays ordered.
func pick_kind() -> EnemyRocket.Kind:
	if kind_override >= 0:
		return kind_override as EnemyRocket.Kind
	var kind := EnemyRocket.Kind.PURSUIT if rng.randf() < pursuit_chance else EnemyRocket.Kind.DUMB
	if _player_is_jammed():
		return EnemyRocket.Kind.DUMB
	if kind == EnemyRocket.Kind.DUMB and pursuit_chance > 0.0 and _line_is_blocked():
		return EnemyRocket.Kind.PURSUIT
	return kind


## The player's own position, not `_aim_point` (a predicted point): the source `MissileCorvetteBrain._roll_kind()` uses.
func _player_is_jammed() -> bool:
	if Hazards.count() == 0:
		return false
	var target := TargetInfo.player(get_tree())
	return target.has_target and Hazards.jammer_at(target.position) != null


## Cover between the muzzle and the player (the host's own body aside); clear without a target and outside a physics frame.
func _line_is_blocked() -> bool:
	var target := TargetInfo.player(get_tree())
	if not target.has_target:
		return false
	var exclude: Array[RID] = []
	var body := _host as CollisionObject2D
	if body != null:
		exclude.append(body.get_rid())
	return CoverDetour.shot_is_blocked(get_tree(), get_world_2d().direct_space_state, muzzle_position(), target.position, exclude)


## One salvo step: `fan_count` rockets on this tick, the kth at `-spread / 2 + k * spread / (fan_count - 1)` off the barrel (one rocket: the barrel itself).
func _launch_step() -> void:
	var count := maxi(fan_count, 1)
	for k in count:
		var offset := 0.0 if count == 1 else deg_to_rad(-fan_spread_deg * 0.5 + fan_spread_deg * float(k) / float(count - 1))
		_launch_one(offset)


func _launch_one(offset: float = 0.0) -> void:
	var pursuit := pick_kind() == EnemyRocket.Kind.PURSUIT
	var pool := _pools.get(PURSUIT_POOL if pursuit else DUMB_POOL) as BulletPool
	var rocket: EnemyRocket = pool.acquire(muzzle_position()) as EnemyRocket if pool != null else null
	if rocket == null:
		rockets_refused += 1
		return
	EnemyDifficulty.apply_to_object(rocket, _rocket_level())
	rocket.launch(Vector2.RIGHT.rotated(global_rotation + offset), _aim_point, _host)
	round_fired.emit(rocket)


## The difficulty the rockets are tuned to: the host's, held down by a host that answers `rocket_difficulty_cap()` (Phase 16 t8).
func _rocket_level() -> int:
	var level := EnemyDifficulty.host_level(_host)
	if _host != null and is_instance_valid(_host) and _host.has_method(&"rocket_difficulty_cap"):
		level = mini(level, int(_host.call(&"rocket_difficulty_cap")))
	return level


## The muzzle lamp glows through TELEGRAPH (a code-drawn light; the head is the `Head` sprite).
func _draw() -> void:
	if _phase == Phase.TELEGRAPH:
		draw_circle(Vector2(_muzzle.position.x if _muzzle != null else 28.0, 0.0), 7.0, GLOW_COLOR)
