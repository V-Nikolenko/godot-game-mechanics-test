extends RouteActions
## The Missile Corvette's route actions (Phase 15 t14, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.15). A route corvette
## launches rockets only on a cue, through the root's one seam `MissileCorvette.fire()`:
##
## - `salvo(kind = &"DUMB", count = 0, gap = -1, telegraph = -1, lead = 0.0)`: `kind` is DUMB, PURSUIT, CLUSTER or WARHEAD (a
##   name or an `EnemyRocket.Kind` int; anything else is refused); `count` 0 = the brain's `salvo_size(kind)`, `gap` < 0 =
##   `config.salvo_gap`, `telegraph` < 0 = `config.salvo_telegraph`. TELEGRAPH: the `StateLight` is CHARGING and the tube
##   lamps brighten over the telegraph, as the brain's. At its end the aim **locks** on `aim_point(lead)` and the light goes
##   ARMED; rocket i (0-based) leaves `telegraph + i * gap` s after the cue (the first on the telegraph's last tick, as the
##   brain's), every one aimed at the locked point; a WARHEAD pair is spread `config.warhead_offset` to either side across the
##   hull-to-lock line (even i +, odd i -), the brain's pair rule. `fire()` alternates the tubes. Each launch flashes the lamps,
##   which fall back to `MissileCorvetteBrain.SALVO_GLOW_FLOOR` over one gap. After the last rocket, and on `cancel()`: light
##   OFF, lamps dark.
##
## A rocket is released only while the hull is inside the shake-free view; a skipped one is not retried and does not shift the
## later ones. Measured on the follower's route clock; draws no random numbers; never writes motion. `describe()` is static:
## its duration is the shipped telegraph plus the gaps of the larger salvo (the default params: a cue overriding `count`,
## `gap` or `telegraph` with longer values should keep its window clear by hand, since lint L6 sweeps the described duration),
## and its `ordnance_tail` the longest rocket life of the four kinds (a CLUSTER's submunitions counted from its `split_time`).

const SALVO := &"salvo"
const SHIPPED_CONFIG_PATH := "res://assault/scenes/enemies/missile_corvette/missile_corvette_config.tres"
const DEFAULTS := {"kind": &"DUMB", "count": 0, "gap": -1.0, "telegraph": -1.0, "lead": 0.0}
## The kinds a route may fire (§2.15).
const KINDS: Array[EnemyRocket.Kind] = [
	EnemyRocket.Kind.DUMB, EnemyRocket.Kind.PURSUIT, EnemyRocket.Kind.CLUSTER, EnemyRocket.Kind.WARHEAD,
]

enum Phase { OFF, TELEGRAPH, SALVO }

var _phase: int = Phase.OFF
var _start := 0.0
var _kind: EnemyRocket.Kind = EnemyRocket.Kind.DUMB
var _count := 0
var _gap := 0.0
var _telegraph := 0.0
var _lead := 0.0
var _next := 0
var _flash := 0.0
var _lock_point := Vector2.ZERO
## Every rocket this action set released, in order (tests read it).
var fired: Array[EnemyRocket] = []


func describe() -> Dictionary:
	var d := super.describe()
	var cfg := load(SHIPPED_CONFIG_PATH) as MissileCorvetteConfig
	var duration := 0.0
	if cfg != null:
		duration = cfg.salvo_telegraph + float(maxi(cfg.salvo_count, cfg.warhead_salvo_count) - 1) * cfg.salvo_gap
	d[SALVO] = entry(duration, false, true, false, rocket_tail(), DEFAULTS.duplicate())
	return d


## The longest any of the four kinds can fly: its own `max_time`, and for a CLUSTER also its `split_time` plus the
## submunition's `max_time` (read from the scenes, never instantiated).
static func rocket_tail() -> float:
	var tail := 0.0
	for k in KINDS:
		tail = maxf(tail, EnemyRocketScenes.max_time_of(k))
	var split := float(EnemyRocketScenes.export_of(EnemyRocket.Kind.CLUSTER, &"split_time", 2.0))
	return maxf(tail, split + EnemyRocketScenes.max_time_of(EnemyRocket.Kind.SUBMUNITION))


