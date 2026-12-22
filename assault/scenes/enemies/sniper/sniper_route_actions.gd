extends RouteActions
## The Sniper's route actions (Phase 15 t13, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.14). A route sniper takes its shot
## only from a pause on screen:
##
## - `rail_shot(aim = 0, lock = 0, lead = 0.0)`: `needs_stop`. The `SniperTelegraph` line tracks `aim_point(lead)` for `aim` seconds
##   (0 = `config.aim_seconds`), freezes on the point for `lock` seconds (0 = `config.lock_seconds`), then one `RailPool` round
##   (`config.rail_speed`, `config.rail_damage`, a `RailTrail`) leaves the `Muzzle` along the frozen line. The barrel unfolds in aim
##   and lock and folds after, through `SniperBrain.step_barrel()`, as the brain does it. The round is released only while the hull
##   is inside the shake-free view at the fire instant, and the line is shown only in view.
##
## Refused while the route is moving (the follower's clock is outside every stop's hold) and while a shot is running. Measured on
## the follower's route clock; draws no random numbers; never writes the ship's rotation. `describe()` is static: its duration is
## the shipped config's `aim_seconds + lock_seconds` (the number lint L5 reads), so an `aim` / `lock` override should keep the
## cue's stop long enough by hand.

const RAIL_SHOT := &"rail_shot"
const SHIPPED_CONFIG_PATH := "res://assault/scenes/enemies/sniper/sniper_config.tres"
const DEFAULTS := {"aim": 0.0, "lock": 0.0, "lead": 0.0}

enum Phase { OFF, AIM, LOCK }

var _phase: int = Phase.OFF
var _start := 0.0
var _aim := 0.0
var _lock := 0.0
var _lead := 0.0
var _lock_point := Vector2.ZERO
var rounds_fired := 0
var last_round: EnemyBullet = null


func describe() -> Dictionary:
	var d := super.describe()
	var cfg := load(SHIPPED_CONFIG_PATH) as SniperConfig
	var duration := (cfg.aim_seconds + cfg.lock_seconds) if cfg != null else 0.0
	d[RAIL_SHOT] = entry(duration, true, true, false, 0.0, DEFAULTS.duplicate())
	return d


func start(action: StringName, params: Dictionary) -> bool:
	if action != RAIL_SHOT:
		return super.start(action, params)
	var cfg := _config()
	var brain := _brain()
	if _phase != Phase.OFF or cfg == null or brain == null or not _at_stop():
		return false
	_aim = float(params.get("aim", 0.0))
	if _aim <= 0.0:
		_aim = cfg.aim_seconds
	_lock = float(params.get("lock", 0.0))
	if _lock <= 0.0:
		_lock = cfg.lock_seconds
	_lead = float(params.get("lead", 0.0))
	_start = follower.route_time()
	_phase = Phase.AIM
	_set_light(StateLight.State.CHARGING)
	_show(aim_point(_lead), false)
	return true


func tick(delta: float) -> void:
	super.tick(delta)
	if _phase != Phase.OFF:
		var t := follower.route_time() - _start
		if _phase == Phase.AIM:
			if _aim - t <= CLOCK_EPSILON:
				_phase = Phase.LOCK
				_lock_point = aim_point(_lead)
				_set_light(StateLight.State.COMMIT)
			else:
				_show(aim_point(_lead), false)
		if _phase == Phase.LOCK:
			if _aim + _lock - t <= CLOCK_EPSILON:
				_fire()
				_end()
			else:
				_show(_lock_point, true)
	var brain := _brain()
	if brain != null and (_phase != Phase.OFF or brain.barrel_open > 0.0):
		brain.step_barrel(delta, _phase != Phase.OFF)


func cancel() -> void:
	super.cancel()
	_end()


func busy() -> bool:
	return super.busy() or _phase != Phase.OFF


## The point the line froze on (valid from the first lock tick).
func lock_point() -> Vector2:
	return _lock_point


## 0 off, 1 aim, 2 lock.
func phase() -> int:
	return _phase


# --- internals --------------------------------------------------------------------------------------------------------------

func _config() -> SniperConfig:
	return actor.get(&"config") as SniperConfig if actor != null else null


func _brain() -> SniperBrain:
	return actor.get_node_or_null("Brain") as SniperBrain if actor != null else null


func _telegraph() -> SniperTelegraph:
	return actor.get_node_or_null("Telegraph") as SniperTelegraph if actor != null else null


## The route clock sits inside some stop's hold (arrival to departure).
func _at_stop() -> bool:
	var tl := follower.timeline() if follower != null else null
	if tl == null:
		return false
	var t := follower.route_time()
	for i in follower.route.stops.size():
		var span := tl.time_at_stop(i)
		if span.x >= 0.0 and t - span.x >= -CLOCK_EPSILON and span.y - t >= -CLOCK_EPSILON:
			return true
	return false


## The aim line, only while the hull is in view.
func _show(point: Vector2, locked: bool) -> void:
	var line := _telegraph()
	if line == null:
		return
	if in_view():
		line.show_line(point, locked)
	else:
		line.hide_line()


func _fire() -> void:
	var cfg := _config()
	var muzzle := actor.get_node_or_null("Muzzle") as Marker2D
	var pool := actor.get_node_or_null("RailPool") as BulletPool
	if cfg == null or muzzle == null or pool == null or not in_view():
		return
	var from := muzzle.global_position
	var round_ := pool.acquire(from) as EnemyBullet
	if round_ == null:
		return
	round_.set_direction(_lock_point - from)
	round_.speed = cfg.rail_speed
	var hit_box := round_.get_node_or_null("HitBox") as HitBox
	if hit_box != null:
		hit_box.damage = cfg.rail_damage
	RailTrail.spawn(round_, from, cfg.trail_fade)
	last_round = round_
	rounds_fired += 1


func _end() -> void:
	if _phase == Phase.OFF:
		return
	_phase = Phase.OFF
	var line := _telegraph()
	if line != null:
		line.hide_line()
	_set_light(StateLight.State.OFF)


func _set_light(state: int) -> void:
	var light := _state_light()
	if light != null:
		light.set_state(state)
