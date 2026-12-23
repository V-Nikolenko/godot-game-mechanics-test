## Integration test for enemy-bullet lifetime (§2.9 of
## docs/plans/cmufklb100001p92xs1ey2fb1/3-plan.md, task t13-projectile-lifetime).
##
## Before this, `enemy_bullet.gd` expired at a hardcoded arena rectangle that only made sense in
## Assault, so an enemy bullet in Open Space (or any future mode) never expired at all.
## `ProjectileLifetime` (global/components/projectile_lifetime.gd) replaces that with world-space
## rules — max_time, max_distance from the origin, and an optional Assault world rect resolved
## through `EnemyWorld.projectile_world_rect()` — while reproducing today's Assault behaviour
## exactly: the legacy rect is x -164..1444, y -444..1164 (`ArenaCamera.projectile_world_rect()`,
## pinned by `tests/unit/test_enemy_world.gd`).
extends GutTest

const ENEMY_BULLET_SCENE: PackedScene = \
		preload("res://assault/scenes/projectiles/enemy_bullet/enemy_bullet.tscn")
const SHIPPED_SNIPER: SniperConfig = preload("res://assault/scenes/enemies/sniper/sniper_config.tres")  # read only
const SNIPER_SCENE: PackedScene = \
		preload("res://assault/scenes/enemies/sniper/sniper.tscn")

func _ceil_to_100(v: float) -> float:
	return ceil(v / 100.0) * 100.0


## The legacy rect's diagonal, read from the real ArenaCamera rather than hardcoded, so this test
## re-derives from the authoritative source instead of a transcribed number (1608 x 1608 px per
## test_enemy_world.gd, diagonal ~2274.06 px).
func _legacy_rect_diagonal() -> float:
	var cam := ArenaCamera.new()
	add_child_autofree(cam)
	var rect := cam.projectile_world_rect()
	return rect.size.length()


# ---------------------------------------------------------------------------------------------
# Derived defaults (F2): read every shipped speed source, recompute, and assert the shipped
# enemy_bullet.tscn / the derived defaults are >= the recomputed numbers (the rail round has its own, shorter caps and joins the per-round sweep below).
# ---------------------------------------------------------------------------------------------

## Every speed the Fighter fires at, by the round it fires: Pulse gets the AI aimed burst and both rail
## fallbacks (250 / 420, below the Pulse scene's 300), Scatter gets the AI forward burst. All are
## `FighterConfig` fields, so nothing here is typed by hand or read by regex.
func _fighter_speeds() -> Dictionary:
	var cfg: FighterConfig = load("res://assault/scenes/enemies/fighter/fighter_config.tres")
	return {
		"aimed": cfg.aimed_speed,
		"forward": cfg.forward_speed,
	}


## Every speed the Sniper fires Rail rounds at: `rail_speed`, the AI shot and the route's `rail_shot` alike (Phase 15 t13 deleted the
## rail fallback). A `SniperConfig` field read from the shipped `.tres`.
func _sniper_speeds() -> Dictionary:
	var cfg: SniperConfig = load("res://assault/scenes/enemies/sniper/sniper_config.tres")
	return {"rail": cfg.rail_speed}


## Every speed the Gatling Interceptor fires Gatling Stream rounds at: the AI stream (`round_speed`) and
## the rail fallback's legacy constant stream (`rail_stream_speed`, 220, below the round's 240 default).
## Both are `GatlingInterceptorConfig` fields read from the shipped `.tres` (t10).
func _gatling_speeds() -> Dictionary:
	var cfg: GatlingInterceptorConfig = \
			load("res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor_config.tres")
	return {"stream": cfg.round_speed}


## The speed of the Razor Drone's one Pulse Round, the AI shot and the route fan alike (Phase 17 t9).
func _razor_pulse_speed() -> float:
	var cfg: RazorDroneConfig = load("res://assault/scenes/enemies/razor_drone/razor_drone_config.tres")
	return cfg.pulse_speed


## The Space Fortress's core ring speed, off its shipped `.tres`.
func _core_ring_speed() -> float:
	var cfg: SpaceFortressConfig = load("res://assault/scenes/enemies/space_fortress/space_fortress_config.tres")
	return cfg.core_ring_speed


## The speed the defense turret's burst-cannon mount fires Pulse rounds at (Phase 8 t6): the mount scene's
## `round_speed` export, read through `TurretMountScenes.export_of` with the script default as the fallback.
func _turret_burst_speed() -> float:
	var fallback: Variant = (load("res://assault/scenes/enemies/defense_turret/mounts/burst_cannon_mount.gd") as Script) \
			.get_property_default_value(&"round_speed")
	return float(TurretMountScenes.export_of(TurretMount.Variant.BURST_CANNON, &"round_speed", fallback))