## `value` as a fireable kind (a name or an int), or -1.
static func kind_of(value: Variant) -> int:
	var k := -1
	if value is int:
		k = value
	elif value is String or value is StringName:
		var named: Variant = EnemyRocket.Kind.get(String(value).to_upper())
		k = int(named) if named != null else -1
	return k if KINDS.has(k) else -1


func start(action: StringName, params: Dictionary) -> bool:
	if action != SALVO:
		return super.start(action, params)
	var cfg := _config()
	var brain := actor.get_node_or_null("Brain") as MissileCorvetteBrain if actor != null else null
	var k := kind_of(params.get("kind", DEFAULTS["kind"]))
	if _phase != Phase.OFF or cfg == null or brain == null or k < 0:
		return false
	_kind = k as EnemyRocket.Kind
	_count = int(params.get("count", 0))
	if _count <= 0:
		_count = brain.salvo_size(_kind)
	_gap = float(params.get("gap", -1.0))
	if _gap < 0.0:
		_gap = cfg.salvo_gap
	_telegraph = float(params.get("telegraph", -1.0))
	if _telegraph < 0.0:
		_telegraph = cfg.salvo_telegraph
	_lead = float(params.get("lead", 0.0))
	_start = follower.route_time()
	_next = 0
	_flash = 0.0
	_phase = Phase.TELEGRAPH
	_set_light(StateLight.State.CHARGING)
	_set_glow(0.0)
	return true


func tick(delta: float) -> void:
	super.tick(delta)
	if _phase == Phase.OFF:
		return
	var t := follower.route_time() - _start
	if _phase == Phase.TELEGRAPH:
		if _telegraph - t > CLOCK_EPSILON:
			_set_glow(t / _telegraph)
			return
		_lock_point = aim_point(_lead)
		_phase = Phase.SALVO
		_set_light(StateLight.State.ARMED)
	var launched := false
	while _next < _count and _telegraph + float(_next) * _gap - t <= CLOCK_EPSILON:
		_launch(_next)
		_next += 1
		launched = true
	if launched:
		_flash = 1.0
	elif _gap > 0.0:
		_flash = maxf(_flash - delta / _gap, 0.0)
	_set_glow(lerpf(MissileCorvetteBrain.SALVO_GLOW_FLOOR, 1.0, _flash))
	if _next >= _count:
		_end()


func cancel() -> void:
	super.cancel()
	_end()


func busy() -> bool:
	return super.busy() or _phase != Phase.OFF


## The point the salvo locked on (valid from the telegraph's end).
func lock_point() -> Vector2:
	return _lock_point


## 0 off, 1 telegraph, 2 salvo.
func phase() -> int:
	return _phase


## Where rocket `index` of the salvo is aimed: the locked point, a WARHEAD pair spread across the hull-to-lock line.
func point_for(index: int) -> Vector2:
	if _kind != EnemyRocket.Kind.WARHEAD:
		return _lock_point
	var line := _lock_point - actor.global_position
	var across := line.normalized().orthogonal() if line.length_squared() > 1e-6 else Vector2.RIGHT
	var cfg := _config()
	var offset := cfg.warhead_offset if cfg != null else 0.0
	return _lock_point + across * offset * (1.0 if index % 2 == 0 else -1.0)


# --- internals --------------------------------------------------------------------------------------------------------------

func _config() -> MissileCorvetteConfig:
	return actor.get(&"config") as MissileCorvetteConfig if actor != null else null


func _launch(index: int) -> void:
	var corvette := actor as MissileCorvette
	if corvette == null or not in_view():
		return
	var rocket := corvette.fire(_kind, point_for(index))
	if rocket != null:
		fired.append(rocket)


func _end() -> void:
	if _phase == Phase.OFF:
		return
	_phase = Phase.OFF
	_flash = 0.0
	_set_light(StateLight.State.OFF)
	_set_glow(0.0)


func _set_light(state: int) -> void:
	var light := _state_light()
	if light != null:
		light.set_state(state)


func _set_glow(amount: float) -> void:
	var corvette := actor as MissileCorvette
	if corvette != null and is_instance_valid(corvette):
		corvette.set_tube_glow(amount)
