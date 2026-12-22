extends RouteActions
## The Mine Layer's route actions (Phase 15 t14, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.15). A route layer lays
## mines only on a cue, through the root's one seam `MineLayer.drop_mine()`:
##
## - `lay(variant = &"PROXIMITY", count = 0, interval = 0)`: `count` mines (0 = `config.mines_per_pass`), mine k (0-based)
##   `k * interval` s after the cue (0 = `config.mine_step / config.lay_speed`, the brain's spacing at its laying speed).
##   `variant` is PROXIMITY, CHAIN, PULSE or HOMING (a name or an `EnemyMine.Variant` int); anything else is refused. Each
##   mine leaves the `Dispenser` with its rest point on the dispenser, so it rests where it was dropped (a HOMING mine then
##   creeps as its scene says); `drop_mine()` gives it the Assault life. **Pool fallback:** `drop_mine()` takes a PROXIMITY
##   mine when the variant's own pool is dry (the Pulse and Homing pools hold 5, Chain 6), so a 6-mine `lay(PULSE)` lays 5
##   PULSE and then 1 PROXIMITY, every run the same. One at a time; the dispenser hatch eases open over
##   `config.hatch_seconds` while it runs and closed after, and the `StateLight` is ARMED while it runs, as the brain's LAY.
##
## A mine is released only while the hull is inside the shake-free view; a skipped mine is not retried and does not shift the
## later ones. Measured on the follower's route clock; draws no random numbers; never writes motion. The live-mine cap of the
## brain is not applied (a route's count is the author's). `cancel()` snaps the hatch shut (the follower stops ticking actions
## once the route ends). `describe()` is static: `ordnance_tail` is the worst of the four variants'
## `EnemyMineScenes.tail_of()` at the shipped `assault_mine_life` (INF if that life is 0), and its duration that of the default
## params (a cue overriding `count` / `interval` with longer values should keep its window clear by hand: lint L6 sweeps the
## described duration).

const LAY := &"lay"
const SHIPPED_CONFIG_PATH := "res://assault/scenes/enemies/mine_layer/mine_layer_config.tres"
const DEFAULTS := {"variant": &"PROXIMITY", "count": 0, "interval": 0.0}
## The variants a route may lay (§2.15).
const VARIANTS: Array[EnemyMine.Variant] = [
	EnemyMine.Variant.PROXIMITY, EnemyMine.Variant.CHAIN, EnemyMine.Variant.PULSE, EnemyMine.Variant.HOMING,
]

var _running := false
var _start := 0.0
var _variant: EnemyMine.Variant = EnemyMine.Variant.PROXIMITY
var _count := 0
var _interval := 0.0
var _next := 0
## Every mine this action set released, in order (tests read it).
var dropped: Array[EnemyMine] = []


func describe() -> Dictionary:
	var d := super.describe()
	var cfg := load(SHIPPED_CONFIG_PATH) as MineLayerConfig
	var duration := 0.0
	var tail := INF
	if cfg != null:
		duration = float(cfg.mines_per_pass - 1) * default_interval(cfg)
		tail = 0.0
		for v in VARIANTS:
			tail = maxf(tail, EnemyMineScenes.tail_of(v, cfg.assault_mine_life))
	d[LAY] = entry(duration, false, true, false, tail, DEFAULTS.duplicate())
	return d


## The brain's mine spacing in time: `mine_step` px at `lay_speed`.
static func default_interval(cfg: MineLayerConfig) -> float:
	return cfg.mine_step / maxf(cfg.lay_speed, 1.0)


## `value` as a layable variant (a name or an int), or -1.
static func variant_of(value: Variant) -> int:
	var v := -1
	if value is int:
		v = value
	elif value is String or value is StringName:
		var named: Variant = EnemyMine.Variant.get(String(value).to_upper())
		v = int(named) if named != null else -1
	return v if VARIANTS.has(v) else -1


func start(action: StringName, params: Dictionary) -> bool:
	if action != LAY:
		return super.start(action, params)
	var cfg := _config()
	var v := variant_of(params.get("variant", DEFAULTS["variant"]))
	if _running or cfg == null or v < 0:
		return false
	_variant = v as EnemyMine.Variant
	_count = int(params.get("count", 0))
	if _count <= 0:
		_count = cfg.mines_per_pass
	_interval = float(params.get("interval", 0.0))
	if _interval <= 0.0:
		_interval = default_interval(cfg)
	_start = follower.route_time()
	_next = 0
	_running = true
	_set_light(StateLight.State.ARMED)
	return true


func tick(delta: float) -> void:
	super.tick(delta)
	if _running:
		var t := follower.route_time() - _start
		while _next < _count and float(_next) * _interval - t <= CLOCK_EPSILON:
			_lay_one()
			_next += 1
		if _next >= _count:
			_end()
	_ease_hatch(delta)


func cancel() -> void:
	super.cancel()
	_end()
	var layer := actor as MineLayer
	if layer != null and is_instance_valid(layer):
		layer.set_hatch_open(0.0)


func busy() -> bool:
	return super.busy() or _running


# --- internals --------------------------------------------------------------------------------------------------------------

func _config() -> MineLayerConfig:
	return actor.get(&"config") as MineLayerConfig if actor != null else null


func _lay_one() -> void:
	var layer := actor as MineLayer
	if layer == null or not in_view():
		return
	var mine := layer.drop_mine(_variant, layer.dispenser.global_position)
	if mine != null:
		dropped.append(mine)


## Open while laying, closed otherwise, over `hatch_seconds` (the brain's `_ease_hatch()`).
func _ease_hatch(delta: float) -> void:
	var layer := actor as MineLayer
	var cfg := _config()
	if layer == null or cfg == null:
		return
	var target := 1.0 if _running else 0.0
	if is_equal_approx(layer.hatch_open(), target):
		return
	layer.set_hatch_open(move_toward(layer.hatch_open(), target, delta / maxf(cfg.hatch_seconds, 0.001)))


func _end() -> void:
	if not _running:
		return
	_running = false
	_set_light(StateLight.State.OFF)


func _set_light(state: int) -> void:
	var light := _state_light()
	if light != null:
		light.set_state(state)
