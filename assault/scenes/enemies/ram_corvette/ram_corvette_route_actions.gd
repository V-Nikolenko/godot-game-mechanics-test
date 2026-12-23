extends RouteDash
## The Ram Corvette's route actions (Phase 15 t12, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.13): `charge(telegraph, speed,
## seconds, lead)`, the shared `RouteDash` with the config's `wind_up_seconds`, `charge_speed` and `charge_max_time`. The lead is the
## brain's LINE_UP rule, `Steering.clamped_lead_time(distance, charge_speed, lead_min, lead_max)`, evaluated at the lock on the
## player's own velocity: this is §20's "the ram predicts horizontal and diagonal movement" (an authored `lead` > 0 overrides the
## rule). Every live plate glows up to 1.0 across the telegraph and stays lit through the flight (the brain's `set_plate_glow()` hook),
## the light is CHARGING, then COMMIT from the lock for the whole charge (as the brain's CHARGE is). The ARMOR contact is armed for life on a route, so it deals `config.collision_damage` during the
## charge as it does the rest of the time (an exposed hull's `exposed_collision_damage` is set by `RamCorvette._expose()`).
## A missing / non-positive param means the config's value. `describe()` is static.

const CHARGE := &"charge"
const CONFIG_PATH := "res://assault/scenes/enemies/ram_corvette/ram_corvette_config.tres"


func describe() -> Dictionary:
	var d := super.describe()
	var cfg := load(CONFIG_PATH) as RamCorvetteConfig
	d[CHARGE] = entry(cfg.wind_up_seconds + cfg.charge_max_time, false, false, true, 0.0, {
		"telegraph": cfg.wind_up_seconds, "speed": cfg.charge_speed, "seconds": cfg.charge_max_time, "lead": 0.0,
	})
	return d


func start(action: StringName, params: Dictionary) -> bool:
	if action != CHARGE:
		return super.start(action, params)
	return super.start(DASH, params)


func _resolve(params: Dictionary) -> Dictionary:
	var cfg := _config()
	return {
		"telegraph": _param(params, "telegraph", cfg.wind_up_seconds if cfg != null else 0.65),
		"speed": _param(params, "speed", cfg.charge_speed if cfg != null else 620.0),
		"seconds": _param(params, "seconds", cfg.charge_max_time if cfg != null else 1.45),
	}


## An authored lead wins; otherwise the brain's rule on the distance at the lock.
func _lead_for(distance: float, params_lead: float) -> float:
	if params_lead > 0.0:
		return params_lead
	var cfg := _config()
	if cfg == null:
		return 0.0
	return Steering.clamped_lead_time(distance, speed, cfg.lead_min, cfg.lead_max)


## A ram stays white until it ends.
func _commit_light_seconds() -> float:
	return INF


func _on_telegraph_tick(progress: float) -> void:
	_glow(progress)


func _on_lock() -> void:
	_glow(1.0)


func _on_end(_completed: bool) -> void:
	_glow(0.0)
	_set_light(StateLight.State.OFF)


func _config() -> RamCorvetteConfig:
	return actor.get(&"config") as RamCorvetteConfig if actor != null else null


func _glow(amount: float) -> void:
	if actor != null and actor.has_method(&"set_plate_glow"):
		actor.call(&"set_plate_glow", amount)


static func _param(params: Dictionary, key: String, fallback: float) -> float:
	var v := float(params.get(key, 0.0))
	return v if v > 0.0 else fallback