## The speed the HEAVY_CANNON mount fires Heavy Shells at (Phase 10 t3): its mount scene's `round_speed` export.
func _heavy_cannon_speed() -> float:
	var fallback: Variant = (load("res://assault/scenes/enemies/defense_turret/mounts/burst_cannon_mount.gd") as Script) \
			.get_property_default_value(&"round_speed")
	return float(TurretMountScenes.export_of(TurretMount.Variant.HEAVY_CANNON, &"round_speed", fallback))


## The speed the SPREAD_CANNON mount fires Scatter rounds at (Phase 11 t3): its mount scene's `round_speed` export.
func _spread_cannon_speed() -> float:
	var fallback: Variant = (load("res://assault/scenes/enemies/defense_turret/mounts/burst_cannon_mount.gd") as Script) \
			.get_property_default_value(&"round_speed")
	return float(TurretMountScenes.export_of(TurretMount.Variant.SPREAD_CANNON, &"round_speed", fallback))


## The speed the RAPID_PULSE mount fires Pulse rounds at (Phase 11 t3): its mount scene's `round_speed` export.
func _rapid_pulse_speed() -> float:
	var fallback: Variant = (load("res://assault/scenes/enemies/defense_turret/mounts/burst_cannon_mount.gd") as Script) \
			.get_property_default_value(&"round_speed")
	return float(TurretMountScenes.export_of(TurretMount.Variant.RAPID_PULSE, &"round_speed", fallback))


## Every shipped speed source, as `[name, speed]` pairs, so the slowest one can be named in its pin. Add a new, slower
## bullet source here and the defaults must be re-derived (`3-plan.md` §2.9).
func _named_speed_sources() -> Array:
	var out: Array = []

	# Pattern resource defaults.
	out.append(["RadialAttackPattern default", RadialAttackPattern.new().bullet_speed])
	out.append(["GatlingAttackPattern default", GatlingAttackPattern.new().bullet_speed])
	out.append(["AimedAttackPattern default", AimedAttackPattern.new().bullet_speed])

	# The Gatling Interceptor's shipped tuning: the AI stream and the rail fallback, config fields.
	var gs := _gatling_speeds()
	for k: String in gs:
		out.append(["gatling " + k, gs[k] as float])

	# EnemyBullet's own default `speed`.
	var default_bullet: EnemyBullet = ENEMY_BULLET_SCENE.instantiate()
	out.append(["enemy_bullet.tscn speed", default_bullet.speed])
	default_bullet.free()

	# The Fighter's shipped tuning: AI rounds and the rail fallback's speeds, all config fields.
	var fs := _fighter_speeds()
	for k: String in fs:
		out.append(["fighter " + k, fs[k] as float])

	# Racer weapon states (fired through RacerWeapon, which spawns EnemyBullet).
	var fang := FangHuntState.new()
	out.append(["FangHuntState", fang.bullet_speed])
	fang.free()
	var bg := BgReclaimState.new()
	out.append(["BgReclaimState", bg.bullet_speed])
	bg.free()
	var isac := IsacSprayState.new()
	out.append(["IsacSprayState", isac.bullet_speed])
	isac.free()

	# The Sniper's rail shots, by far the fastest, but enumerated for completeness (config fields).
	var ss := _sniper_speeds()
	for k: String in ss:
		out.append(["sniper " + k, ss[k] as float])

	# The defense turret's burst cannon (Phase 8): a mount scene export, read without instantiating it.
	out.append(["burst cannon mount", _turret_burst_speed()])
	# The heavy cannon mount (Phase 10 t3) fires the Heavy Shell.
	out.append(["heavy cannon mount", _heavy_cannon_speed()])
	# The spread cannon (Scatter) and rapid pulse (Pulse) mounts (Phase 11 t3).
	out.append(["spread cannon mount", _spread_cannon_speed()])
	out.append(["rapid pulse mount", _rapid_pulse_speed()])
	# The Space Fortress's core bullet ring (Phase 11 t16): a config field on the shipped .tres.
	out.append(["fortress core_ring_speed", _core_ring_speed()])
	# The Razor Drone's Pulse Round (Phase 17 t9).
	out.append(["razor pulse_speed", _razor_pulse_speed()])

	return out


## The same sources as one flat array of speeds.
func _every_shipped_enemy_bullet_speed() -> Array[float]:
	var speeds: Array[float] = []
	for pair: Array in _named_speed_sources():
		speeds.append(pair[1] as float)
	return speeds


## The `[name, speed]` pair with the lowest speed.
func _slowest_source() -> Array:
	var slowest: Array = []
	for pair: Array in _named_speed_sources():
		if slowest.is_empty() or (pair[1] as float) < (slowest[1] as float):
			slowest = pair
	return slowest


