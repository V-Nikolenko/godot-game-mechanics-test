class_name RouteFollower
extends Node
## Flies its parent along an authored `EnemyRoute` (Phase 15 t3, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.4): the
## **only writer** of a route ship's position and rotation, on its own physics tick, with its own clock (the summed physics
## delta). The route is fixed in the world when the ship appears (`AssaultFrame.origin()`, or `origin_override` from a launcher);
## later camera pans never move it.
##
## **Setup waits for the actor.** It may be added before the ship enters the tree or before the ship's `_ready()` ran (BaseEnemy
## resolves its brain, mover and `contact_profile` in its own `_ready()`, after its children's), so `_ready()` awaits the actor's
## `ready` first. Setup then runs the suspension sequence on a `CharacterBody2D` (the actor's own `_physics_process` off, an
## `AIStateMachine` child disabled, `suspend_ai()` when present: brain `on_suspended()` once, mover halted, contact armed), marks
## it route-driven (duck-typed `set_route_driven(true)`), fixes the origin and places the actor on point 0.
##
## **Each tick:** the EMP hold first (below); then the clock; then exit mode (past the end), a motion override from the actions,
## or the sampled point; then due cues in time order; the actions' `tick()`; the actor's duck-typed `route_tick(delta)` last (its
## own `_physics_process` is off, so a non-brain actor keeps a physics-clocked job there).
##
## **The end rule** (replaces every camera cull for route ships): when the route is done the actor is freed at once if its hull
## rect does not intersect `EnemyWorld.view_rect()` (shake-free); otherwise it keeps its last heading at the last leg's nominal
## speed (at least `min_exit_speed`) until the hull leaves the view or its centre leaves `EnemyWorld.projectile_world_rect()`.
## No cue fires and no action ticks in exit mode.
##
## **EMP:** while the actor `is_emp_disrupted()`, the follower counts the window (`actor.step_emp(delta)`, the actor's own tick
## being off), calls `cancel()` on its actions once per window, re-writes the held position and rotation and does not advance the
## clock. The route resumes on the tick the window ends. The hull stays in physics: an EMP'd route ship can be shot.

signal route_finished()
signal cue_fired(index: int)

## Clock rule shared with the EMP window: a time is reached when `target - t <= 1e-6`.
const CLOCK_EPSILON := 1e-6

@export var route: EnemyRoute
@export var anchor: AssaultFrame.RouteSpawnAnchor = AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN
## A launcher's world origin (a carrier hangar, §2.18), used instead of `AssaultFrame` when finite.
@export var origin_override: Vector2 = Vector2.INF
## Lowest speed past the route's end, px/s (judgement, plan §2.4).
@export var min_exit_speed: float = 120.0
## false: the ship is freed on the tick the route ends, even in view (the end rule's overrun is off; the Bonus Drone, whose route
## is exactly its old 4.0 s life, Phase 15 t10). True (default) is the end rule above.
@export var overrun: bool = true
## PLAYER facing and `RouteActions` `face_player` turn rate, rad/s (judgement, plan §2.4). It stays here, not on `RouteActions`: the follower writes rotation.
@export var face_turn_rate: float = 3.0

## Compiled launch routes the spawn carries, by node name (points relative to the launch point); read by
## `RouteActions.launch_route()`. Filled by `WaveManager` in t6; empty by default.
var launch_routes: Dictionary = {}
## The `WaveManager` that spawned this ship (set by `WaveManager._spawn_ship()`; null for a follower built by hand), so an action can
## find a named partner through `RouteActions.live_spawn()` (Phase 15 t15: the Support Ship's ward; t16: the twin pair).
var wave_manager: WaveManager = null

## The ship this follower drives (its parent), set in `_ready()`.
var actor: Node2D

var _timeline: RouteTimeline
var _origin := Vector2.ZERO
var _t := 0.0
var _set_up := false
## The per-family action set (`RouteActions`, t4: `RouteActions.script_for_script(actor.get_script())`, built in `_setup()`); null =
## no actions (an ally or an asteroid). Duck-typed: `start(action, params) -> bool`, `cancel()`, `tick(delta)`,
## `motion_override() -> bool`, `override_position(delta) -> Vector2`, `override_rotation() -> float`.
var _actions: RefCounted = null
## `_actions.describe()`, read once (the `ends_route` flag of a started action).
var _described: Dictionary = {}
## True once an `ends_route` action started: no later cue fires.
var _cues_closed := false
## `RouteActions` `face_player`: the follower turns the hull toward the player at `face_turn_rate`, then back to the route's face.
var _face_player := false
var _face_returning := false
## Cue indices with a valid time, in firing order (time, then index), and their times.
var _cue_order := PackedInt32Array()
var _cue_times := PackedFloat64Array()
var _next_cue := 0
var _emp_held := false
var _finished := false
var _exiting := false
var _exit_dir := Vector2.ZERO
var _exit_speed := 0.0
var _last_position := Vector2.ZERO
var _last_rotation := 0.0


