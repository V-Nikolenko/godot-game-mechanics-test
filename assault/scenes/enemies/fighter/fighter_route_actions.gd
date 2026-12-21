extends RouteActions
## The Fighter's route actions (Phase 15 t11, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.12). A route fighter acts only on a
## cue: a telegraph (`StateLight` CHARGING), then `count` rounds `gap` seconds apart (ARMED while they leave), all in one direction
## fixed at the first round, released only while the hull is inside the shake-free view (a round due while it is out is skipped).
##
## - `aimed_burst(count 4, gap 0.12, speed = config.aimed_speed, lead 0.0, telegraph 0.25)`: the Pulse rounds of `AimedPool`, aimed at
##   the player's position (plus `lead` seconds of its velocity) when the first round leaves.
## - `forward_burst(count 6, gap 0.08, speed = config.forward_speed, telegraph 0.2)`: the Scatter rounds of `ForwardPool` along the
##   hull's nose at the first round.
##
## `speed` 0 / a missing param means the config's speed. Damage is `config.bullet_damage`. The counts and gaps are *(judgement)*.
## One burst at a time: a second cue while one runs is refused. `describe()` is static (defaults only).

const AIMED := &"aimed_burst"
const FORWARD := &"forward_burst"
const AIMED_DEFAULTS := {"count": 4, "gap": 0.12, "speed": 0.0, "lead": 0.0, "telegraph": 0.25}
const FORWARD_DEFAULTS := {"count": 6, "gap": 0.08, "speed": 0.0, "telegraph": 0.2}
## Rounds leave this far ahead of the hull centre along their direction (px).
const MUZZLE := 20.0

var _burst := RouteBurst.new()
var _action: StringName = &""
var _speed := 0.0
var _lead := 0.0


func describe() -> Dictionary:
	var d := super.describe()
	d[AIMED] = entry(_duration(AIMED_DEFAULTS), false, true, false, 0.0, AIMED_DEFAULTS.duplicate())
	d[FORWARD] = entry(_duration(FORWARD_DEFAULTS), false, true, false, 0.0, FORWARD_DEFAULTS.duplicate())
	return d


func start(action: StringName, params: Dictionary) -> bool:
	if action != AIMED and action != FORWARD:
		return super.start(action, params)
	if _burst.active:
		return false
	var defaults: Dictionary = AIMED_DEFAULTS if action == AIMED else FORWARD_DEFAULTS
	var cfg := _config()
	var speed := float(params.get("speed", 0.0))
	if speed <= 0.0 and cfg != null:
		speed = cfg.aimed_speed if action == AIMED else cfg.forward_speed
	_action = action
	_speed = speed
	_lead = float(params.get("lead", 0.0)) if action == AIMED else 0.0
	_burst.begin(follower.route_time(), int(params.get("count", defaults["count"])), float(params.get("gap", defaults["gap"])),
			float(params.get("telegraph", defaults["telegraph"])))
	_set_light(StateLight.State.CHARGING)
	return true


func tick(delta: float) -> void:
	super.tick(delta)
	if not _burst.active:
		return
	var now := follower.route_time()
	for _i in _burst.take_due(now):
		_set_light(StateLight.State.ARMED)
		if not _burst.dir_fixed:
			_burst.dir = _first_direction()
			_burst.dir_fixed = true
		if in_view():
			_release(_burst.dir)
	if _burst.finished():
		_end()


func cancel() -> void:
	super.cancel()
	_end()


func busy() -> bool:
	return super.busy() or _burst.active


# --- internals --------------------------------------------------------------------------------------------------------------

static func _duration(p: Dictionary) -> float:
	return float(p["telegraph"]) + maxf(int(p["count"]) - 1, 0) * float(p["gap"])


func _config() -> FighterConfig:
	if actor == null:
		return null
	return actor.get(&"config") as FighterConfig


## The direction the burst fixes at its first round: at the player (aimed) or along the nose (forward).
func _first_direction() -> Vector2:
	if _action == AIMED:
		var to := aim_point(_lead) - actor.global_position
		if to.length_squared() > 1e-6:
			return to.normalized()
	return Vector2.RIGHT.rotated(actor.rotation + EnemyMover.sprite_forward_angle_of(actor))


func _release(dir: Vector2) -> void:
	var cfg := _config()
	var pool := actor.get_node_or_null("AimedPool" if _action == AIMED else "ForwardPool") as BulletPool
	if cfg == null or pool == null:
		return
	pool_fire(pool, actor.global_position + dir * MUZZLE, dir, _speed, cfg.bullet_damage)


func _end() -> void:
	if not _burst.active:
		return
	_burst.stop()
	_set_light(StateLight.State.OFF)


func _set_light(state: int) -> void:
	var light := _state_light()
	if light != null:
		light.set_state(state)