## Sanity check on the source list itself (re-derived in Phase 11 t11, when the retired space station's 150 px/s gunnery fallback and
## its config speeds left the list): the slowest shipped source is the Space Fortress's core bullet ring, 210 px/s. A future source
## slower than it must turn this test red, not drift the derived defaults silently; 150 px/s stays the floor the shipped 18 s was
## derived against.
func test_the_slowest_shipped_speed_source_is_the_fortress_core_ring_at_210() -> void:
	var slowest := _slowest_source()
	assert_eq(slowest.size(), 2, "at least one source")
	assert_eq(slowest[0], "fortress core_ring_speed",
			"the slowest shipped source is the Space Fortress's core bullet ring (got %s)" % [slowest])
	assert_almost_eq(slowest[1] as float, 210.0, 0.001,
			"the slowest shipped source is space_fortress_config.tres core_ring_speed, 210 px/s")
	assert_gte(_every_shipped_enemy_bullet_speed().min() as float, 150.0,
			"no source is slower than the 150 px/s the shipped enemy_bullet.tscn 18 s was derived for")


func test_enemy_bullet_defaults_are_derived_from_every_shipped_speed_source() -> void:
	var speeds := _every_shipped_enemy_bullet_speed()
	var min_speed: float = speeds.min() as float

	var diag := _legacy_rect_diagonal()
	var expected_max_time: float = ceil(diag / min_speed) + 2.0
	var expected_max_distance: float = _ceil_to_100(diag + 64.0)

	## Re-derived in Phase 11 t11: ceil(2274.06 / 210) + 2 = 13 s (it was 18 s against the station's 150 px/s fallback). The
	## shipped 18 s / 2400 px stay, so they now have 5 s of headroom.
	assert_almost_eq(expected_max_time, 13.0, 0.001, "sanity: ceil(2274.06 / 210) + 2 = 13 s")
	assert_almost_eq(expected_max_distance, 2400.0, 0.001, "sanity: ceil_to_100(2274.06 + 64) = 2400 px")

	for scene: PackedScene in [ENEMY_BULLET_SCENE]:
		var bullet: EnemyBullet = scene.instantiate()
		var lifetime := bullet.get_node("ProjectileLifetime") as ProjectileLifetime
		assert_not_null(lifetime, "%s must carry a ProjectileLifetime child" % scene.resource_path)
		assert_almost_eq(lifetime.max_time, 18.0, 0.001, "%s ships max_time 18 s" % scene.resource_path)
		assert_almost_eq(lifetime.max_distance, 2400.0, 0.001, "%s ships max_distance 2400 px" % scene.resource_path)
		assert_gte(lifetime.max_time, expected_max_time,
				"%s's max_time must not be able to trip inside the legacy rect" % scene.resource_path)
		assert_gte(lifetime.max_distance, expected_max_distance,
				"%s's max_distance must not be able to trip inside the legacy rect" % scene.resource_path)
		bullet.free()


# ---------------------------------------------------------------------------------------------
# Per-round sweep (t2, 3-plan.md §2.2, review B5): max_distance / min_fired_speed <= max_time,
# plus a range floor (>= 1280px, except the Scatter Round, whose short range IS the design).
# A round with no shooter yet is checked at its own scene default speed; the Heavy Shell's shooter is the Phase 10 heavy cannon mount.
# t8a gave the Fighter's rounds real config-field speeds, rail fallbacks included, and t10 the Gatling
# Interceptor's Gatling Stream; this sweep reads them, so no speed in it is hand-typed or regex-read.
# ---------------------------------------------------------------------------------------------

const _ROUNDS_RANGE_FLOOR_PX: float = 1280.0


## True when a round fired at its slowest speed reaches max_distance before max_time runs out -
## distance ends the bullet first, exactly like the legacy scene today.
func _round_clears_its_lifetime(max_distance: float, min_fired_speed: float, max_time: float) -> bool:
	return max_distance / min_fired_speed <= max_time


func test_every_round_clears_its_own_lifetime_at_its_slowest_fired_speed() -> void:
	var fs := _fighter_speeds()
	var gs := _gatling_speeds()
	var ss := _sniper_speeds()
	var entries: Array[Dictionary] = [
		{"scene": EnemyRounds.PULSE, "floor": _ROUNDS_RANGE_FLOOR_PX,
			"speeds": [fs["aimed"], _turret_burst_speed(), _rapid_pulse_speed(), _razor_pulse_speed()]},
		{"scene": EnemyRounds.RING, "floor": _ROUNDS_RANGE_FLOOR_PX, "speeds": [_core_ring_speed()]},
		{"scene": EnemyRounds.GATLING_STREAM, "floor": _ROUNDS_RANGE_FLOOR_PX,
			"speeds": [gs["stream"]]},
		{"scene": EnemyRounds.RAIL, "floor": _ROUNDS_RANGE_FLOOR_PX,
			"speeds": [ss["rail"]]},
		{"scene": EnemyRounds.HEAVY_SHELL, "floor": _ROUNDS_RANGE_FLOOR_PX, "speeds": [_heavy_cannon_speed()]},
		{"scene": EnemyRounds.SCATTER, "floor": 0.0, "speeds": [fs["forward"], _spread_cannon_speed()]},
	]
	for entry: Dictionary in entries:
		var scene: PackedScene = entry["scene"]
		var bullet: EnemyBullet = scene.instantiate()
		add_child_autofree(bullet)
		var lifetime := bullet.get_node("ProjectileLifetime") as ProjectileLifetime
		# The slowest speed any shooter fires this round at; a round nobody fires yet (Heavy Shell) is
		# checked at its own scene default.
		var min_fired_speed: float = bullet.speed
		if entry.has("speeds"):
			min_fired_speed = (entry["speeds"] as Array).min() as float

		assert_true(_round_clears_its_lifetime(lifetime.max_distance, min_fired_speed, lifetime.max_time),
				"%s must not run out of max_time before max_distance at its slowest fired speed"
				% scene.resource_path)
		assert_gte(lifetime.max_distance, entry["floor"] as float, scene.resource_path)


