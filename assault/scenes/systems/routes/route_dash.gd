class_name RouteDash
extends RouteActions
## The shared `dash` of the Swarm Drone, the Razor Drone and (as `charge`) the Ram Corvette (Phase 15 t12,
## docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.13). A dash is an `ends_route` action that takes over motion: a **telegraph**
## (`StateLight` CHARGING; the ship keeps flying its route and turns toward the aim at the follower's `face_turn_rate`), then it
## **locks** `dir = (aim_point(lead) - position).normalized()` and flies straight along `dir` at `speed` for `seconds`, whatever the
## player does after the lock. The lock shows COMMIT (white: the direction is frozen) for the first `_commit_light_seconds()` of the
## flight, then ARMED (Phase 17 t3); a flight cut or ended inside that window drops to ARMED too. Then it finishes the route (`RouteFollower.finish_route(dir, speed)`): the end rule frees the hull at
## once when it is out of the shake-free view and otherwise lets it keep going along `dir` until it leaves. No later cue fires.
##
## Contact is already armed on a route ship, so a dash arms nothing. A family subclass says what a dash takes from its config
## (`_resolve()`), how its lead is chosen (`_lead_for()`), and what it does at the lock, at the end and on an abort (`_on_*`). Draws no
## random numbers. An EMP window cancels it: before the lock the dash is dropped (the ship rejoins its route, no later cue fires);
## after the lock it hands back along its locked direction at once and the end rule carries it out.

enum DashPhase { IDLE, TELEGRAPH, FLY }

const DASH := &"dash"
## How long the flight shows COMMIT after the lock before ARMED (s).
const COMMIT_LIGHT_SECONDS := 0.15

var dash_phase: DashPhase = DashPhase.IDLE
## Seconds / speed / duration / lead the running dash was started with.
var telegraph := 0.0
var speed := 0.0
var seconds := 0.0
var lead := 0.0
## The direction fixed at the lock (ZERO before it).
var dir := Vector2.ZERO
## True from the lock tick on.
var locked := false

var _start := 0.0
var _fly_left := 0.0
## Seconds of COMMIT left in this flight, and whether the light still owes its change to ARMED.
var _commit_left := 0.0
var _commit_showing := false
var _rotation := 0.0


# --- what a family overrides ------------------------------------------------------------------------------------------------

## `{telegraph, speed, seconds}` for a start with `params`; a missing / non-positive value falls back to the family's own.
func _resolve(_params: Dictionary) -> Dictionary:
	return {"telegraph": 0.3, "speed": 520.0, "seconds": 1.6}


## The lead (seconds of the player's velocity) used at the lock: `params_lead` as authored by default.
func _lead_for(_distance: float, params_lead: float) -> float:
	return params_lead


## How much of the flight stays COMMIT; INF keeps it white for the whole flight.
func _commit_light_seconds() -> float:
	return COMMIT_LIGHT_SECONDS


func _on_telegraph_start() -> void:
	pass


## Each telegraph tick, `progress` 0..1.
func _on_telegraph_tick(_progress: float) -> void:
	pass


func _on_lock() -> void:
	pass


## The flight ended by running out of time (`completed` true) or was cut by an EMP / the actor leaving (false); also the abort of an
## unlocked dash (`locked` false).
func _on_end(_completed: bool) -> void:
	pass


# --- the interface the follower drives ----------------------------------------------------------------------------------------

func start(action: StringName, params: Dictionary) -> bool:
	if action != DASH:
		return super.start(action, params)
	if dash_phase != DashPhase.IDLE:
		return false
	var r := _resolve(params)
	telegraph = maxf(float(r["telegraph"]), 0.0)
	speed = maxf(float(r["speed"]), 0.0)
	seconds = maxf(float(r["seconds"]), 0.0)
	lead = float(params.get("lead", 0.0))
	dir = Vector2.ZERO
	locked = false
	_start = follower.route_time()
	_rotation = actor.rotation
	dash_phase = DashPhase.TELEGRAPH
	_set_light(StateLight.State.CHARGING)
	_on_telegraph_start()
	return true


func motion_override() -> bool:
	return dash_phase != DashPhase.IDLE


func override_position(delta: float) -> Vector2:
	if dash_phase == DashPhase.TELEGRAPH:
		var now := follower.route_time()
		if now - _start - telegraph >= -CLOCK_EPSILON:
			_lock()
		else:
			_turn_toward_aim(delta)
			_on_telegraph_tick(clampf((now - _start) / telegraph, 0.0, 1.0) if telegraph > 0.0 else 1.0)
			return follower.origin() + follower.timeline().sample(now).position
	_fly_left -= delta
	return actor.global_position + dir * speed * delta


func override_rotation() -> float:
	return _rotation


func tick(delta: float) -> void:
	super.tick(delta)
	if dash_phase != DashPhase.FLY:
		return
	if _commit_showing:
		_commit_left -= delta
		if _commit_left <= CLOCK_EPSILON:
			_arm_light()
	if _fly_left <= CLOCK_EPSILON:
		_finish(true)


func cancel() -> void:
	super.cancel()
	match dash_phase:
		DashPhase.TELEGRAPH:
			dash_phase = DashPhase.IDLE
			_on_end(false)
		DashPhase.FLY:
			_finish(false)


func busy() -> bool:
	return super.busy() or dash_phase != DashPhase.IDLE


# --- internals ---------------------------------------------------------------------------------------------------------------

## Fixes the direction at the aim point (the player plus `lead` seconds of its velocity) and begins the flight.
func _lock() -> void:
	var distance := actor.global_position.distance_to(aim_point())
	var used := _lead_for(distance, lead)
	var to := aim_point(used) - actor.global_position
	dir = to.normalized() if to.length_squared() > 1e-6 else Vector2.DOWN.rotated(actor.rotation)
	_rotation = dir.angle() - EnemyMover.sprite_forward_angle_of(actor)
	locked = true
	dash_phase = DashPhase.FLY
	_fly_left = seconds
	_commit_left = _commit_light_seconds()
	_commit_showing = true
	_set_light(StateLight.State.COMMIT)
	_on_lock()


func _turn_toward_aim(delta: float) -> void:
	var to := aim_point(_lead_for(actor.global_position.distance_to(aim_point()), lead)) - actor.global_position
	if to.length_squared() <= 1e-6:
		return
	var target := to.angle() - EnemyMover.sprite_forward_angle_of(actor)
	var cap := follower.face_turn_rate * delta
	_rotation += clampf(angle_difference(_rotation, target), -cap, cap)


## Ends the flight (the phase is cleared first, so the cancel `finish_route()` itself runs is a no-op) and hands back to the end rule
## along the locked direction at the dash speed.
func _finish(completed: bool) -> void:
	dash_phase = DashPhase.IDLE
	# No tick follows the flight, so a white still showing would stay for good.
	if _commit_showing and is_finite(_commit_left):
		_arm_light()
	_on_end(completed)
	if follower != null and is_instance_valid(follower) and follower.is_inside_tree() and actor != null and is_instance_valid(actor) \
			and actor.is_inside_tree() and not actor.is_queued_for_deletion():
		follower.finish_route(dir, speed)


func _arm_light() -> void:
	_commit_showing = false
	_set_light(StateLight.State.ARMED)


func _set_light(state: int) -> void:
	var light := _state_light()
	if light != null:
		light.set_state(state)