func _ready() -> void:
	actor = get_parent() as Node2D
	if actor == null:
		push_error("RouteFollower: the parent must be a Node2D; inert")
		return
	if route == null:
		push_error("RouteFollower: no route on %s; inert" % actor.name)
		return
	if not actor.is_node_ready():
		await actor.ready
	if not is_instance_valid(actor) or not is_inside_tree():
		return
	_setup()


## Seconds since spawn by this follower's clock (held through an EMP window).
func route_time() -> float:
	return _t


## The world position of the route's view pixel (0, 0), fixed at setup.
func origin() -> Vector2:
	return _origin


func timeline() -> RouteTimeline:
	return _timeline


## The action set built for this ship (null = none).
func actions() -> RefCounted:
	return _actions


## `RouteActions` `face_player` on / off. Off turns the hull back to the route's face at the same rate, then rejoins it.
func set_face_player(on: bool) -> void:
	if on:
		_face_player = true
		_face_returning = false
	elif _face_player:
		_face_player = false
		_face_returning = true


## True once the route is done and the actor is leaving along its last heading.
func is_exiting() -> bool:
	return _exiting


## Ends the route now (an `ends_route` action, t4): `route_finished`, then the end rule from the current position and heading.
## No later cue fires. `exit_dir` / `exit_speed` (both optional, t12) give the heading and speed the end rule keeps flying at instead
## of the route's own: a dash hands back along its locked direction at its own speed.
func finish_route(exit_dir := Vector2.ZERO, exit_speed := 0.0) -> void:
	if _finished or not _set_up:
		return
	_finished = true
	_cancel_actions()
	route_finished.emit()
	if not is_instance_valid(actor) or actor.is_queued_for_deletion():
		return
	if not overrun or not _hull_in(EnemyWorld.view_rect(get_tree())):
		_free_actor()
		return
	var s := _timeline.sample(_t)
	_exiting = true
	_exit_dir = Vector2.from_angle(s.heading)
	var speed := s.speed if not s.done and s.speed > 0.0 else _timeline.exit_speed()
	if exit_dir.length_squared() > 1e-12:
		_exit_dir = exit_dir.normalized()
		speed = exit_speed
	_exit_speed = maxf(speed, min_exit_speed)


func _setup() -> void:
	if actor is CharacterBody2D:
		actor.set_physics_process(false)
		var state_machine := actor.get_node_or_null("AIStateMachine")
		if state_machine != null:
			state_machine.process_mode = Node.PROCESS_MODE_DISABLED
		if actor.has_method(&"suspend_ai"):
			actor.call(&"suspend_ai")
	if actor.has_method(&"set_route_driven"):
		actor.call(&"set_route_driven", true)
	_timeline = RouteTimeline.new(route)
	if origin_override.is_finite():
		_origin = origin_override
	else:
		if not AssaultFrame.has_camera(get_tree()):
			push_error("RouteFollower: no camera to anchor %s to; origin (0, 0)" % actor.name)
		_origin = AssaultFrame.origin(get_tree(), anchor)
	_build_cues()
	_build_actions()
	var s := _timeline.sample(0.0)
	actor.global_position = _origin + s.position
	_face(s, 0.0, true)
	_remember()
	_set_up = true


func _physics_process(delta: float) -> void:
	if not _set_up or not is_instance_valid(actor) or actor.is_queued_for_deletion():
		return
	if _emp_hold(delta):
		return
	_t += delta
	if _exiting:
		actor.global_position += _exit_dir * _exit_speed * delta
		_remember()
		_route_tick(delta)
		_check_exit()
		return
	var overriding: bool = _actions != null and _actions.has_method(&"motion_override") and _actions.call(&"motion_override")
	if overriding:
		actor.global_position = _actions.call(&"override_position", delta)
		actor.rotation = _actions.call(&"override_rotation")
	else:
		var s := _timeline.sample(_t)
		actor.global_position = _origin + s.position
		_face(s, delta, false)
	_remember()
	_fire_cues()
	if _actions != null and _actions.has_method(&"tick"):
		_actions.call(&"tick", delta)
	_route_tick(delta)
	# An `ends_route` action that owns the motion (a dash) finishes the route itself; the route's own end does not cut it short.
	if not _finished and not (overriding and _cues_closed) and _timeline.total_time() - _t <= CLOCK_EPSILON:
		finish_route()