func test_a_synthetic_100px_per_s_round_fails_the_sweep() -> void:
	# The shared legacy budget (18s / 2400px, this file's own derived defaults above) at a
	# hypothetical 100px/s: 2400 / 100 = 24 > 18 - this round would time out short of its range.
	assert_false(_round_clears_its_lifetime(2400.0, 100.0, 18.0),
			"a round this slow would time out before it reaches its own max_distance")


## The Hacker Frigate's control dart (Phase 9 t9, plan §2.11): a `HijackPulse` is no `EnemyBullet` (no collision areas, it claims by
## distance) and has one speed, its scene's, so it is its own row: 1400 / 900 = 1.56 s <= 1.6 s. Boundary: the same caps at 870 px/s fail
## (1.609 s).
func test_the_hijack_pulse_dart_clears_its_lifetime() -> void:
	var dart := (load("res://assault/scenes/projectiles/hijack_pulse/hijack_pulse.tscn") as PackedScene).instantiate() as HijackPulse
	add_child_autofree(dart)
	var lifetime := dart.get_node("ProjectileLifetime") as ProjectileLifetime
	assert_true(_round_clears_its_lifetime(lifetime.max_distance, dart.speed, lifetime.max_time),
			"the dart reaches its %.0f px cap (%.3f s at %.0f px/s) inside max_time %.1f s" % [lifetime.max_distance,
			lifetime.max_distance / dart.speed, dart.speed, lifetime.max_time])
	assert_false(_round_clears_its_lifetime(lifetime.max_distance, 870.0, lifetime.max_time),
			"boundary: the same caps at 870 px/s would time out first (1.609 s)")


# ---------------------------------------------------------------------------------------------
# Enemy ordnance (3-plan.md of cmufs7ele0015nm2xvag3vrwc §2.3, task t6): a separate family with its
# own explicit caps, so it gets per-KIND rows instead of joining the round sweep above. Its speeds
# (120 and 90 px/s) must never enter `_every_shipped_enemy_bullet_speed()`: they would trip the
# slowest-source pin (210 px/s) and shift the derived 13 s / 2400 px round defaults.
#
# Speeds and times are read from the shipped `BomberConfig` ordnance fields (bomber_config.tres).
# ---------------------------------------------------------------------------------------------

const _SHIPPED_BOMBER: BomberConfig = preload("res://assault/scenes/enemies/bomber/bomber_config.tres")  # read only


func _ordnance_lifetime(kind: EnemyOrdnance.Kind) -> ProjectileLifetime:
	var o: EnemyOrdnance = EnemyOrdnanceScenes.scene_for(kind).instantiate()
	add_child_autofree(o)
	return o.get_node("ProjectileLifetime") as ProjectileLifetime


## Constant-speed kind: its distance cap is reached before its time cap.
func _constant_speed_kind_clears(max_distance: float, slowest_speed: float, max_time: float) -> bool:
	return max_distance / slowest_speed <= max_time


## Two-speed kind (steers at the launch speed for a window, then runs at the final speed): the
## constant-speed formula does not model it.
func _two_speed_kind_clears(window: float, launch_speed: float, final_speed: float,
		max_distance: float, max_time: float) -> bool:
	return window + (max_distance - launch_speed * window) / final_speed <= max_time


func test_the_gravity_bomb_clears_its_lifetime_at_its_slowest_fired_speed() -> void:
	var cfg: BomberConfig = _SHIPPED_BOMBER
	var lt := _ordnance_lifetime(EnemyOrdnance.Kind.GRAVITY_BOMB)
	# The brain fires at `gravity_bomb_speed`; a route `gravity_bomb` cue (Phase 15 t14) at any speed it is given, raised to
	# the action's floor, so the slowest a route can fire it is that floor.
	var route_floor: float = load("res://assault/scenes/enemies/bomber/bomber_route_actions.gd").min_gravity_bomb_speed()
	assert_gt(route_floor, 0.0, "sanity: the route action has a floor")
	assert_true(_constant_speed_kind_clears(lt.max_distance,
			minf(cfg.gravity_bomb_speed, route_floor), lt.max_time),
			"gravity bomb: max_distance / slowest speed must fit max_time (1800 / 112.5 = 16 <= 16)")


