extends RouteActions
## The Bomber's route actions (Phase 15 t14, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.15). A route bomber drops its
## ordnance only on a cue, through the root's one seam `Bomber.drop()`:
##
## - `mines(count = 4, spacing = 0.25)`: mine k (0-based) drops `k * spacing` s after the cue, at the hull's position and at
##   speed 0, so it rests exactly where it was dropped (its trigger, warning, blast and life are the config's, set by
##   `drop()`). One at a time; the bay is open and the `StateLight` ARMED while it runs (the brain's RUN light), OFF after.
## - `bay(seconds = 0.5)` (Phase 17 t5): the warning. The bay doors open and the light is CHARGING for `seconds`, then it goes
##   back to the running action's light (`mines`: ARMED, which a `bay` during it never changes) or OFF. A second `bay` while one
##   runs only lengthens it. Drops nothing.
## - `gravity_bomb(speed = 0)`: one gravity bomb along the hull's nose at `speed` (0 = `config.gravity_bomb_speed`), raised to
##   `min_gravity_bomb_speed()` (the bomb scene's `max_distance / max_time`, 112.5 px/s) so its distance cap ends it no later
##   than its clock does. Its aim point, which sets how far it travels before it goes off on its own, is the player's distance
##   along the nose, never closer than `release_floor()` (`gravity_release_lead`, or `trigger_radius + speed *
##   gravity_bomb_arm_delay` for a faster bomb).
## - `pursuit_bomb()`: one pursuit bomb launched at `config.pursuit_launch_speed` toward `aim_point(config.pursuit_lead)`.
##
## A released bomb (either kind) holds the bay open `DROP_OPEN_SECONDS` after it, without touching the light. The doors are
## open while any of the three runs; `cancel()` (an EMP, the route's end) closes them and switches the light off.
##
## Each drop is released only while the hull is inside the shake-free view; a skipped mine is not retried and does not shift
## the later ones. Measured on the follower's route clock; draws no random numbers; never writes motion. `describe()` is
## static: `ordnance_tail` is the longest the ordnance can outlive the action (a mine: `EnemyMineScenes.tail_of()` with the
## shipped config's life and warning; a bomb: its scene's `ProjectileLifetime.max_time`), and `mines`' duration is that of
## the default params, so a cue overriding `count` / `spacing` with longer values should keep its window clear by hand (lint
## L6 sweeps the described duration).

const MINES := &"mines"
const GRAVITY_BOMB := &"gravity_bomb"
const PURSUIT_BOMB := &"pursuit_bomb"
const BAY := &"bay"
const BAY_DEFAULTS := {"seconds": 0.5}
## How long the doors stay open after a bomb leaves (s).
const DROP_OPEN_SECONDS := 0.4
const SHIPPED_CONFIG_PATH := "res://assault/scenes/enemies/bomber/bomber_config.tres"
const MINES_DEFAULTS := {"count": 4, "spacing": 0.25}

var _running := false
var _start := 0.0
var _count := 0
var _spacing := 0.0
var _next := 0
var _bay_running := false
## Route time at which the running `bay` ends.
var _bay_end := 0.0
## The doors held open after a bomb, and until when (route time).
var _holding := false
var _hold_end := 0.0
## Every ordnance this action set released, in order (tests read it).
var dropped: Array[EnemyOrdnance] = []


func describe() -> Dictionary:
	var d := super.describe()
	var cfg := load(SHIPPED_CONFIG_PATH) as BomberConfig
	var mine_tail := EnemyMineScenes.tail_of(EnemyMine.Variant.PROXIMITY, cfg.mine_life, cfg.mine_warning) if cfg != null else INF
	var duration := float(MINES_DEFAULTS["count"] - 1) * float(MINES_DEFAULTS["spacing"])
	d[MINES] = entry(duration, false, true, false, mine_tail, MINES_DEFAULTS.duplicate())
	d[GRAVITY_BOMB] = entry(0.0, false, true, false, backstop_of(EnemyOrdnanceScenes.GRAVITY_BOMB), {"speed": 0.0})
	d[PURSUIT_BOMB] = entry(0.0, false, true, false, backstop_of(EnemyOrdnanceScenes.PURSUIT_BOMB))
	d[BAY] = entry(float(BAY_DEFAULTS["seconds"]), false, false, false, 0.0, BAY_DEFAULTS.duplicate())
	return d


## The `ProjectileLifetime.max_time` an ordnance scene authors (INF when it has none).
static func backstop_of(scene: PackedScene) -> float:
	var t := float(EnemyOrdnanceScenes.export_of(scene, &"max_time", 0.0, ^"ProjectileLifetime"))
	return t if t > 0.0 else INF


## The nearest a route gravity bomb is aimed along the nose (px): the brain's `gravity_release_lead`, raised to
## `trigger_radius + speed * gravity_bomb_arm_delay` for a faster bomb (the config's own rule for that lead, scaled by speed).
static func release_floor(cfg: BomberConfig, speed: float) -> float:
	return maxf(cfg.gravity_release_lead, cfg.trigger_radius + speed * cfg.gravity_bomb_arm_delay)


