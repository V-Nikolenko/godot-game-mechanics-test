extends RouteActions
## The Gatling Interceptor's route action (Phase 15 t11, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.12):
## `stream(rounds 10, gap 0.06, spin_up 0.25, speed = config.round_speed, aimed true)`. A `spin_up` of CHARGING light, then `rounds`
## Gatling Stream rounds of the `StreamPool` `gap` seconds apart (ARMED while they leave), released only while the hull is inside the
## shake-free view. The aim direction is fixed at the first round (at the player when `aimed`, else along the nose); each round
## alternates a fixed +3 / -3 degree jitter about it (no RNG, `JITTER_DEG`). Damage is `config.round_damage`. The numbers are
## *(judgement)*. One stream at a time; `describe()` is static (defaults only).

const STREAM := &"stream"
const DEFAULTS := {"rounds": 10, "gap": 0.06, "spin_up": 0.25, "speed": 0.0, "aimed": true}
## Alternating half-angle jitter per round, degrees.
const JITTER_DEG := 3.0
## Rounds leave this far ahead of the hull centre along their direction (px).
const MUZZLE := 20.0

var _burst := RouteBurst.new()
var _speed := 0.0
var _aimed := true


func describe() -> Dictionary:
	var d := super.describe()
	var duration := float(DEFAULTS["spin_up"]) + maxf(int(DEFAULTS["rounds"]) - 1, 0) * float(DEFAULTS["gap"])
	d[STREAM] = entry(duration, false, true, false, 0.0, DEFAULTS.duplicate())
	return d


func start(action: StringName, params: Dictionary) -> bool:
	if action != STREAM:
		return super.start(action, params)
	if _burst.active:
		return false
	var cfg := _config()
	_speed = float(params.get("speed", 0.0))
	if _speed <= 0.0 and cfg != null:
		_speed = cfg.round_speed
	_aimed = bool(params.get("aimed", DEFAULTS["aimed"]))
	_burst.begin(follower.route_time(), int(params.get("rounds", DEFAULTS["rounds"])), float(params.get("gap", DEFAULTS["gap"])),
			float(params.get("spin_up", DEFAULTS["spin_up"])))
	_set_light(StateLight.State.CHARGING)
	return true


func tick(delta: float) -> void:
	super.tick(delta)
	if not _burst.active:
		return
	for i in _burst.take_due(follower.route_time()):
		_set_light(StateLight.State.ARMED)
		if not _burst.dir_fixed:
			_burst.dir = _first_direction()
			_burst.dir_fixed = true
		if in_view():
			var jitter := deg_to_rad(JITTER_DEG if i % 2 == 0 else -JITTER_DEG)
			_release(_burst.dir.rotated(jitter))
	if _burst.finished():
		_end()


func cancel() -> void:
	super.cancel()
	_end()


func busy() -> bool:
	return super.busy() or _burst.active


# --- internals --------------------------------------------------------------------------------------------------------------

func _config() -> GatlingInterceptorConfig:
	if actor == null:
		return null
	return actor.get(&"config") as GatlingInterceptorConfig


func _first_direction() -> Vector2:
	if _aimed:
		var to := aim_point() - actor.global_position
		if to.length_squared() > 1e-6:
			return to.normalized()
	return Vector2.RIGHT.rotated(actor.rotation + EnemyMover.sprite_forward_angle_of(actor))


func _release(dir: Vector2) -> void:
	var cfg := _config()
	var pool := actor.get_node_or_null("StreamPool") as BulletPool
	if cfg == null or pool == null:
		return
	pool_fire(pool, actor.global_position + dir * MUZZLE, dir, _speed, cfg.round_damage)


func _end() -> void:
	if not _burst.active:
		return
	_burst.stop()
	_set_light(StateLight.State.OFF)


func _set_light(state: int) -> void:
	var light := _state_light()
	if light != null:
		light.set_state(state)