func test_the_pursuit_bomb_clears_its_lifetime_through_both_of_its_speeds() -> void:
	var cfg: BomberConfig = _SHIPPED_BOMBER
	var lt := _ordnance_lifetime(EnemyOrdnance.Kind.PURSUIT_BOMB)
	assert_true(_two_speed_kind_clears(cfg.pursuit_steer_window, cfg.pursuit_launch_speed,
			cfg.pursuit_final_speed, lt.max_distance, lt.max_time),
			"pursuit bomb: steer window + the rest at the final speed must fit max_time (7.46 <= 10)")


## The energy torpedo (Phase 12 t4, plan §2.4) is a second PURSUIT_BOMB scene, so `_ordnance_lifetime(kind)` cannot key it: it is instantiated directly and
## read through the same two-speed helper. Launch speed comes from the tube scene, the steer window / final speed / caps from the torpedo scene.
func test_the_energy_torpedo_clears_its_lifetime_through_both_of_its_speeds() -> void:
	var o: EnemyOrdnance = EnemyOrdnanceScenes.ENERGY_TORPEDO.instantiate()
	add_child_autofree(o)
	var lt := o.get_node("ProjectileLifetime") as ProjectileLifetime
	var tube := TurretMountScenes.TORPEDO_TUBE.instantiate() as TorpedoTubeMount
	autofree(tube)
	var ideal := o.steer_window + (lt.max_distance - tube.launch_speed * o.steer_window) / o.final_speed
	# The ramp from the launch speed to the final speed at `accel` covers its distance slower than cruise, costing a little extra time.
	var ramp := (o.final_speed - tube.launch_speed) / o.accel
	var ramped := ideal + ramp * 0.5 * (o.final_speed - tube.launch_speed) / o.final_speed
	assert_true(_two_speed_kind_clears(o.steer_window, tube.launch_speed, o.final_speed, lt.max_distance, lt.max_time),
			"energy torpedo: steer window + the rest at the final speed must fit max_time (%.2f, %.2f with the ramp <= %.1f)" % [ideal, ramped, lt.max_time])
	assert_lte(ramped, lt.max_time, "the acceleration ramp still fits")
	assert_almost_eq(ideal, 9.0, 0.001, "3.0 + (2400 - 160 * 3.0) / 320")


func test_the_mine_is_time_bound_only() -> void:
	var cfg: BomberConfig = _SHIPPED_BOMBER
	var lt := _ordnance_lifetime(EnemyOrdnance.Kind.MINE)
	assert_eq(lt.max_distance, 0.0, "a stationary mine has no distance cap")
	assert_lt(cfg.mine_life, lt.max_time, "the mine fizzles before its backstop")


## The mine family (docs/plans/cmug23omu000lm52wu7rak0q5/3-plan.md §2.1): one time-only row per built variant scene,
## read from the scene through `EnemyMineScenes.export_of`. Every scene authors a backstop (`max_time` > 0) that a
## dropped mine's own `mine_life` fits inside; only placed mode (never a scene) makes the backstop inert.
func test_every_mine_scene_is_time_bound_only() -> void:
	var built := 0
	for v: int in EnemyMine.Variant.values():
		if EnemyMineScenes.scene_for(v) == null:
			continue
		built += 1
		var label := String(EnemyMine.Variant.keys()[v])
		var max_time := float(EnemyMineScenes.export_of(v, &"max_time", 0.0, ^"ProjectileLifetime"))
		var max_distance := float(EnemyMineScenes.export_of(v, &"max_distance", 0.0, ^"ProjectileLifetime"))
		var mine_life := float(EnemyMineScenes.export_of(v, &"mine_life", 8.0))
		assert_eq(max_distance, 0.0, label + ": a mine has no distance cap")
		assert_gt(max_time, 0.0, label + ": the scene authors a backstop")
		assert_gte(max_time, mine_life, label + ": its own life fits inside the backstop")
	assert_gt(built, 0, "at least PROXIMITY is built")


func test_no_mine_speed_is_in_the_round_speed_list() -> void:
	var speeds := _every_shipped_enemy_bullet_speed()
	assert_false(speeds.has(_SHIPPED_BOMBER.mine_eject_speed), "the Bomber's mine eject speed is ordnance, not a round")
	for v: int in EnemyMine.Variant.values():
		if EnemyMineScenes.scene_for(v) == null:
			continue
		for prop: StringName in [&"drift_speed", &"home_speed"]:
			var s: Variant = EnemyMineScenes.export_of(v, prop, null)
			if s != null:
				assert_false(speeds.has(float(s)), "%s %s is a mine's, not a round's" % [EnemyMine.Variant.keys()[v], prop])


