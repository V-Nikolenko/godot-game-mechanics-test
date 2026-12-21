extends RouteDash
## The Swarm Drone's route actions (Phase 15 t12, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.13): `dash(telegraph, speed,
## seconds, lead)`, the shared `RouteDash` with the drone's own numbers (config group *Route dash*, *(judgement)* 0.3 s / 520 px/s /
## 1.6 s / 0.4 s of lead). It locks its direction at the telegraph's end on the player's predicted point and flies it out. A missing /
## non-positive param means the config's value; `describe()` is static and shows the shipped `.tres`.

const CONFIG_PATH := "res://assault/scenes/enemies/swarm_drone/swarm_drone_config.tres"


func describe() -> Dictionary:
	var d := super.describe()
	var cfg := load(CONFIG_PATH) as SwarmDroneConfig
	d[DASH] = entry(cfg.route_dash_telegraph + cfg.route_dash_seconds, false, false, true, 0.0, {
		"telegraph": cfg.route_dash_telegraph, "speed": cfg.route_dash_speed,
		"seconds": cfg.route_dash_seconds, "lead": cfg.route_dash_lead,
	})
	return d


func start(action: StringName, params: Dictionary) -> bool:
	if action == DASH and not params.has("lead"):
		params = params.duplicate()
		var cfg := _config()
		params["lead"] = cfg.route_dash_lead if cfg != null else 0.0
	return super.start(action, params)


func _resolve(params: Dictionary) -> Dictionary:
	var cfg := _config()
	return {
		"telegraph": _param(params, "telegraph", cfg.route_dash_telegraph if cfg != null else 0.3),
		"speed": _param(params, "speed", cfg.route_dash_speed if cfg != null else 520.0),
		"seconds": _param(params, "seconds", cfg.route_dash_seconds if cfg != null else 1.6),
	}


func _config() -> SwarmDroneConfig:
	return actor.get(&"config") as SwarmDroneConfig if actor != null else null


static func _param(params: Dictionary, key: String, fallback: float) -> float:
	var v := float(params.get(key, 0.0))
	return v if v > 0.0 else fallback
