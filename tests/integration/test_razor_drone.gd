## The Razor Drone's behaviour spec (docs/plans/cmufs7ek60001nm2x6d0bt2et/3-plan.md §2.8.2, §4 row t10;
## task plan docs/plans/cmuj4y8rr007gp52xxs8dec5s/3-plan.md, rev 2 + amendments A1-A5).
##
## These are INTENT tests: they replace the Phase 1 port's 1:1 pins (DECISIONS, Phase 2: "Drone Interceptor
## 1:1 pins are retired"). The mover now has acceleration, braking and a turn cap, and the corridor is
## on (`constraint_mode = AUTO`), so every old "instant velocity" number was re-derived, not copied.
##
## Harness rules (same as test_swarm_drone.gd):
## - Dual-mode cases take a string label from `use_parameters`, and build the harness inside the body
##   (the default-argument leak trap in test_enemy_dual_mode.gd).
## - Drones are hand-ticked with `_tick()`, which calls `_physics_process` and then re-integrates the
##   position exactly (`move_and_slide()` reads its own delta when driven by hand). Hand ticks have no
##   physics step, so every dash MISSES unless a case emits the contact itself, or uses the one
##   real-physics world.
## - Every case seeds `rng_seed` or uses `force_next_choice()`, so no branch depends on a seed's luck.
## - The shipped config is read from the preloaded `.tres` and never written; a case that needs other
##   values writes the drone's PRIVATE copy (`drone.config`) before it enters the tree.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const Fixture := preload("res://tests/helpers/contact_fixture.gd")
const SCENE: PackedScene = preload("res://assault/scenes/enemies/razor_drone/razor_drone.tscn")
## Shared, read-only: never written (docs/standards/gdscript.md, section 6).
const CONFIG: RazorDroneConfig = preload("res://assault/scenes/enemies/razor_drone/razor_drone_config.tres")

const DT := 1.0 / 60.0
const SEED := 4242
const SEEDS := [1, 2, 3, 4, 5, 42, 100]
const MID := Vector2(640.0, 360.0)
## `player_fighter.tscn`'s hurtbox radius (5 × 2.7), for the feint's clearance (task review B3).
const PLAYER_HURTBOX_RADIUS := 13.5

const SCALED_CLOCK := preload("res://tests/helpers/scaled_clock.gd")  # tests/README.md -> Gate time rule 1
const P := RazorDroneBrain.Phase
const L := StateLight.State

var _clock: SCALED_CLOCK = null


func after_each() -> void:
	if _clock != null:
		_clock.restore()


func _harness(mode: String) -> RefCounted:
	var h: RefCounted = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	h.player.global_position = MID
	return h


func _spawn(h: RefCounted, pos: Vector2, configure: Callable = Callable(), rng_seed: int = SEED) -> RazorDrone:
	var drone := SCENE.instantiate() as RazorDrone
	drone.global_position = pos
	var brain := drone.get_node("Brain") as RazorDroneBrain
	brain.rng_seed = rng_seed
	brain.start_engaged = true  # pre-t11: every case here predates the hub idle (§ t11 below)
	if configure.is_valid():
		configure.call(drone.config)
	h.root.add_child(drone)
	drone.set_physics_process(false)
	return drone


## A drone already on the orbit ring (it enters ORBIT on its first tick).
func _orbiter(h: RefCounted, rng_seed: int = SEED, bearing: float = 0.0) -> RazorDrone:
	# 1 px inside the ring, so float round-off never leaves it in ENTER.
	return _spawn(h, MID + Vector2.RIGHT.rotated(bearing) * (CONFIG.orbit_radius - 1.0), Callable(), rng_seed)


func _brain(drone: RazorDrone) -> RazorDroneBrain:
	return drone.get_node("Brain") as RazorDroneBrain


func _light(drone: RazorDrone) -> StateLight:
	return drone.get_node("StateLight") as StateLight


func _pool(drone: RazorDrone) -> BulletPool:
	return drone.get_node("BulletPool") as BulletPool


func _tick(drone: BaseEnemy) -> void:
	var before := drone.global_position
	drone._physics_process(DT)
	drone.global_position = before + drone.velocity * DT


func _phase_log(drone: RazorDrone) -> Array[int]:
	var log: Array[int] = []
	_brain(drone).phase_changed.connect(func(p: int) -> void: log.append(p))
	return log


## Ticks until `phase` is entered or `max_ticks` run out. Returns the ticks used, or -1.
func _tick_until(drone: RazorDrone, phase: int, max_ticks: int) -> int:
	for i in max_ticks:
		_tick(drone)
		if _brain(drone).phase == phase:
			return i + 1
	return -1