func test_a_synthetic_100px_per_s_gravity_bomb_fails_its_row() -> void:
	var lt := _ordnance_lifetime(EnemyOrdnance.Kind.GRAVITY_BOMB)
	assert_false(_constant_speed_kind_clears(lt.max_distance, 100.0, lt.max_time),
			"1800 / 100 = 18 s > the 16 s backstop: the row can reject")


func test_no_ordnance_speed_is_in_the_round_speed_list() -> void:
	var cfg: BomberConfig = _SHIPPED_BOMBER
	var speeds := _every_shipped_enemy_bullet_speed()
	for s: float in [cfg.gravity_bomb_speed, cfg.pursuit_launch_speed]:
		assert_false(speeds.has(s),
				"%s px/s is ordnance, which has its own rows - it must not shift the round defaults" % s)


# ---------------------------------------------------------------------------------------------
# Enemy rockets (docs/plans/cmufs7elw001pnm2xr3b6fteb/3-plan.md §2.6, t5): the straight-line time to
# cover `max_distance` with zero inheritance (the slowest case) - `boost_seconds` at `launch_speed`,
# then accelerating at `accel` to `cruise_speed`, then the rest at `cruise_speed` - must fit `max_time`,
# so the distance cap, not the clock, ends a straight rocket. Every number is the rocket scene's export.
# ---------------------------------------------------------------------------------------------

func _rocket(kind: EnemyRocket.Kind) -> EnemyRocket:
	var r: EnemyRocket = EnemyRocketScenes.scene_for(kind).instantiate()
	add_child_autofree(r)
	return r


## Seconds a straight rocket takes to cover `distance` from a standing launch.
func _rocket_straight_time(launch: float, cruise: float, boost: float, accel: float, distance: float) -> float:
	var boost_d := launch * boost
	if boost_d >= distance:
		return distance / launch
	var ramp_t := absf(cruise - launch) / accel if accel > 0.0 else 0.0
	var ramp_d := (launch + cruise) * 0.5 * ramp_t
	if boost_d + ramp_d >= distance:
		# Solve launch*t + 0.5*a*t^2 = rest for the ramp time actually used.
		var rest := distance - boost_d
		var t := (-launch + sqrt(launch * launch + 2.0 * accel * rest)) / accel
		return boost + t
	return boost + ramp_t + (distance - boost_d - ramp_d) / cruise


func _rocket_clears(r: EnemyRocket) -> bool:
	return _rocket_straight_time(r.launch_speed, r.cruise_speed, r.boost_seconds, r.accel, r.max_distance) \
			<= r.max_time


func test_the_dumb_rocket_clears_its_lifetime_through_boost_ramp_and_cruise() -> void:
	var r := _rocket(EnemyRocket.Kind.DUMB)
	var t := _rocket_straight_time(r.launch_speed, r.cruise_speed, r.boost_seconds, r.accel, r.max_distance)
	assert_almost_eq(t, 3.80, 0.01, "DUMB: 0.25 + 0.42 + 3.13 s to cover 1800 px")
	assert_true(_rocket_clears(r), "DUMB: %.2f s must fit max_time %.1f" % [t, r.max_time])
	var lt := r.get_node("ProjectileLifetime") as ProjectileLifetime
	assert_eq(lt.max_time, r.max_time, "the lifetime child carries the rocket's own max_time")
	assert_eq(lt.max_distance, r.max_distance, "the lifetime child carries the rocket's own max_distance")


func test_the_pursuit_rocket_clears_its_lifetime_through_boost_ramp_and_cruise() -> void:
	var r := _rocket(EnemyRocket.Kind.PURSUIT)
	var t := _rocket_straight_time(r.launch_speed, r.cruise_speed, r.boost_seconds, r.accel, r.max_distance)
	assert_almost_eq(t, 5.90, 0.01, "PURSUIT: 0.35 + 0.53 + 5.02 s to cover 2400 px")
	assert_true(_rocket_clears(r), "PURSUIT: %.2f s must fit max_time %.1f" % [t, r.max_time])
	var lt := r.get_node("ProjectileLifetime") as ProjectileLifetime
	assert_eq(lt.max_time, r.max_time)
	assert_eq(lt.max_distance, r.max_distance)


func test_the_cluster_submunition_and_warhead_clear_their_lifetimes_through_boost_ramp_and_cruise() -> void:
	for row: Array in [
			[EnemyRocket.Kind.CLUSTER, 3.55, "CLUSTER: 0.35 + 0.43 + 2.77 s to cover 1200 px"],
			[EnemyRocket.Kind.SUBMUNITION, 1.15, "SUBMUNITION: 600 px at 520 px/s, no boost, no ramp"],
			[EnemyRocket.Kind.WARHEAD, 5.76, "WARHEAD: 0.35 + 0.47 + 4.94 s to cover 1300 px"]]:
		var r := _rocket(row[0])
		var t := _rocket_straight_time(r.launch_speed, r.cruise_speed, r.boost_seconds, r.accel, r.max_distance)
		assert_almost_eq(t, float(row[1]), 0.02, str(row[2]))
		assert_true(_rocket_clears(r), "%s: %.2f s must fit max_time %.1f" % [row[2], t, r.max_time])
		var lt := r.get_node("ProjectileLifetime") as ProjectileLifetime
		assert_eq(lt.max_time, r.max_time, "the lifetime child carries the rocket's own max_time")
		assert_eq(lt.max_distance, r.max_distance, "the lifetime child carries the rocket's own max_distance")