## The slowest a route gravity bomb is launched (px/s): `max_distance / max_time` of the bomb's `ProjectileLifetime`, so it
## covers its distance cap before its clock runs out.
static func min_gravity_bomb_speed() -> float:
	var scene := EnemyOrdnanceScenes.GRAVITY_BOMB
	var t := float(EnemyOrdnanceScenes.export_of(scene, &"max_time", 0.0, ^"ProjectileLifetime"))
	var d := float(EnemyOrdnanceScenes.export_of(scene, &"max_distance", 0.0, ^"ProjectileLifetime"))
	return d / t if t > 0.0 and d > 0.0 else 0.0


func start(action: StringName, params: Dictionary) -> bool:
	match action:
		MINES:
			if _running or _config() == null:
				return false
			_count = int(params.get("count", MINES_DEFAULTS["count"]))
			if _count <= 0:
				_count = int(MINES_DEFAULTS["count"])
			_spacing = float(params.get("spacing", MINES_DEFAULTS["spacing"]))
			if _spacing <= 0.0:
				_spacing = float(MINES_DEFAULTS["spacing"])
			_start = follower.route_time()
			_next = 0
			_running = true
			_set_light(StateLight.State.ARMED)
			_refresh_bay()
			return true
		BAY:
			var seconds := float(params.get("seconds", BAY_DEFAULTS["seconds"]))
			if seconds <= 0.0:
				seconds = float(BAY_DEFAULTS["seconds"])
			var end := follower.route_time() + seconds
			_bay_end = maxf(_bay_end, end) if _bay_running else end
			_bay_running = true
			if not _running:
				_set_light(StateLight.State.CHARGING)
			_refresh_bay()
			return true
		GRAVITY_BOMB:
			var cfg := _config()
			if cfg == null:
				return false
			var speed := float(params.get("speed", 0.0))
			if speed <= 0.0:
				speed = cfg.gravity_bomb_speed
			var floor_speed := min_gravity_bomb_speed()
			if speed < floor_speed:
				if OS.is_stdout_verbose():
					print("[BomberRouteActions] %s: gravity_bomb speed %.1f raised to %.1f" % [actor.name, speed, floor_speed])
				speed = floor_speed
			var pos := actor.global_position
			var nose := _nose()
			var reach := maxf((aim_point() - pos).dot(nose), release_floor(cfg, speed))
			_drop(EnemyOrdnance.Kind.GRAVITY_BOMB, nose, speed, pos + nose * reach)
			return true
		PURSUIT_BOMB:
			var cfg := _config()
			if cfg == null:
				return false
			var target := aim_point(cfg.pursuit_lead)
			_drop(EnemyOrdnance.Kind.PURSUIT_BOMB, target - actor.global_position, cfg.pursuit_launch_speed, target)
			return true
	return super.start(action, params)


func tick(delta: float) -> void:
	super.tick(delta)
	if _running:
		var t := follower.route_time() - _start
		while _next < _count and float(_next) * _spacing - t <= CLOCK_EPSILON:
			_drop(EnemyOrdnance.Kind.MINE, _nose(), 0.0, actor.global_position)
			_next += 1
		if _next >= _count:
			_end_mines()
	if _bay_running and _bay_end - follower.route_time() <= CLOCK_EPSILON:
		_bay_running = false
		if not _running:
			_set_light(StateLight.State.OFF)
		_refresh_bay()
	if _holding and _hold_end - follower.route_time() <= CLOCK_EPSILON:
		_holding = false
		_refresh_bay()


func cancel() -> void:
	super.cancel()
	if not (_running or _bay_running or _holding):
		return
	_running = false
	_bay_running = false
	_holding = false
	_set_light(StateLight.State.OFF)
	_refresh_bay()


func busy() -> bool:
	return super.busy() or _running or _bay_running or _holding


# --- internals --------------------------------------------------------------------------------------------------------------

func _config() -> BomberConfig:
	return actor.get(&"config") as BomberConfig if actor != null else null


## The direction the hull's nose points.
func _nose() -> Vector2:
	return Vector2.RIGHT.rotated(actor.rotation + EnemyMover.sprite_forward_angle_of(actor))


## One drop through `Bomber.drop()`, only while the hull is in view.
func _drop(kind: EnemyOrdnance.Kind, dir: Vector2, speed: float, target_point: Vector2) -> void:
	if not in_view() or not actor.has_method(&"drop"):
		return
	var o := actor.call(&"drop", kind, dir, speed, target_point) as EnemyOrdnance
	if o == null:
		return
	dropped.append(o)
	if kind != EnemyOrdnance.Kind.MINE:
		_holding = true
		_hold_end = follower.route_time() + DROP_OPEN_SECONDS
		_refresh_bay()


## The last mine is out: back to a running `bay`'s yellow, else unlit.
func _end_mines() -> void:
	_running = false
	_set_light(StateLight.State.CHARGING if _bay_running else StateLight.State.OFF)
	_refresh_bay()


func _refresh_bay() -> void:
	if actor != null and actor.has_method(&"set_bay_open"):
		actor.call(&"set_bay_open", _running or _bay_running or _holding)


func _set_light(state: int) -> void:
	var light := _state_light()
	if light != null:
		light.set_state(state)