## True while the actor's EMP window holds the route this tick. The tick the window ends returns false (the route resumes).
func _emp_hold(delta: float) -> bool:
	if not actor.has_method(&"is_emp_disrupted") or not actor.call(&"is_emp_disrupted"):
		_emp_held = false
		return false
	if not _emp_held:
		_emp_held = true
		if _actions != null and _actions.has_method(&"cancel"):
			_actions.call(&"cancel")
	if actor.has_method(&"step_emp"):
		actor.call(&"step_emp", delta)
	if actor.call(&"is_emp_disrupted"):
		actor.global_position = _last_position
		actor.rotation = _last_rotation
		return true
	_emp_held = false
	return false


func _build_actions() -> void:
	var script := RouteActions.script_for_script(actor.get_script())
	if script != null:
		_actions = script.new()
		_actions.call(&"setup", actor, self)
		_described = _actions.call(&"describe")
	actor.tree_exiting.connect(_cancel_actions)


## Cancels the running actions (route end, the actor leaving the tree, an EMP window). Idempotent by contract of `cancel()`.
func _cancel_actions() -> void:
	if _actions != null and _actions.has_method(&"cancel"):
		_actions.call(&"cancel")


func _build_cues() -> void:
	var pairs: Array = []
	for i in route.cues.size():
		var cue := route.cues[i]
		if cue == null:
			continue
		var at := _timeline.cue_time(cue)
		if at < 0.0:
			continue
		pairs.append([at, i])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for p: Array in pairs:
		_cue_times.append(p[0])
		_cue_order.append(p[1])


func _fire_cues() -> void:
	while _next_cue < _cue_order.size() and not _finished and not _cues_closed and _cue_times[_next_cue] - _t <= CLOCK_EPSILON:
		var index := _cue_order[_next_cue]
		_next_cue += 1
		_start_cue(route.cues[index])
		cue_fired.emit(index)


## Starts the cue's action. A refused start is skipped, never retried; an `ends_route` action closes the cue list.
func _start_cue(cue: RouteCue) -> void:
	if _actions == null or not _actions.has_method(&"start"):
		return
	if _actions.call(&"start", cue.action, cue.params) != true:
		return
	var info: Variant = _described.get(cue.action)
	if info is Dictionary and info.get("ends_route", false):
		_cues_closed = true


## Rotation per `route.face`. `snap` (setup) turns PLAYER facing at once; later ticks turn at `face_turn_rate`.
func _face(s: RouteSample, delta: float, snap: bool) -> void:
	var forward := EnemyMover.sprite_forward_angle_of(actor)
	var target := s.heading - forward
	var turning := false
	match route.face:
		EnemyRoute.RouteFace.FIXED:
			target = PI / 2.0 + route.face_angle - forward
		EnemyRoute.RouteFace.PLAYER:
			turning = true
			target = _toward_player(target, forward)
	if _face_player:
		turning = true
		target = _toward_player(target, forward)
	if snap or not (turning or _face_returning):
		actor.rotation = target
		return
	var diff := angle_difference(actor.rotation, target)
	if _face_returning and not turning and absf(diff) <= 1e-4:
		_face_returning = false
		actor.rotation = target
		return
	var cap := face_turn_rate * delta
	actor.rotation = actor.rotation + clampf(diff, -cap, cap)


## The rotation that points the sprite at the player; `fallback` with no player or standing on it.
func _toward_player(fallback: float, forward: float) -> float:
	var player := TargetInfo.player_position(get_tree())
	if player.is_finite() and player != actor.global_position:
		return (player - actor.global_position).angle() - forward
	return fallback


func _remember() -> void:
	_last_position = actor.global_position
	_last_rotation = actor.rotation


func _route_tick(delta: float) -> void:
	if actor.has_method(&"route_tick"):
		actor.call(&"route_tick", delta)


func _check_exit() -> void:
	if not is_instance_valid(actor) or actor.is_queued_for_deletion():
		return
	var tree := get_tree()
	if not _hull_in(EnemyWorld.view_rect(tree)) or not EnemyWorld.projectile_world_rect(tree).has_point(actor.global_position):
		_free_actor()


## The hull rect (the body shape's rect x its global scale, rotation ignored) meets `view`; a shapeless actor is its centre point.
func _hull_in(view: Rect2) -> bool:
	var cs := _body_shape()
	if cs == null:
		return view.has_point(actor.global_position)
	var r := cs.shape.get_rect()
	var sc := cs.global_scale.abs()
	return view.intersects(Rect2(cs.global_position + r.position * sc, r.size * sc))


func _body_shape() -> CollisionShape2D:
	for c in actor.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape != null:
			return c
	return null


func _free_actor() -> void:
	set_physics_process(false)
	actor.queue_free()