func test_a_slow_cruising_rocket_fails_its_row() -> void:
	var r := _rocket(EnemyRocket.Kind.PURSUIT)
	r.cruise_speed = 380.0
	assert_false(_rocket_clears(r), "2400 px at a 380 px/s cruise takes ~6.7 s > 6.0 s: the row can reject")

	# A submunition that flew 20 px/s slower would outlive its 1.2 s.
	var sub := _rocket(EnemyRocket.Kind.SUBMUNITION)
	sub.launch_speed = 480.0
	sub.cruise_speed = 480.0
	assert_false(_rocket_clears(sub), "600 px at 480 px/s takes 1.25 s > 1.2 s: the submunition row can reject")


func test_no_rocket_speed_is_in_the_round_speed_list() -> void:
	var speeds := _every_shipped_enemy_bullet_speed()
	for kind: EnemyRocket.Kind in [EnemyRocket.Kind.DUMB, EnemyRocket.Kind.PURSUIT, EnemyRocket.Kind.CLUSTER,
			EnemyRocket.Kind.SUBMUNITION, EnemyRocket.Kind.WARHEAD]:
		var r := _rocket(kind)
		# The Delayed Warhead cruises at 240 px/s, which a round also fires at: a value match proves nothing about
		# the list, so its cruise is exempt and the launch speed (100) still has to stay out.
		var checked: Array[float] = [r.launch_speed]
		if kind != EnemyRocket.Kind.WARHEAD:
			checked.append(r.cruise_speed)
		for s: float in checked:
			assert_false(speeds.has(s), "%s px/s is a rocket speed; rockets have their own rows" % s)


# ---------------------------------------------------------------------------------------------
# Boundary: x = 1444 lives, x = 1444.1 expires, with the Assault provider. No provider: both live.
# ---------------------------------------------------------------------------------------------

func test_boundary_x_1444_lives_and_1444_1_expires_with_the_assault_provider() -> void:
	var cam := ArenaCamera.new()
	add_child_autofree(cam)

	var bullet: EnemyBullet = ENEMY_BULLET_SCENE.instantiate()
	add_child_autofree(bullet)
	var lifetime := bullet.get_node("ProjectileLifetime") as ProjectileLifetime
	bullet.global_position = Vector2(1444.0, 300.0)
	lifetime.reset()  # arms with the provider's rect

	watch_signals(bullet)
	lifetime._physics_process(0.0)
	assert_signal_emit_count(bullet, "expired", 0, "x = 1444 is the rect's own right edge — lives")

	bullet.global_position = Vector2(1444.1, 300.0)
	lifetime._physics_process(0.0)
	assert_signal_emit_count(bullet, "expired", 1, "x = 1444.1 is past the right edge — expires")


func test_boundary_position_lives_with_no_provider_in_the_tree() -> void:
	var bullet: EnemyBullet = ENEMY_BULLET_SCENE.instantiate()
	add_child_autofree(bullet)
	var lifetime := bullet.get_node("ProjectileLifetime") as ProjectileLifetime
	bullet.global_position = Vector2(1444.1, 300.0)
	lifetime.reset()

	watch_signals(bullet)
	lifetime._physics_process(0.0)
	assert_signal_emit_count(bullet, "expired", 0,
			"with no Assault provider, the rect rule is a no-op — only time/distance apply")


# ---------------------------------------------------------------------------------------------
# A pooled bullet is recycled, never freed.
# ---------------------------------------------------------------------------------------------

## Deliberately drives the recycle through the real `expired -> _recycle` wiring
## (`bullet_pool.gd:56`), the same wiring `test_player_bullet_lifetime.gd`'s pooled-bullet test
## guards for the player's own bullet — checked by reuse through `acquire()`, never by `_idle.size()`
## (see that file's header for why a size check reads healthy on a broken build).
func test_a_pooled_bullet_is_recycled_never_freed_when_its_lifetime_expires() -> void:
	var container := Node2D.new()
	add_child_autofree(container)
	var ship := Node2D.new()
	container.add_child(ship)
	var pool := BulletPool.new()
	pool.name = "BulletPool"
	pool.bullet_scene = ENEMY_BULLET_SCENE
	pool.pool_size = 2
	ship.add_child(pool)

	var bullet := pool.acquire(Vector2(100.0, 100.0)) as EnemyBullet
	assert_not_null(bullet, "the pool should hand out a bullet")
	var lifetime := bullet.get_node("ProjectileLifetime") as ProjectileLifetime
	watch_signals(bullet)

	lifetime.expire_now()
	assert_signal_emit_count(bullet, "expired", 1, "expired must fire exactly once per life")
	await get_tree().process_frame  # _recycle() is call_deferred

	assert_true(is_instance_valid(bullet),
			"a pooled bullet's lifetime rule must recycle it, never free it")
	assert_false(bullet.is_queued_for_deletion())

	var reacquired := pool.acquire(Vector2(140.0, 100.0)) as EnemyBullet
	assert_same(reacquired, bullet,
			"the pool must hand the SAME recycled instance back out — a freed bullet would come "
			+ "back as a brand-new object, which acquire() would still return, hiding the bug")


