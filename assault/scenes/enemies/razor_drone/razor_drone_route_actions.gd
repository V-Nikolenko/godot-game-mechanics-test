extends RouteDash
## The Razor Drone's route actions (Phase 15 t12, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.13): `dash` (the shared
## `RouteDash` with the config's wind-up, `dash_speed`, `max_dash_seconds` and `dash_prediction_time` as the lead) and `pulse(count 3,
## spread 12 deg)`, a fixed fan of `BulletPool` rounds at the player (`pulse_damage`, `pulse_speed`), released only while the hull is in
## the shake-free view. A dash fires its pulse right after the flight ends (`pulse_count` 0 = none), if in view, like the brain's miss
## pulse; an EMP-cut dash fires none. A missing / non-positive param means the config's value. `describe()` is static.

const PULSE := &"pulse"
const CONFIG_PATH := "res://assault/scenes/enemies/razor_drone/razor_drone_config.tres"
const PULSE_COUNT := 3
const PULSE_SPREAD_DEG := 12.0
## Rounds leave this far ahead of the hull centre along their direction (px).
const MUZZLE := 14.0

var _pulse_count := PULSE_COUNT
var _pulse_spread := PULSE_SPREAD_DEG


func describe() -> Dictionary:
	var d := super.describe()
	var cfg := load(CONFIG_PATH) as RazorDroneConfig
	d[DASH] = entry(cfg.windup_seconds + cfg.max_dash_seconds, false, true, true, 0.0, {
		"telegraph": cfg.windup_seconds, "speed": cfg.dash_speed, "seconds": cfg.max_dash_seconds,
		"lead": cfg.dash_prediction_time, "pulse_count": PULSE_COUNT, "pulse_spread": PULSE_SPREAD_DEG,
	})
	d[PULSE] = entry(0.0, false, true, false, 0.0, {"count": PULSE_COUNT, "spread": PULSE_SPREAD_DEG})
	return d


func start(action: StringName, params: Dictionary) -> bool:
	if action == PULSE:
		_fire_pulse(int(params.get("count", PULSE_COUNT)), float(params.get("spread", PULSE_SPREAD_DEG)))
		return true
	if action == DASH:
		_pulse_count = int(params.get("pulse_count", PULSE_COUNT))
		_pulse_spread = float(params.get("pulse_spread", PULSE_SPREAD_DEG))
		if not params.has("lead"):
			params = params.duplicate()
			var cfg := _config()
			params["lead"] = cfg.dash_prediction_time if cfg != null else 0.0
	return super.start(action, params)


func _resolve(params: Dictionary) -> Dictionary:
	var cfg := _config()
	return {
		"telegraph": _param(params, "telegraph", cfg.windup_seconds if cfg != null else 0.5),
		"speed": _param(params, "speed", cfg.dash_speed if cfg != null else 480.0),
		"seconds": _param(params, "seconds", cfg.max_dash_seconds if cfg != null else 0.9),
	}


func _on_end(completed: bool) -> void:
	_set_light(StateLight.State.ARMED)
	if completed:
		_fire_pulse(_pulse_count, _pulse_spread)


# --- internals --------------------------------------------------------------------------------------------------------------

func _config() -> RazorDroneConfig:
	return actor.get(&"config") as RazorDroneConfig if actor != null else null


## A fixed fan at the player's position now, only while the hull is inside the shake-free view.
func _fire_pulse(count: int, spread_deg: float) -> void:
	var cfg := _config()
	var pool := actor.get_node_or_null("BulletPool") as BulletPool
	if cfg == null or pool == null or count <= 0 or not in_view():
		return
	var to := aim_point() - actor.global_position
	var aim := to.normalized() if to.length_squared() > 1e-6 else Vector2.DOWN
	for d in fan(aim, count, spread_deg):
		pool_fire(pool, actor.global_position + d * MUZZLE, d, cfg.pulse_speed, cfg.pulse_damage)


static func _param(params: Dictionary, key: String, fallback: float) -> float:
	var v := float(params.get(key, 0.0))
	return v if v > 0.0 else fallback