## Consecutive duplicates removed.
func _runs(states: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for s in states:
		if out.is_empty() or out[-1] != s:
			out.append(s)
	return out


func _contact_radius(drone: RazorDrone) -> float:
	var cs := drone.contact_hit_box.get_node("CollisionShape2D") as CollisionShape2D
	return (cs.shape as CircleShape2D).radius * cs.scale.x


# ── Config ───────────────────────────────────────────────────────────────────────────────────────

func test_config_pins_the_steady_state_turn() -> void:
	assert_true(CONFIG.overshoot_turn_rate * CONFIG.overshoot_speed <= CONFIG.acceleration,
		"the mover can follow the overshoot curve (turn_rate × overshoot_speed ≤ acceleration)")


## Epic review round 2 (B5): the steady-state pin ignores the time spent shedding dash speed.
func test_config_pins_the_turn_including_the_braking_phase() -> void:
	var shed := (CONFIG.dash_speed - CONFIG.overshoot_speed) / CONFIG.braking
	var turn := CONFIG.overshoot_turn_rate * (CONFIG.overshoot_max_seconds - shed)
	assert_gte(turn, deg_to_rad(60.0), "the overshoot can turn at least 60° after shedding the dash speed")


## Task review B3: below orbit_speed × orbit_radius the drone lags inside its ring by a seed-dependent
## amount, and the feint geometry stops being reproducible.
func test_config_keeps_the_orbit_catchable() -> void:
	assert_gte(CONFIG.orbit_correct_speed, CONFIG.orbit_speed * CONFIG.orbit_radius)


## Every value differs from what the scene authors, so a drone that copies nothing fails.
func test_config_flows_through_to_every_node() -> void:
	var h := _harness("open_space")
	var drone := _spawn(h, MID + Vector2(0, -300), func(c: RazorDroneConfig) -> void:
		c.max_health = 55
		c.collision_damage = 41
		c.acceleration = 777.0
		c.braking = 555.0
		c.max_turn_rate = 4.4
		c.pulse_damage = 7
		c.pulse_speed = 333.0
		c.orbit_radius = 111.0
		c.feint_clearance_px = 66.0
		c.engage_seconds = 2.0
		c.idle_radius = 99.0
		c.idle_radius_jitter = 12.0
		c.idle_speed = 0.9
		c.idle_speed_jitter = 0.3
		c.perceive_radius = 321.0
		c.lose_radius = 654.0
		c.notice_time = 0.6)
	_tick(drone)
	var mover := drone.get_node("EnemyMover") as EnemyMover
	var pattern := (drone.get_node("AttackController") as AttackController).pattern as AimedAttackPattern
	assert_eq(drone.health.max_health, 55)
	assert_eq(drone.health.current_health, 55)
	assert_eq(drone.contact_hit_box.damage, 41)
	assert_eq(drone.contact_profile.mode, ContactProfile.Mode.RAMMING)
	assert_eq(mover.acceleration, 777.0)
	assert_eq(mover.braking, 555.0)
	assert_eq(mover.max_turn_rate, 4.4)
	assert_eq(_brain(drone).braking, 555.0)
	assert_eq(_brain(drone).orbit_radius, 111.0)
	assert_eq(_brain(drone).feint_clearance_px, 66.0)
	assert_eq(_brain(drone).budget.seconds, 2.0)
	assert_eq(_brain(drone).idle_radius, 99.0)
	assert_eq(_brain(drone).idle_radius_jitter, 12.0)
	assert_eq(_brain(drone).idle_speed, 0.9)
	assert_eq(_brain(drone).idle_speed_jitter, 0.3)
	assert_eq(_brain(drone).perceive_radius, 321.0)
	assert_eq(_brain(drone).lose_radius, 654.0)
	assert_eq(_brain(drone).notice_time, 0.6)
	assert_not_null(pattern, "the pulse pattern is built")
	assert_eq(pattern.bullet_damage, 7)
	assert_eq(pattern.bullet_speed, 333.0)
	assert_eq(pattern.accuracy, 0.0)


func test_config_pins_the_idle_hysteresis_margin() -> void:
	assert_gt(CONFIG.lose_radius, CONFIG.perceive_radius,
		"lose_radius must exceed perceive_radius (AnchorIdle's hysteresis margin)")


## Two drones never share one pattern: it is built per instance, not a scene sub-resource.
func test_every_drone_gets_its_own_pulse_pattern() -> void:
	var h := _harness("open_space")
	var a := _spawn(h, MID + Vector2(0, -300))
	var b := _spawn(h, MID + Vector2(0, 300))
	var pa: AttackPatternResource = (a.get_node("AttackController") as AttackController).pattern
	var pb: AttackPatternResource = (b.get_node("AttackController") as AttackController).pattern
	assert_ne(pa, pb)


## The D5 re-pin: the corridor is on, resolved through the real lookup.
func test_the_scene_authors_the_d5_mover(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	var drone := _orbiter(h)
	var mover := drone.get_node("EnemyMover") as EnemyMover
	assert_eq(mover.constraint_mode, EnemyMover.ConstraintMode.AUTO)
	if mode == "assault":
		assert_true(mover.constraint is AssaultCorridorConstraint, "Assault resolves the corridor")
	else:
		assert_null(mover.constraint, "Open Space has no constraint")
	var attack := drone.get_node("AttackController") as AttackController
	assert_true(attack.driven_by_brain, "the controller never fires on its own timer")
	assert_false(attack.enabled)
	assert_eq(_brain(drone).attack, attack, "the brain found its AttackController sibling")


# ── ENTER / ORBIT ────────────────────────────────────────────────────────────────────────────────

func test_no_player_requests_zero() -> void:
	var container := Node2D.new()
	add_child_autofree(container)
	var drone := SCENE.instantiate() as RazorDrone
	drone.global_position = Vector2(500, 500)
	_brain(drone).start_engaged = true  # pre-t11: ENTER's own "no target" behaviour, not idle's
	container.add_child(drone)
	drone.set_physics_process(false)
	_tick(drone)
	assert_eq(drone.velocity, Vector2.ZERO)


func test_enter_accelerates_toward_the_player(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	var drone := _spawn(h, MID + Vector2(-400, 0))
	_tick(drone)
	assert_almost_eq(drone.velocity.x, CONFIG.acceleration * DT, 0.01, "%s: one tick of acceleration toward the player" % mode)
	assert_almost_eq(drone.velocity.y, 0.0, 0.01)
	for _i in 20:
		_tick(drone)
	assert_almost_eq(drone.velocity.length(), CONFIG.approach_speed, 0.5, "%s: then approach_speed" % mode)
	assert_eq(_brain(drone).phase, P.ENTER)


## From 0.5 s after ORBIT entry until the orbit first ends (task review A2).
func test_orbit_holds_the_radius(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	for s in SEEDS:
		var drone := _orbiter(h, s, float(s))
		var brain := _brain(drone)
		_tick(drone)
		assert_eq(brain.phase, P.ORBIT, "sanity: on the ring")
		var samples := 0
		var ticks := 1
		while brain.phase == P.ORBIT and ticks < 400:
			_tick(drone)
			ticks += 1
			if ticks <= 30 or brain.phase != P.ORBIT:
				continue
			samples += 1
			var dist := drone.global_position.distance_to(MID)
			assert_between(dist, CONFIG.orbit_radius - 15.0, CONFIG.orbit_radius + 15.0,
				"%s seed %d: the orbit holds its radius" % [mode, s])
		assert_gt(samples, 20, "sanity: enough orbit to measure")
		drone.free()


# ── REVERSE ──────────────────────────────────────────────────────────────────────────────────────

func test_the_reversal_passes_through_zero(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	var drone := _orbiter(h)
	var brain := _brain(drone)
	brain.force_next_choice(&"reverse")
	for _i in 60:
		_tick(drone)  # settle before the window can end (it is at least 1 s)
	assert_eq(brain.phase, P.ORBIT, "sanity: still orbiting")
	assert_gt(_tick_until(drone, P.REVERSE, 90), 0, "the forced reversal starts")
	var d := brain.orbit_dir
	var s := CONFIG.orbit_speed
	var ramp_step := 2.0 * s / CONFIG.reverse_seconds * DT
	var omegas: Array[float] = [brain.angular_speed]
	var actual: Array[float] = []
	var max_dv := 0.0
	var limit := maxf(CONFIG.acceleration, CONFIG.braking) * DT + 0.001
	for _i in 60:
		var v0 := drone.velocity
		_tick(drone)
		max_dv = maxf(max_dv, (drone.velocity - v0).length())
		if brain.phase == P.REVERSE:
			omegas.append(brain.angular_speed)
		var rel := drone.global_position - MID
		actual.append(rel.cross(drone.velocity) / rel.length_squared())
	assert_almost_eq(omegas[0], d * s, ramp_step + 0.001, "%s: starts at the old sense" % mode)
	var min_abs := INF
	for i in range(1, omegas.size()):
		assert_lte(omegas[i] * d, omegas[i - 1] * d + 0.000001, "monotonic ramp")
		assert_lte(absf(omegas[i] - omegas[i - 1]), ramp_step + 0.000001, "no step bigger than the ramp")
		min_abs = minf(min_abs, absf(omegas[i]))
	assert_lte(min_abs, ramp_step, "%s: the anchor's angular speed passes through zero" % mode)
	assert_almost_eq(brain.angular_speed, -d * s, 0.000001, "ends in the opposite sense")
	assert_eq(brain.orbit_dir, -d, "orbit_dir flipped")
	# The body itself: its angular velocity changes sign, and never by a velocity snap.
	assert_gt(actual[0] * d, 0.0, "%s: the body starts turning in the old sense" % mode)
	assert_lt(actual[-1] * d, 0.0, "%s: and ends in the new one" % mode)
	assert_lte(max_dv, limit, "%s: per-tick |Δv| within the mover's limits (never instant)" % mode)


## Task review N2: a reversal bars the next one until an attack begins.
func test_no_second_reversal_before_an_attack() -> void:
	var h := _harness("open_space")
	var drone := _spawn(h, MID + Vector2(CONFIG.orbit_radius, 0), func(c: RazorDroneConfig) -> void: c.reverse_chance = 1.0)
	var log := _phase_log(drone)
	var brain := _brain(drone)
	for _i in 600:
		_tick(drone)
		if brain.phase == P.WINDUP or brain.phase == P.FEINT_WINDUP:
			break
	assert_eq(log.count(P.REVERSE), 1, "exactly one reversal before the attack")
	assert_true(brain.phase == P.WINDUP or brain.phase == P.FEINT_WINDUP, "the roll after it attacks")


# ── FEINT ────────────────────────────────────────────────────────────────────────────────────────

## Runs a forced fake from a settled orbit. Returns what the cases below assert on.
func _run_fake(h: RefCounted, rng_seed: int = SEED, bearing: float = 0.0) -> Dictionary:
	var drone := _orbiter(h, rng_seed, bearing)
	var brain := _brain(drone)
	brain.force_next_choice(&"fake")
	var log := _phase_log(drone)
	var out := {"drone": drone, "log": log, "lights": [] as Array[int], "armed": false, "min_dist": INF,
		"charging_ticks": 0, "lunge_bearing": 0.0, "end_bearing": 0.0, "lunge_side": 0.0}
	brain.phase_changed.connect(func(p: int) -> void:
		if p == P.FEINT_LUNGE:
			out["lunge_bearing"] = (drone.global_position - MID).angle()
			out["lunge_side"] = brain.lunge_side
		elif p == P.WINDUP:
			out["end_bearing"] = (drone.global_position - MID).angle())
	assert_gt(_tick_until(drone, P.FEINT_WINDUP, 200), 0, "sanity: the fake starts")
	var lights: Array[int] = [_light(drone).get_state()]
	var charging := 1
	while brain.phase != P.WINDUP and lights.size() < 300:
		_tick(drone)
		if brain.phase == P.WINDUP:
			break
		lights.append(_light(drone).get_state())
		if brain.phase == P.FEINT_WINDUP:
			charging += 1
		if drone.contact_profile.is_armed():
			out["armed"] = true
		if brain.phase == P.FEINT_LUNGE or brain.phase == P.FEINT_BRAKE:
			out["min_dist"] = minf(out["min_dist"], drone.global_position.distance_to(MID))
	out["lights"] = lights
	out["charging_ticks"] = charging
	return out


func test_the_fake_never_commits_or_arms(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	var r := _run_fake(h)
	var drone: RazorDrone = r["drone"]
	assert_eq(_brain(drone).phase, P.WINDUP, "%s: the fake hands over to a real wind-up" % mode)
	assert_false((r["lights"] as Array).has(L.COMMIT), "%s: a fake never shows white" % mode)
	assert_false(r["armed"], "%s: a fake never arms the contact" % mode)
	assert_eq(_runs(r["lights"]), [L.CHARGING, L.OFF] as Array[int], "%s: yellow, then dark for the lunge and brake" % mode)
	var expected := int(round(CONFIG.windup_seconds * CONFIG.fake_windup_scale / DT))
	assert_between(r["charging_ticks"], expected - 1, expected + 1, "%s: the fake telegraphs for 1.5× the wind-up" % mode)


## A1: the sweep is measured from the lunge's start (the point the feint holds at).
func test_the_fake_passes_beside_and_ends_on_the_far_side(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	var r := _run_fake(h)
	var drone: RazorDrone = r["drone"]
	var sweep := angle_difference(r["lunge_bearing"], r["end_bearing"])
	assert_gt(absf(sweep), deg_to_rad(120.0), "%s: ends > 120° round (swept %.1f°)" % [mode, rad_to_deg(sweep)])
	assert_gte(r["min_dist"], _contact_radius(drone) + PLAYER_HURTBOX_RADIUS,
		"%s: the lunge passes beside the player, not through (closest %.1f px)" % [mode, r["min_dist"]])
	var log: Array[int] = r["log"]
	var i := log.find(P.FEINT_WINDUP)
	assert_eq(log.slice(i, i + 4), [P.FEINT_WINDUP, P.FEINT_LUNGE, P.FEINT_BRAKE, P.WINDUP] as Array[int],
		"%s: WINDUP at once, no orbit leg" % mode)
	assert_eq(_brain(drone).orbit_dir, -r["lunge_side"], "the new orbit continues the sweep")
	assert_eq(signf(sweep), _brain(drone).orbit_dir, "%s: the sweep ran in the new orbit's sense" % mode)


func test_the_feint_brake_cap() -> void:
	var h := _harness("open_space")
	var drone := _orbiter(h)
	var brain := _brain(drone)
	var mover := drone.get_node("EnemyMover") as EnemyMover
	brain.force_next_choice(&"fake")
	# A5: a brake that cannot stop — set on the mover only once braking starts, so the hold before it
	# is untouched.
	brain.phase_changed.connect(func(p: int) -> void:
		if p == P.FEINT_BRAKE:
			mover.braking = 1.0)
	assert_gt(_tick_until(drone, P.FEINT_BRAKE, 300), 0, "sanity: reaches the brake")
	var ticks := _tick_until(drone, P.WINDUP, 120)
	var expected := int(round(RazorDroneBrain.FEINT_BRAKE_MAX_SECONDS / DT))
	assert_between(ticks, expected - 1, expected + 1, "a brake that cannot finish hands over at the cap")


# ── REAL DASH ────────────────────────────────────────────────────────────────────────────────────

func test_the_real_dash_is_charging_commit_armed(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	var drone := _orbiter(h)
	var brain := _brain(drone)
	brain.force_next_choice(&"real")
	assert_gt(_tick_until(drone, P.WINDUP, 200), 0, "sanity: winds up")
	var lights: Array[int] = [_light(drone).get_state()]
	while brain.phase != P.RETURN and lights.size() < 300:
		_tick(drone)
		lights.append(_light(drone).get_state())
		assert_eq(drone.contact_profile.is_armed(), brain.phase == P.DASH, "%s: armed exactly in DASH" % mode)
	var runs := _runs(lights)
	assert_eq(runs.slice(0, 3), [L.CHARGING, L.COMMIT, L.ARMED] as Array[int], "%s: yellow, white, red" % mode)
	var charging := lights.count(L.CHARGING)
	var commit := lights.count(L.COMMIT)
	assert_between(charging, int(CONFIG.windup_seconds / DT) - 1, int(CONFIG.windup_seconds / DT) + 1, "%s: 0.5 s yellow" % mode)
	assert_between(commit, int(CONFIG.commit_flash_seconds / DT) - 1, int(CONFIG.commit_flash_seconds / DT) + 2, "%s: 0.12 s white" % mode)


func test_dash_direction_is_the_locked_prediction(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	h.player.velocity = Vector2(100, 0)
	var drone := _orbiter(h)
	var brain := _brain(drone)
	brain.force_next_choice(&"real")
	var at_dash := [Vector2.ZERO]
	brain.phase_changed.connect(func(p: int) -> void:
		if p == P.DASH:
			at_dash[0] = drone.global_position)
	assert_gt(_tick_until(drone, P.DASH, 300), 0, "sanity: dashes")
	var locked := MID + Vector2(100, 0) * CONFIG.dash_prediction_time
	var expected: Vector2 = (locked - at_dash[0]).normalized()
	assert_almost_eq(drone.velocity.normalized().x, expected.x, 0.001, mode)
	assert_almost_eq(drone.velocity.normalized().y, expected.y, 0.001, mode)
	assert_almost_eq(drone.velocity.length(), CONFIG.dash_speed, 0.01)
	assert_almost_eq(brain.dash_direction.x, expected.x, 0.001)


# ── OVERSHOOT, pulse, survival ───────────────────────────────────────────────────────────────────

## A dash straight through a stationary player from (-130, 0): the curve starts with the player right
## behind the drone.
func _dash_through(h: RefCounted) -> RazorDrone:
	var drone := _spawn(h, MID + Vector2(-CONFIG.orbit_radius, 0))
	_brain(drone).enter_phase(P.DASH)
	return drone


func test_the_overshoot_curves_toward_the_player() -> void:
	var h := _harness("open_space")
	var drone := _dash_through(h)
	var brain := _brain(drone)
	var cap := CONFIG.overshoot_turn_rate * DT + 0.001
	var ticks := 0
	var guard := 0
	while brain.phase != P.RETURN and guard < 300:
		guard += 1
		var v0 := drone.velocity
		var bearing: Vector2 = MID - drone.global_position
		_tick(drone)
		if brain.phase != P.OVERSHOOT:
			continue
		ticks += 1
		var change := v0.angle_to(drone.velocity)
		assert_lte(absf(change), cap, "per-tick heading change within overshoot_turn_rate·dt")
		assert_gte(change * v0.angle_to(bearing), -0.000001, "turns toward the player's bearing, never away")
		assert_gte(drone.velocity.length(), 0.5 * CONFIG.overshoot_speed, "never slows below half overshoot_speed")
	assert_gt(ticks, 30, "sanity: the overshoot ran")
	assert_eq(brain.phase, P.RETURN, "it ends in RETURN")
	assert_gte(absf(Vector2.RIGHT.angle_to(drone.velocity)), deg_to_rad(60.0),
		"the overshoot turned at least 60° (a straight line turns 0)")


func test_the_overshoot_keeps_moving_inside_the_corridor() -> void:
	var h := _harness("assault")
	var drone := _dash_through(h)
	var brain := _brain(drone)
	var log := _phase_log(drone)
	for _i in 300:
		_tick(drone)
		if brain.phase == P.OVERSHOOT:
			assert_gte(drone.velocity.length(), 0.5 * CONFIG.overshoot_speed, "never stops mid-corridor")
		if brain.phase == P.RETURN:
			break
	assert_eq(log.slice(0, 2), [P.OVERSHOOT, P.RETURN] as Array[int], "DASH → OVERSHOOT → RETURN")


func _flying_bullets(h: RefCounted) -> Array[EnemyBullet]:
	var out: Array[EnemyBullet] = []
	for c in h.root.get_children():
		if c is EnemyBullet:
			out.append(c)
	return out


func test_a_miss_fires_exactly_one_pulse(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	var drone := _dash_through(h)
	var brain := _brain(drone)
	var pool := _pool(drone)
	var size := pool.get_child_count()
	assert_eq(size, 4, "sanity: a full pool")
	assert_gt(_tick_until(drone, P.OVERSHOOT, 120), 0, "sanity: the dash ends")
	assert_eq(brain.pulses_fired, 1, "%s: one pulse at OVERSHOOT entry" % mode)
	assert_eq(size - pool.get_child_count(), 1, "%s: exactly one bullet left the pool" % mode)
	var bullets := _flying_bullets(h)
	assert_eq(bullets.size(), 1, "the pulse flies in the drone's container (D4)")
	if bullets.size() == 1:
		var bullet := bullets[0]
		assert_eq((bullet.get_node("HitBox") as HitBox).damage, CONFIG.pulse_damage)
		assert_eq(bullet.speed, CONFIG.pulse_speed)
		var dir := Vector2.RIGHT.rotated(bullet.rotation + PI / 2.0)
		var to_player := (MID - bullet.global_position).normalized()
		assert_almost_eq(dir.dot(to_player), 1.0, 0.001, "aimed at the player")
	_tick_until(drone, P.RETURN, 200)
	assert_eq(brain.pulses_fired, 1, "%s: still one pulse after the curve" % mode)
	assert_eq(size - pool.get_child_count(), 1)


func test_a_hit_fires_no_pulse(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	var drone := _dash_through(h)
	var brain := _brain(drone)
	_tick(drone)
	assert_eq(brain.phase, P.DASH, "sanity: dashing")
	var area := Area2D.new()
	add_child_autofree(area)
	drone.contact_hit_box.area_entered.emit(area)
	assert_true(brain.dash_hit, "%s: the contact marks the dash as a hit" % mode)
	_tick_until(drone, P.RETURN, 200)
	assert_eq(brain.pulses_fired, 0, "%s: a hit fires no pulse" % mode)
	assert_eq(_pool(drone).get_child_count(), 4, "no bullet left the pool")


func test_contact_outside_the_dash_is_ignored() -> void:
	var h := _harness("open_space")
	var drone := _orbiter(h)
	var brain := _brain(drone)
	for _i in 10:
		_tick(drone)
	assert_eq(brain.phase, P.ORBIT, "sanity: orbiting")
	var made := [0]
	drone.contact_profile.contact_made.connect(func(_a: Area2D) -> void: made[0] += 1)
	var area := Area2D.new()
	add_child_autofree(area)
	drone.contact_hit_box.area_entered.emit(area)
	assert_eq(made[0], 0, "RAMMING is unarmed outside the dash")
	assert_false(brain.dash_hit)
	assert_eq(drone.health.current_health, CONFIG.max_health, "a touch never hurts the drone itself")
	assert_false(drone.is_queued_for_deletion())


func test_the_drone_survives_its_dash(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	for hit in [false, true]:
		var drone := _dash_through(h)
		var brain := _brain(drone)
		_tick(drone)
		if hit:
			var area := Area2D.new()
			add_child_autofree(area)
			drone.contact_hit_box.area_entered.emit(area)
		var ticks := _tick_until(drone, P.ORBIT, 240)
		assert_gt(ticks, 0, "%s hit=%s: back in ORBIT within 4 s" % [mode, hit])
		assert_false(drone.is_queued_for_deletion(), "%s hit=%s: survives" % [mode, hit])
		assert_eq(drone.health.current_health, CONFIG.max_health)
		drone.free()


# ── Real physics: the contact profile against a real player hurtbox ──────────────────────────────

func test_a_real_dash_hurts_a_real_player_and_orbit_contact_does_not() -> void:
	_clock = SCALED_CLOCK.new()
	var world := Node2D.new()
	world.position = Vector2(120, 80)
	add_child_autofree(world)
	var player_pos := Vector2(300, 200)
	var player := Fixture.build_player(player_pos)
	player.add_to_group(&"player")
	world.add_child(player)
	var health := player.get_node("Health") as Health
	var drone := SCENE.instantiate() as RazorDrone
	drone.position = player_pos + Vector2(CONFIG.orbit_radius, 0)
	_brain(drone).rng_seed = SEED
	_brain(drone).start_engaged = true  # pre-t11: this case predates the hub idle
	world.add_child(drone)
	await wait_physics_frames(2)
	assert_eq(_brain(drone).phase, P.ORBIT, "sanity: orbiting")
	for _i in 10:
		drone.position = player_pos
		await wait_physics_frames(1)
	assert_eq(health.current_health, Fixture.PLAYER_MAX_HEALTH, "touching an orbiting Razor deals 0")
	drone.set_physics_process(false)
	drone.position = player_pos
	_brain(drone).enter_phase(P.DASH)
	await wait_physics_frames(3)
	assert_eq(health.current_health, Fixture.PLAYER_MAX_HEALTH - CONFIG.collision_damage, "a dash hits for collision_damage")
	assert_true(_brain(drone).dash_hit, "and the brain knows it hit")
	assert_true(is_instance_valid(drone) and not drone.is_queued_for_deletion(), "the drone survives the hit")


# ── Assault: side lane, inner rect, budget ───────────────────────────────────────────────────────

func _dash_lane_angle(mode: String, choice: StringName, rng_seed: int) -> float:
	var h := _harness(mode)
	var drone := _orbiter(h, rng_seed, float(rng_seed))
	_brain(drone).force_next_choice(choice)
	assert_gt(_tick_until(drone, P.DASH, 500), 0, "%s seed %d: dashes" % [mode, rng_seed])
	var angle := RazorDroneBrain.lane_angle_deg(_brain(drone).dash_direction)
	h.root.get_parent().remove_child(h.root)  # detach so the next world cannot see this camera/player
	h.root.queue_free()
	return angle


func test_the_assault_dash_bearing_is_in_the_side_lane() -> void:
	var outside_in_open_space := 0
	for s in SEEDS:
		var angle := _dash_lane_angle("assault", &"real", s)
		assert_between(angle, CONFIG.side_lane_min_deg, CONFIG.side_lane_max_deg, "seed %d: the dash comes from a side lane" % s)
		var open_angle := _dash_lane_angle("open_space", &"real", s)
		if open_angle < CONFIG.side_lane_min_deg or open_angle > CONFIG.side_lane_max_deg:
			outside_in_open_space += 1
	assert_gt(outside_in_open_space, 0, "control: without the corridor the same seeds dash from outside the lane")


## Task review B4: the lunge side is chosen so the far-side dash lands in a lane too.
func test_the_assault_post_feint_dash_is_in_the_side_lane() -> void:
	for s in SEEDS:
		var angle := _dash_lane_angle("assault", &"fake", s)
		assert_between(angle, CONFIG.side_lane_min_deg, CONFIG.side_lane_max_deg, "seed %d: the post-feint dash comes from a side lane" % s)


## The player 50 px inside the corridor's left edge: an unclamped orbit would sit 80 px outside it.
func test_the_orbit_centre_stays_inside_the_shrunk_inner_rect(mode: String = use_parameters(["open_space", "assault"])) -> void:
	var h := _harness(mode)
	var visible := AssaultCorridorConstraint.new()._visible_rect()
	var player_pos := Vector2(visible.position.x + 50.0, 360.0)
	h.player.global_position = player_pos
	var drone := _spawn(h, player_pos + Vector2(CONFIG.orbit_radius, 0))
	var brain := _brain(drone)
	var inner := visible.grow(-CONFIG.orbit_radius)
	for _i in 180:
		_tick(drone)
		if mode == "assault":
			var c := brain.orbit_centre
			assert_true(c.x >= inner.position.x - 0.01 and c.x <= inner.end.x + 0.01
				and c.y >= inner.position.y - 0.01 and c.y <= inner.end.y + 0.01,
				"the orbit centre %s stays inside %s" % [c, inner])
			assert_gt(c.x, player_pos.x, "the clamp is live")
		else:
			assert_eq(brain.orbit_centre, player_pos, "control: Open Space orbits the player itself")


func test_the_assault_budget_exit() -> void:
	var h := _harness("assault")
	var drone := _orbiter(h)
	var brain := _brain(drone)
	var disengage_tick := -1
	var freed_tick := -1
	for i in int((CONFIG.engage_seconds + 6.0) / DT):
		_tick(drone)
		if disengage_tick < 0 and brain.phase == P.DISENGAGE:
			disengage_tick = i + 1
		if drone.is_queued_for_deletion():
			freed_tick = i + 1
			break
	assert_gte(disengage_tick, int(CONFIG.engage_seconds / DT), "never before engage_seconds")
	assert_gt(freed_tick, 0, "freed")
	assert_lte(freed_tick - disengage_tick, int(4.0 / DT), "gone within 4 s of disengaging")
	var rect := EnemyWorld.projectile_world_rect(get_tree())
	var pos := drone.global_position
	assert_true(pos.x < rect.position.x or pos.x > rect.end.x or pos.y < rect.position.y or pos.y > rect.end.y,
		"freed only once strictly outside the projectile world rect (at %s, rect %s)" % [pos, rect])
	assert_true((drone.get_node("EnemyMover") as EnemyMover).constraint_released(), "the corridor was released")


## Task review N4 / N9: expiry waits for the boost; that dash's OVERSHOOT and pulse are skipped.
func test_budget_expiry_waits_for_the_dash_to_end() -> void:
	var h := _harness("assault")
	var drone := _spawn(h, MID + Vector2(-CONFIG.orbit_radius, 0), func(c: RazorDroneConfig) -> void: c.engage_seconds = 0.2)
	var brain := _brain(drone)
	var log := _phase_log(drone)
	_tick(drone)
	brain.enter_phase(P.DASH)
	var dash_ticks := 0
	while brain.phase == P.DASH and dash_ticks < 120:
		_tick(drone)
		dash_ticks += 1
	assert_gt(dash_ticks * DT, 0.2, "sanity: the budget expired while dashing")
	var i := log.find(P.DASH)
	assert_eq(log.slice(i, i + 2), [P.DASH, P.DISENGAGE] as Array[int], "DISENGAGE on the first tick after the boost")
	assert_eq(brain.pulses_fired, 0, "the leaving drone fires no pulse")


func test_open_space_never_disengages() -> void:
	var h := _harness("open_space")
	var drone := _orbiter(h)
	var log := _phase_log(drone)
	for _i in 720:
		_tick(drone)
	assert_false(log.has(P.DISENGAGE), "no exit without an arena")
	assert_eq(_brain(drone).budget.remaining(), INF)
	assert_true(log.has(P.DASH) or log.has(P.FEINT_LUNGE), "sanity: it kept attacking")


# ── Robustness, facing ───────────────────────────────────────────────────────────────────────────

func test_the_player_vanishing_mid_attack_is_safe() -> void:
	var h := _harness("open_space")
	var drone := _orbiter(h)
	var brain := _brain(drone)
	var log := _phase_log(drone)
	brain.force_next_choice(&"real")
	assert_gt(_tick_until(drone, P.WINDUP, 200), 0, "sanity: winds up")
	h.root.remove_child(h.player)
	h.player.free()
	assert_gt(_tick_until(drone, P.RETURN, 300), 0, "the attack still runs to RETURN")
	assert_true(log.has(P.DASH) and log.has(P.OVERSHOOT), "through DASH and OVERSHOOT")
	for _i in 30:
		_tick(drone)
	assert_false(drone.is_queued_for_deletion())


## `max_turn_rate` 6 caps the first tick's lerp (7/s toward a nose-up target 90° away).
func test_the_first_tick_facing_is_capped() -> void:
	var h := _harness("open_space")
	h.player.global_position = Vector2(230, 0)
	var drone := _spawn(h, Vector2(130, 0))
	assert_eq(drone.rotation, 0.0, "sanity")
	_tick(drone)
	var target := Vector2.RIGHT.angle() + PI / 2.0  # nose-up art: sprite_forward_angle = -PI/2
	var expected := minf(lerp_angle(0.0, target, DT * 7.0), CONFIG.max_turn_rate * DT)
	assert_almost_eq(drone.rotation, expected, 0.001)


# ── Hub idle (t11; epic §2.8.4, plan §2.5) ──────────────────────────────────────────────────────────

# Cold-start helpers: unlike `_spawn()` above (which sets `start_engaged = true` so every t9/t10 case
# keeps assuming combat-from-spawn, exactly as it did before this task), these leave the brain to
# decide for itself — Open Space starts on patrol, Assault always starts in combat.

const FAR_AWAY := Vector2(100000.0, 100000.0)
const IDLE_PHASES: Array[int] = [P.IDLE_ORBIT, P.IDLE_BRAKE, P.IDLE_REVERSE, P.IDLE_BOOST]


func _idle_spawn(h: RefCounted, pos: Vector2, configure: Callable = Callable(), rng_seed: int = SEED) -> RazorDrone:
	var drone := SCENE.instantiate() as RazorDrone
	drone.global_position = pos
	(drone.get_node("Brain") as RazorDroneBrain).rng_seed = rng_seed
	if configure.is_valid():
		configure.call(drone.config)
	h.root.add_child(drone)
	drone.set_physics_process(false)
	return drone


func test_open_space_cold_start_begins_idle() -> void:
	var h := _harness("open_space")
	h.player.global_position = FAR_AWAY
	var drone := _idle_spawn(h, Vector2(500, 500))
	_tick(drone)
	assert_eq(_brain(drone).phase, P.IDLE_ORBIT, "Open Space starts on patrol, not in combat")
	assert_not_null(_brain(drone).anchor_idle, "an AnchorIdle was built")


func test_the_assault_harness_starts_in_combat() -> void:
	var h := _harness("assault")
	h.player.global_position = MID
	var drone := _idle_spawn(h, MID + Vector2(0, -700))  # far enough that ENTER does not hand over on tick 1
	_tick(drone)
	assert_eq(_brain(drone).phase, P.ENTER, "Assault always starts in combat: the level decided the fight is on")
	assert_null(_brain(drone).anchor_idle, "no AnchorIdle is built in Assault")


func test_patrol_anchor_defaults_to_the_spawn_position() -> void:
	var h := _harness("open_space")
	h.player.global_position = FAR_AWAY
	var pos := Vector2(321.0, -654.0)
	var drone := _idle_spawn(h, pos)
	_tick(drone)
	assert_eq(_brain(drone).patrol_anchor, pos, "unset (Vector2.INF) defaults to where the drone spawned")


## Acceptance: over a seeded 30 s it stays within the anchor ring, and brake, reverse and boost all
## occur. The ring bound is measured on IDLE_ORBIT/IDLE_BRAKE/IDLE_REVERSE ticks only — IDLE_BOOST is
## deliberately a short excursion off the ring, not a violation of it.
func test_idle_holds_the_ring_and_every_leg_occurs_over_30_seconds() -> void:
	var h := _harness("open_space")
	h.player.global_position = FAR_AWAY
	var anchor := Vector2(500.0, -400.0)
	var seen := {}
	var worst := 0.0
	for s in SEEDS:
		var drone := _idle_spawn(h, anchor, Callable(), s)
		for _i in int(30.0 / DT):
			_tick(drone)
			var p: int = _brain(drone).phase
			assert_true(IDLE_PHASES.has(p), "seed %d: stays on patrol with the player this far away" % s)
			seen[p] = true
			if p != P.IDLE_BOOST:
				worst = maxf(worst, drone.global_position.distance_to(anchor))
		drone.free()
	assert_lte(worst, CONFIG.idle_radius + CONFIG.idle_radius_jitter + 40.0,
		"orbiting/braking/reversing legs stayed within idle_radius + jitter + 40 of the anchor (worst %.1f px)" % worst)
	assert_true(seen.has(P.IDLE_BRAKE), "a brake leg occurred across the seeded run")
	assert_true(seen.has(P.IDLE_REVERSE), "a reverse leg occurred across the seeded run")
	assert_true(seen.has(P.IDLE_BOOST), "a boost leg occurred across the seeded run")


func test_idle_brake_holds_then_resumes_orbit() -> void:
	var h := _harness("open_space")
	h.player.global_position = FAR_AWAY
	var drone := _idle_spawn(h, Vector2(500, 500))
	var brain := _brain(drone)
	_tick(drone)
	assert_eq(brain.phase, P.IDLE_ORBIT, "sanity: patrolling")
	brain.force_next_idle_leg(&"brake")
	assert_gt(_tick_until(drone, P.IDLE_BRAKE, 300), 0, "the forced brake starts")
	# Well short of IDLE_BRAKE_SECONDS, so this never straddles the hand-back tick.
	for _i in int(RazorDroneBrain.IDLE_BRAKE_SECONDS / DT / 2):
		_tick(drone)
		assert_eq(brain.phase, P.IDLE_BRAKE, "still braking")
	assert_almost_eq(drone.velocity.length(), 0.0, 5.0, "velocity fell to ~0 during the brake")
	assert_gt(_tick_until(drone, P.IDLE_ORBIT, 60), 0, "resumes patrol after the brake")


## Same shape as `test_the_reversal_passes_through_zero`, around the patrol anchor.
func test_idle_reverse_ramps_through_zero() -> void:
	var h := _harness("open_space")
	h.player.global_position = FAR_AWAY
	var anchor := Vector2(500.0, 500.0)
	var drone := _idle_spawn(h, anchor)
	var brain := _brain(drone)
	_tick(drone)
	brain.force_next_idle_leg(&"reverse")
	assert_gt(_tick_until(drone, P.IDLE_REVERSE, 300), 0, "the forced reversal starts")
	var d := brain.orbit_dir
	var limit := maxf(CONFIG.acceleration, CONFIG.braking) * DT + 0.001
	var max_dv := 0.0
	var actual: Array[float] = []
	for _i in 60:
		var v0 := drone.velocity
		_tick(drone)
		max_dv = maxf(max_dv, (drone.velocity - v0).length())
		var rel := drone.global_position - anchor
		if rel.length_squared() > 0.000001:
			actual.append(rel.cross(drone.velocity) / rel.length_squared())
		if brain.phase != P.IDLE_REVERSE and brain.phase != P.IDLE_ORBIT:
			break
	assert_eq(brain.orbit_dir, -d, "orbit_dir flipped")
	assert_gt(actual[0] * d, 0.0, "the body starts turning in the old sense")
	assert_lt(actual[-1] * d, 0.0, "and ends in the new one")
	assert_lte(max_dv, limit, "per-tick |Δv| within the mover's limits (never instant)")


func test_idle_boost_moves_faster_then_resumes_orbit() -> void:
	var h := _harness("open_space")
	h.player.global_position = FAR_AWAY
	var drone := _idle_spawn(h, Vector2(500, 500))
	var brain := _brain(drone)
	brain.force_next_idle_leg(&"boost")
	# The cruising speed just before the leg ends and the forced boost takes over — measured here
	# rather than right after spawn, where `Steering.orbit`'s correction toward a freshly-drawn ring
	# can run faster than the boost itself (the ring's tangential speed is well under
	# `orbit_correct_speed`, unlike combat's ORBIT).
	var cruising_speed := 0.0
	var guard := 0
	while brain.phase != P.IDLE_BOOST and guard < 300:
		if brain.phase == P.IDLE_ORBIT:
			cruising_speed = drone.velocity.length()
		_tick(drone)
		guard += 1
	assert_eq(brain.phase, P.IDLE_BOOST, "sanity: the forced boost starts")
	assert_gt(drone.velocity.length(), cruising_speed, "the boost is faster than the cruising orbit")
	assert_gt(_tick_until(drone, P.IDLE_ORBIT, 60), 0, "resumes patrol after the boost")


func test_hysteresis_holds_for_5_seconds_between_the_radii() -> void:
	var h := _harness("open_space")
	var drone := _idle_spawn(h, Vector2(1000.0, 0.0))
	h.player.global_position = drone.global_position + Vector2(200.0, 0.0)  # inside perceive_radius
	var notice_ticks := int(CONFIG.notice_time / DT) + 2
	for _i in notice_ticks:
		_tick(drone)
	assert_false(IDLE_PHASES.has(_brain(drone).phase) or _brain(drone).phase == P.NOTICING,
		"sanity: reached combat (phase %d)" % _brain(drone).phase)
	var mid := (CONFIG.perceive_radius + CONFIG.lose_radius) / 2.0
	for _i in int(5.0 / DT):
		h.player.global_position = drone.global_position + Vector2(mid, 0.0)
		_tick(drone)
		assert_ne(_brain(drone).phase, P.RETURNING, "never returns while within lose_radius")
		assert_false(IDLE_PHASES.has(_brain(drone).phase), "never idles while within lose_radius")


func test_returns_to_idle_beyond_lose_radius() -> void:
	var h := _harness("open_space")
	var anchor := Vector2(1000.0, 0.0)
	var drone := _idle_spawn(h, anchor)
	h.player.global_position = anchor + Vector2(200.0, 0.0)
	for _i in int(CONFIG.notice_time / DT) + 5:
		_tick(drone)
	assert_false(IDLE_PHASES.has(_brain(drone).phase) or _brain(drone).phase == P.NOTICING, "sanity: engaged")
	h.player.global_position = FAR_AWAY  # well beyond lose_radius
	var saw_returning := false
	var settled := false
	for _i in int(15.0 / DT):
		_tick(drone)
		if _brain(drone).phase == P.RETURNING:
			saw_returning = true
		if _brain(drone).phase == P.IDLE_ORBIT:
			settled = true
			break
	assert_true(saw_returning, "passed through RETURNING on the way back")
	assert_true(settled, "reaches IDLE_ORBIT, back at the anchor")
	assert_lte(drone.global_position.distance_to(anchor), CONFIG.idle_radius + 30.0, "settled back inside the ring")


## The handover guard (review N10): the mover's own `move_toward` / rotation-rate cap bounds every
## tick regardless of phase, so this only fails if the brain calls `halt()` or `boost()` on the
## NOTICING -> ENTER transition. Uses `maxf(acceleration, braking)`, not `acceleration` alone — the
## deceleration-to-a-stop that opens NOTICING runs at `braking`, which exceeds `acceleration`.
func test_the_handover_from_noticing_to_combat_never_snaps() -> void:
	var h := _harness("open_space")
	var drone := _idle_spawn(h, Vector2(1000.0, 500.0))
	h.player.global_position = drone.global_position + Vector2(200.0, 0.0)
	_tick(drone)
	assert_eq(_brain(drone).phase, P.NOTICING, "sanity: perceives immediately")
	var v_cap := maxf(CONFIG.acceleration, CONFIG.braking) * DT + 0.5
	var r_cap := CONFIG.max_turn_rate * DT + 0.01
	var left_noticing := false
	for _i in 60:
		var v0 := drone.velocity
		var rot0 := drone.rotation
		_tick(drone)
		assert_lte(drone.velocity.distance_to(v0), v_cap, "no per-tick velocity snap through the handover")
		assert_lte(absf(angle_difference(rot0, drone.rotation)), r_cap, "no per-tick rotation snap through the handover")
		if _brain(drone).phase != P.NOTICING:
			left_noticing = true
			break
	assert_true(left_noticing, "sanity: leaves NOTICING within the window")


# ── Phase 14 t5: the Razor strikes from behind a player who turned back ──────────────────────────────────────────────
# (docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.5). Open Space only. The channel state a boost leaves behind
# (`boost_direction`, `boost_ended_at`) is written here by hand, as `Encounter` does; the drone reads the channel, never the
# inbox, and the player's VELOCITY (a pure input here, the player never moves), never its facing.

const _T14 := SquadComms.Type
const _EIGHT_SEEDS := [1, 2, 3, 4, 5, 6, 7, 8]
const _TURNED_BACK := Vector2(-300.0, 0.0)  ## against a boost along +x; the rear sector is therefore centred on +x


## The first attack of a drone that starts on the ring at a bearing drawn from [param rng_seed], the player moving with
## [param velocity]. [param with_channel] false = the control (`comms` null). Returns {started, ticks, stop, offset_deg, in_window}.
func _p14_first_attack(rng_seed: int, with_channel: bool, velocity: Vector2) -> Dictionary:
	var h := _harness("open_space")
	h.player.velocity = velocity
	var drone := _orbiter(h, rng_seed, float(rng_seed) * 0.9)
	var brain := _brain(drone)
	var ch: SquadComms = null
	if with_channel:
		ch = SquadComms.new()
		ch.boost_direction = Vector2.RIGHT
		ch.boost_ended_at = ch.time
		brain.comms = ch
	brain.force_next_choice(&"real")
	var out := {"started": false, "ticks": 0, "stop": Vector2.ZERO, "offset_deg": 0.0, "in_window": false}
	for i in 600:
		_tick(drone)
		if ch != null:
			ch.flush(DT)
		if brain.phase == P.WINDUP:
			out["started"] = true
			out["ticks"] = i + 1
			out["stop"] = brain._hold_at
			# Compared with the player's rear (the opposite of its velocity).
			out["offset_deg"] = rad_to_deg(absf((-velocity).angle_to(brain._hold_at - MID)))
			out["in_window"] = ch != null and ch.time - ch.boost_ended_at < RazorDroneBrain.RAZOR_BLIND_WINDOW
			break
	h.root.free()
	return out


func test_a_turned_back_player_is_struck_from_the_rear_sector_on_eight_seeds() -> void:
	var outside_in_control := 0
	for s in _EIGHT_SEEDS:
		var got := _p14_first_attack(s, true, _TURNED_BACK)
		assert_true(got["started"], "seed %d: it attacks" % s)
		assert_true(got["in_window"], "seed %d: inside the 4 s window" % s)
		assert_lte(got["offset_deg"], RazorDroneBrain.REAR_SECTOR_DEG + 0.01, "seed %d: the stop point is inside +-60 deg of the player's rear" % s)
		var control := _p14_first_attack(s, false, _TURNED_BACK)
		assert_true(control["started"], "seed %d control: it attacks" % s)
		if control["offset_deg"] > RazorDroneBrain.REAR_SECTOR_DEG:
			outside_in_control += 1
	assert_gt(outside_in_control, 0, "control: without the channel at least one of the eight starts outside the sector")


func test_no_reaction_when_the_player_did_not_turn_back() -> void:
	for s in _EIGHT_SEEDS:
		var control := _p14_first_attack(s, false, Vector2(300.0, 0.0))
		var got := _p14_first_attack(s, true, Vector2(300.0, 0.0))
		assert_eq(got["ticks"], control["ticks"], "seed %d: still going the boost's way, the attack starts exactly when the control's does" % s)
		assert_eq(got["stop"], control["stop"])


func test_a_slow_player_is_not_a_turn_back() -> void:
	for s in [2, 5]:
		var control := _p14_first_attack(s, false, Vector2(-30.0, 0.0))
		var got := _p14_first_attack(s, true, Vector2(-30.0, 0.0))
		assert_eq(got["ticks"], control["ticks"], "seed %d: under 60 px/s there is no direction to read" % s)


## The boundary, called directly so the stop point stays put: the drone on the player's front side waits at 3.99 s and
## starts at 4.0 s; on the rear side it starts at once.
func test_the_rear_sector_wait_ends_with_the_window_at_four_seconds() -> void:
	var h := _harness("open_space")
	h.player.velocity = _TURNED_BACK
	var drone := _spawn(h, MID + Vector2(-CONFIG.orbit_radius + 1.0, 0.0))  # in front of the turned-back player
	var brain := _brain(drone)
	_tick(drone)
	var ch := SquadComms.new()
	ch.boost_direction = Vector2.RIGHT
	ch.boost_ended_at = 0.0
	brain.comms = ch
	var target := TargetInfo.player(get_tree())
	brain._pending = &"real"
	ch.flush(3.99)
	assert_false(brain._try_start_attack(target), "3.99 s: the stop point is in front, it waits")
	assert_eq(brain._pending, &"real", "and the attack stays pending")
	ch.flush(0.01)
	assert_true(brain._try_start_attack(target), "4.0 s: the window is over, today's rule")
	assert_eq(brain.phase, P.WINDUP)
	h.root.free()


func test_a_drone_already_on_the_rear_side_starts_at_once_and_a_boost_still_running_does_not_wait() -> void:
	var h := _harness("open_space")
	h.player.velocity = _TURNED_BACK
	var drone := _spawn(h, MID + Vector2(CONFIG.orbit_radius - 1.0, 0.0))  # behind the player
	var brain := _brain(drone)
	_tick(drone)
	var ch := SquadComms.new()
	ch.boost_direction = Vector2.RIGHT
	ch.boost_ended_at = 0.0
	brain.comms = ch
	brain._pending = &"real"
	assert_true(brain._try_start_attack(TargetInfo.player(get_tree())), "on the rear side: no wait")
	h.root.free()
	# A boost that has not ended is no turn-back.
	var h2 := _harness("open_space")
	h2.player.velocity = _TURNED_BACK
	var drone2 := _spawn(h2, MID + Vector2(-CONFIG.orbit_radius + 1.0, 0.0))
	var brain2 := _brain(drone2)
	_tick(drone2)
	var ch2 := SquadComms.new()
	ch2.boost_direction = Vector2.RIGHT
	ch2.boost_ended_at = 0.0
	ch2.player_boosting = true
	brain2.comms = ch2
	brain2._pending = &"real"
	assert_true(brain2._try_start_attack(TargetInfo.player(get_tree())), "boosting again: today's rule")
	h2.root.free()


func test_the_wait_never_changes_a_windup_in_progress() -> void:
	var h := _harness("open_space")
	h.player.velocity = _TURNED_BACK
	var drone := _spawn(h, MID + Vector2(-CONFIG.orbit_radius + 1.0, 0.0))
	var brain := _brain(drone)
	var ch := SquadComms.new()
	ch.boost_direction = Vector2.RIGHT
	ch.boost_ended_at = 0.0
	brain.comms = ch
	_tick(drone)
	brain.enter_phase(P.WINDUP)
	for _i in 10:
		_tick(drone)
		ch.flush(DT)
	assert_eq(brain.phase, P.WINDUP, "a committed WINDUP runs on")
	h.root.free()


## Differential: with no other member a quiet channel changes nothing the drone does.
func test_a_quiet_channel_leaves_the_razor_bit_identical() -> void:
	var traces: Array[int] = []
	for with_channel in [false, true]:
		var h := _harness("open_space")
		var drone := _orbiter(h, 7, 1.3)
		var brain := _brain(drone)
		var ch: SquadComms = null
		if with_channel:
			ch = SquadComms.new()
			brain.comms = ch
		var trace := PackedStringArray()
		for _i in 900:
			_tick(drone)
			if ch != null:
				ch.flush(DT)
			trace.append("%d %s" % [brain.phase, drone.global_position])
		traces.append("\n".join(trace).hash())
		h.root.free()
	assert_eq(traces[0], traces[1])


# ── Size and hit area (Phase 17 t11; epic plan docs/plans/cmug256vl006dm52w4lr1k3yt/3-plan.md §2.11) ───────────────────────────
# The drone is drawn at its class (44-48 px long), so shots at its wings count: the hurtbox has its own radius-18 circle. The body
# and contact circles stay at 12.5 px, so it is no harder to dodge.

const _EDGE: GDScript = preload("res://scripts/lib/sprite_edge.gd")
const _PLAYER_BULLET: PackedScene = preload("res://assault/scenes/projectiles/bullets/bullet.tscn")


func _effective_radius(shape_node: CollisionShape2D) -> float:
	return (shape_node.shape as CircleShape2D).radius * shape_node.scale.x


## How often a real player bullet flying straight up, [param offset] px right of the drone's centre, hits its hurtbox.
func _player_bullet_hits(offset: float) -> int:
	_clock = SCALED_CLOCK.new()
	var h := _harness("open_space")
	var at := MID + Vector2(0, -300)
	var drone := _spawn(h, at)
	var hits: Array[int] = []
	(drone.get_node("HurtBox") as HurtBox).received_damage.connect(func(damage: int) -> void: hits.append(damage))
	var bullet := _PLAYER_BULLET.instantiate() as Bullet
	bullet.position = at + Vector2(offset, 60.0)
	h.root.add_child(bullet)
	for _i in 12:
		await get_tree().physics_frame
	if is_instance_valid(bullet):
		assert_lt(bullet.global_position.y, at.y - 30.0, "the bullet flew right past the drone")
		bullet.free()
	return hits.size()


func test_the_drone_is_drawn_at_the_size_of_its_class() -> void:
	var drone := SCENE.instantiate() as RazorDrone
	autofree(drone)
	var sprite := drone.get_node("Sprite2D") as Sprite2D
	var drawn: Vector2 = Vector2(_EDGE.drawn_size(sprite.texture.get_image())) * sprite.scale.abs() * drone.scale.abs()
	assert_eq(sprite.texture.get_size(), Vector2(48, 48), "the canvas did not change")
	assert_between(maxf(drawn.x, drawn.y), 44.0, 48.0, "the longest drawn side")
	assert_gte(drawn.x, 34.0, "the drawn width")


func test_the_hurtbox_has_its_own_circle_and_the_body_and_contact_keep_theirs() -> void:
	var drone := SCENE.instantiate() as RazorDrone
	autofree(drone)
	var body := drone.get_node("CollisionShape2D") as CollisionShape2D
	var hurt := drone.get_node("HurtBox/CollisionShape2D") as CollisionShape2D
	var contact := drone.get_node("ContactHitBox/CollisionShape2D") as CollisionShape2D
	assert_almost_eq(_effective_radius(hurt), 18.0, 0.001, "hurtbox")
	assert_almost_eq(_effective_radius(body), 12.5, 0.001, "body")
	assert_almost_eq(_effective_radius(contact), 12.5, 0.001, "contact")
	assert_ne(hurt.shape, body.shape, "the hurtbox does not share the body's shape resource")


func test_a_player_bullet_18_px_off_centre_hits_the_wing() -> void:
	assert_eq(await _player_bullet_hits(18.0), 1)


func test_a_player_bullet_22_px_off_centre_misses() -> void:
	assert_eq(await _player_bullet_hits(22.0), 0)