# ---------------------------------------------------------------------------------------------
# The Sniper's pooled rail round, taken from the sniper's real `RailPool`.
# ---------------------------------------------------------------------------------------------

## The rail round is pooled, so its single owner is the sniper's `RailPool`: it must be positioned at the
## muzzle and armed by `reset()` (the pool calls it in `acquire()`), see the legacy rect, expire on crossing
## it, and be RECYCLED - never freed - well under its 4 s `max_time`. This replaces the unpooled
## `enemy_sniper_bullet.tscn` case (`Sniper._phase_fire()` is gone with the scene).
func test_the_pooled_rail_round_expires_and_is_recycled_after_crossing_the_legacy_rect() -> void:
	var cam := ArenaCamera.new()
	add_child_autofree(cam)

	var container := Node2D.new()
	add_child_autofree(container)
	var sniper: Sniper = SNIPER_SCENE.instantiate()
	container.add_child(sniper)

	# The muzzle sits at local (0, -20); rotation = PI/2 puts it 20 px to the right of the ship, and the
	# round flies right - inside the legacy rect (right edge x = 1444) it crosses in a couple of physics
	# frames at the rail speed.
	sniper.global_position = Vector2(1400.0, 300.0)
	sniper.rotation = PI / 2.0
	var muzzle := sniper.get_node("Muzzle") as Marker2D
	var pool := sniper.get_node("RailPool") as BulletPool

	var bullet := pool.acquire(muzzle.global_position) as EnemyBullet
	assert_not_null(bullet, "a real rail round must come from the pool")
	bullet.set_direction(Vector2.RIGHT)
	bullet.speed = SHIPPED_SNIPER.rail_speed

	var left := false
	for _i in 30:  # 30 physics frames at 60 fps = 0.5 s, far short of the 4 s max_time
		await get_tree().physics_frame
		if bullet.get_parent() == pool:
			left = true
			break
	assert_true(left,
			"the rail round must be recycled into its pool on crossing the legacy rect, well under its 4 s "
			+ "max_time - a build that only arms on reset() would keep it flying instead")
	assert_true(is_instance_valid(bullet) and not bullet.is_queued_for_deletion(),
			"and recycled, never freed")


# ---------------------------------------------------------------------------------------------
# Race regression: race_level_1.tscn's Camera2D already carries the ArenaCamera script, so an
# enemy bullet fired in a race scene gets the legacy rect with NO race-specific wiring.
# ---------------------------------------------------------------------------------------------

func test_race_level_1_camera_is_already_an_arena_camera_provider() -> void:
	var race_scene: PackedScene = load("res://assault/scenes/levels/race/race_level_1.tscn")
	var state := race_scene.get_state()
	var cam_script: Script = null
	for i in state.get_node_count():
		if state.get_node_name(i) == "Camera2D":
			for p in state.get_node_property_count(i):
				if state.get_node_property_name(i, p) == "script":
					cam_script = state.get_node_property_value(i, p)
	assert_not_null(cam_script, "race_level_1.tscn's Camera2D must carry a script")
	assert_eq(cam_script.resource_path, "res://assault/scenes/systems/arena_camera.gd",
			"the race gets the legacy rect through ArenaCamera with no race-specific wiring")


func test_a_race_bullet_still_expires_at_the_legacy_rect() -> void:
	# Reproduces race_level_1.tscn's own wiring: a bare Camera2D running arena_camera.gd, sibling
	# of a "Level1Background" node (ArenaCamera._ready() only skips its background-anchoring setup
	# without it — the group join itself is unconditional).
	var level := Node2D.new()
	add_child_autofree(level)
	var cam := Camera2D.new()
	cam.set_script(load("res://assault/scenes/systems/arena_camera.gd"))
	level.add_child(cam)

	var bullet: EnemyBullet = ENEMY_BULLET_SCENE.instantiate()
	level.add_child(bullet)
	var lifetime := bullet.get_node("ProjectileLifetime") as ProjectileLifetime
	bullet.global_position = Vector2(1444.1, 300.0)
	lifetime.reset()

	watch_signals(bullet)
	lifetime._physics_process(0.0)
	assert_signal_emit_count(bullet, "expired", 1,
			"a race bullet outside the legacy rect must still expire")
