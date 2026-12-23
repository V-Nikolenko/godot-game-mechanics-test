## INTENT tests for Phase 15 t12 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.13): the Swarm Drone's and Razor Drone's `dash` and the
## Ram Corvette's `charge`. A dash is an `ends_route` action that takes over motion: a telegraph (light CHARGING, the ship keeps its route and
## turns toward the aim), then it LOCKS `dir = (aim_point(lead) - position).normalized()` and flies straight along it at `speed` for `seconds`,
## then hands back to the follower's end rule along `dir`. No later cue fires.
##
## Hand-ticked at dt = 1/64 on real scenes with a `RouteFollower` whose physics is off, in an Assault harness (an `ArenaCamera`, a player stub).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SWARM_PATH := "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn"
const RAZOR_PATH := "res://assault/scenes/enemies/razor_drone/razor_drone.tscn"
const RAM_PATH := "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn"
const DT := 1.0 / 64.0
const EPS := 1e-6

## Loaded per use, not preloaded: a scene preloaded into a test script's constants stays open at exit when the file runs alone (README: leak trap).
var SWARM: PackedScene = null
var RAZOR: PackedScene = null
var RAM: PackedScene = null


func before_each() -> void:
	SWARM = load(SWARM_PATH)
	RAZOR = load(RAZOR_PATH)
	RAM = load(RAM_PATH)


func after_each() -> void:
	SWARM = null
	RAZOR = null
	RAM = null


# --- fixtures ------------------------------------------------------------------------------------------------------------

func _world() -> RefCounted:
	var h: RefCounted = HARNESS.assault()
	add_child_autofree(h.root)
	h.player.global_position = Vector2(640.0, 600.0)
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	return h


func _cue(action: StringName, time: float, params: Dictionary = {}) -> RouteCue:
	var c := RouteCue.new()
	c.time = time
	c.action = action
	c.params = params
	return c


## A 10 s straight route at `y` (view pixels), left to right, carrying `cues`.
func _route(y: float, cues: Array) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(Vector2(200.0, y))
	c.add_point(Vector2(1000.0, y))
	r.curve = c
	r.speed = 80.0
	r.cues.assign(cues)
	return r


func _ship(h: RefCounted, scene: PackedScene, route: EnemyRoute) -> BaseEnemy:
	var e := scene.instantiate() as BaseEnemy
	var f := RouteFollower.new()
	f.route = route
	e.add_child(f)
	h.root.add_child(e)
	f.set_physics_process(false)
	return e


func _follower(e: Node) -> RouteFollower:
	for c in e.get_children():
		if c is RouteFollower:
			return c
	return null


## Ticks until the dash locks (or `max_ticks`); returns the position the ship had when it locked and the aim it should have used, computed
## by the test from the player's state on that same tick. `{}` if it never locked.
func _until_lock(h: RefCounted, e: BaseEnemy, max_ticks := 400) -> Dictionary:
	var f := _follower(e)
	var a := f.actions() as RouteDash
	for _i in max_ticks:
		var before := e.global_position
		f._physics_process(DT)
		if a.locked:
			var lock_pos := e.global_position - a.dir * a.speed * DT
			return {"lock_pos": lock_pos, "before": before, "player": h.player.global_position, "velocity": h.player.velocity,
					"dir": a.dir, "lead": a.lead}
	return {}


func _angle_between(a: Vector2, b: Vector2) -> float:
	return rad_to_deg(absf(a.angle_to(b)))


# --- Swarm Drone ------------------------------------------------------------------------------------------------------------

func test_a_dash_locks_its_direction_at_telegraph_end_and_keeps_it() -> void:
	var h := _world()
	var e := _ship(h, SWARM, _route(150.0, [_cue(&"dash", 0.5, {"lead": 0.0})]))
	var f := _follower(e)
	var a := f.actions() as RouteDash
	var lock := _until_lock(h, e)
	assert_false(lock.is_empty(), "the dash locked")
	assert_almost_eq(f.route_time() - 0.5, 0.3, 2.0 * DT, "the lock comes one telegraph after the cue")
	var want := ((h.player.global_position as Vector2) - (lock["lock_pos"] as Vector2)).normalized()
	assert_lt(_angle_between(lock["dir"], want), 0.01, "aimed at the player when it locked")
	var locked_dir: Vector2 = a.dir
	# The player runs away after the lock: the flight must not bend.
	var last := e.global_position
	for i in 20:
		h.player.global_position += Vector2(-12.0, 7.0)
		f._physics_process(DT)
		var step := e.global_position - last
		last = e.global_position
		assert_lt(_angle_between(step, locked_dir), 0.01, "tick %d flies along the locked direction" % i)
		assert_almost_eq(step.length(), a.speed * DT, 0.001, "at the dash speed")
	assert_eq(a.dir, locked_dir, "the locked direction never changes")


func test_a_dash_faces_along_its_flight_and_lights_charging_commit_then_armed() -> void:
	var h := _world()
	var e := _ship(h, SWARM, _route(150.0, [_cue(&"dash", 0.5)]))
	var f := _follower(e)
	var light := e.get_node("StateLight") as StateLight
	var seen: Array = []
	for _i in int(1.2 / DT):
		f._physics_process(DT)
		if seen.is_empty() or seen[-1] != light.get_state():
			seen.append(light.get_state())
	assert_eq(seen, [StateLight.State.ARMED, StateLight.State.CHARGING, StateLight.State.COMMIT, StateLight.State.ARMED],
			"armed (suspended), the telegraph, the lock, then the flight")
	var a := f.actions() as RouteDash
	var nose := Vector2.RIGHT.rotated(e.rotation + EnemyMover.sprite_forward_angle_of(e))
	assert_gt(nose.dot(a.dir), 0.9999, "the hull faces along the locked direction")


# --- the lock's white light (Phase 17 t3) -------------------------------------------------------------------------------

## The light after every follower tick from the lock on, until the dash ends or `max_ticks` run out.
func _lights_from_the_lock(e: BaseEnemy, max_ticks := 400) -> Array[int]:
	var f := _follower(e)
	var a := f.actions() as RouteDash
	var light := e.get_node("StateLight") as StateLight
	var out: Array[int] = []
	for _i in max_ticks:
		f._physics_process(DT)
		if not a.locked:
			assert_ne(light.get_state(), StateLight.State.COMMIT, "no white before the lock")
			continue
		if not a.busy():
			break
		out.append(light.get_state())
	return out


func test_swarm_and_razor_show_white_for_015_s_from_the_lock_tick_then_red() -> void:
	for scene: PackedScene in [SWARM, RAZOR]:
		var h := _world()
		var e := _ship(h, scene, _route(150.0, [_cue(&"dash", 0.5)]))
		var lights := _lights_from_the_lock(e)
		var white := ceili(0.15 / DT)
		assert_gt(lights.size(), white + 5, "%s: the flight outlasts the white" % e.name)
		for i in lights.size():
			var want := StateLight.State.COMMIT if i + 1 < white else StateLight.State.ARMED
			assert_eq(lights[i], want, "%s: flight tick %d" % [e.name, i + 1])
		h.root.get_parent().remove_child(h.root)
		h.root.queue_free()


func test_a_ram_charge_stays_white_from_the_lock_to_its_end() -> void:
	var h := _world()
	var e := _ship(h, RAM, _route(150.0, [_cue(&"charge", 0.5)]))
	var lights := _lights_from_the_lock(e)
	assert_gt(lights.size(), 10, "the charge flew")
	assert_eq(lights.count(StateLight.State.COMMIT), lights.size(), "white on every tick of the charge")


func test_a_dash_cut_inside_its_white_window_drops_to_red() -> void:
	var h := _world()
	var e := _ship(h, SWARM, _route(150.0, [_cue(&"dash", 0.5)]))
	var f := _follower(e)
	var light := e.get_node("StateLight") as StateLight
	_until_lock(h, e)
	assert_eq(light.get_state(), StateLight.State.COMMIT, "precondition: white at the lock")
	e.apply_emp(0.25, null)
	f._physics_process(DT)
	assert_eq(light.get_state(), StateLight.State.ARMED, "a stopped ship is not left white")


func test_with_lead_a_player_moving_sideways_is_aimed_at_its_predicted_point() -> void:
	var h := _world()
	h.player.velocity = Vector2(300.0, 0.0)
	var e := _ship(h, SWARM, _route(150.0, [_cue(&"dash", 0.5)]))
	var cfg := (e as SwarmDrone).config
	var lock := _until_lock(h, e)
	assert_false(lock.is_empty())
	assert_almost_eq(lock["lead"] as float, cfg.route_dash_lead, EPS, "the default lead is the config's")
	var aim := (h.player.global_position as Vector2) + (h.player.velocity as Vector2) * cfg.route_dash_lead
	var want := (aim - (lock["lock_pos"] as Vector2)).normalized()
	assert_lt(_angle_between(lock["dir"], want), 1.0, "within 1 degree of aim_point(lead) at the lock")
	var plain := ((h.player.global_position as Vector2) - (lock["lock_pos"] as Vector2)).normalized()
	assert_gt(_angle_between(want, plain), 5.0, "control: the lead really moves the aim")


func test_with_lead_a_player_moving_diagonally_is_aimed_at_its_predicted_point() -> void:
	var h := _world()
	h.player.velocity = Vector2(212.0, 212.0)
	var e := _ship(h, SWARM, _route(150.0, [_cue(&"dash", 0.5, {"lead": 0.6})]))
	var lock := _until_lock(h, e)
	assert_false(lock.is_empty())
	var aim := (h.player.global_position as Vector2) + (h.player.velocity as Vector2) * 0.6
	var want := (aim - (lock["lock_pos"] as Vector2)).normalized()
	assert_lt(_angle_between(lock["dir"], want), 1.0, "within 1 degree of aim_point(0.6)")


func test_the_ship_is_freed_by_the_end_rule_after_the_dash() -> void:
	var h := _world()
	h.player.global_position = Vector2(100.0, 700.0)
	var e := _ship(h, SWARM, _route(150.0, [_cue(&"dash", 0.5)]))
	var f := _follower(e)
	var freed_at := -1.0
	for _i in int(8.0 / DT):
		if e.is_queued_for_deletion():
			break
		f._physics_process(DT)
		if e.is_queued_for_deletion():
			freed_at = f.route_time()
	assert_true(e.is_queued_for_deletion(), "the ship was freed")
	assert_gt(freed_at, 0.5 + 0.3, "not before the telegraph is over")
	assert_lt(freed_at, 0.5 + 0.3 + 1.6 + 3.0, "within the dash plus the end rule's overrun")


func test_the_route_finishes_at_the_dash_end_and_hands_back_along_the_locked_direction() -> void:
	var h := _world()
	h.player.global_position = Vector2(640.0, 330.0)
	var e := _ship(h, SWARM, _route(150.0, [_cue(&"dash", 0.5, {"seconds": 0.4})]))
	var f := _follower(e)
	var finished := [0]
	f.route_finished.connect(func() -> void: finished[0] += 1)
	var a := f.actions() as RouteDash
	_until_lock(h, e)
	var dir: Vector2 = a.dir
	for _i in int(0.6 / DT):
		f._physics_process(DT)
	assert_eq(finished[0], 1, "route_finished once, from the dash")
	assert_true(f.is_exiting() or e.is_queued_for_deletion(), "the end rule has taken over")
	if f.is_exiting():
		var p := e.global_position
		f._physics_process(DT)
		assert_lt(_angle_between(e.global_position - p, dir), 0.01, "it keeps the locked heading")


func test_cues_after_a_dash_never_fire() -> void:
	var h := _world()
	var e := _ship(h, SWARM, _route(150.0, [_cue(&"dash", 0.5), _cue(&"wait", 1.0), _cue(&"light", 2.0, {"state": "OFF"})]))
	var f := _follower(e)
	var fired: Array[int] = []
	f.cue_fired.connect(func(i: int) -> void: fired.append(i))
	for _i in int(6.0 / DT):
		if e.is_queued_for_deletion():
			break
		f._physics_process(DT)
	assert_eq(fired, [0] as Array[int], "only the dash cue fired")


func test_a_second_dash_cue_while_one_runs_is_refused() -> void:
	var h := _world()
	var e := _ship(h, SWARM, _route(150.0, []))
	var f := _follower(e)
	f._physics_process(DT)
	var a := f.actions() as RouteDash
	assert_true(a.start(&"dash", {}))
	assert_false(a.start(&"dash", {}), "one dash at a time")
	assert_true(a.busy())


func test_the_route_end_does_not_cut_a_dash_short() -> void:
	var h := _world()
	# A 0.25 s route: it would end during the telegraph.
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(Vector2(300.0, 150.0))
	c.add_point(Vector2(320.0, 150.0))
	r.curve = c
	r.speed = 80.0
	r.cues.assign([_cue(&"dash", 0.0)])
	var e := _ship(h, SWARM, r)
	var f := _follower(e)
	var a := f.actions() as RouteDash
	for _i in int(0.5 / DT):
		f._physics_process(DT)
	assert_false(f.is_exiting(), "the route's own end did not end the route")
	assert_true(a.locked, "the dash went on to its lock")
	assert_false(e.is_queued_for_deletion())


func test_an_emp_after_the_lock_hands_back_along_the_locked_direction() -> void:
	var h := _world()
	var e := _ship(h, SWARM, _route(150.0, [_cue(&"dash", 0.5)]))
	var f := _follower(e)
	var a := f.actions() as RouteDash
	_until_lock(h, e)
	for _i in 4:
		f._physics_process(DT)
	var dir: Vector2 = a.dir
	e.apply_emp(0.25, null)
	f._physics_process(DT)
	assert_true(f.is_exiting() or e.is_queued_for_deletion(), "the EMP cancelled the flight into the end rule")
	assert_false(a.busy(), "the action is over")
	var held := e.global_position
	f._physics_process(DT)
	assert_eq(e.global_position, held, "held through the window")
	for _i in 30:
		f._physics_process(DT)
	assert_lt(_angle_between(e.global_position - held, dir), 0.01, "after the window it carries on along the locked direction")


func test_an_emp_before_the_lock_drops_the_dash_and_the_ship_rejoins_its_route() -> void:
	var h := _world()
	var e := _ship(h, SWARM, _route(150.0, [_cue(&"dash", 0.5)]))
	var f := _follower(e)
	var a := f.actions() as RouteDash
	for _i in int(0.6 / DT):
		f._physics_process(DT)
	assert_true(a.busy() and not a.locked, "in the telegraph")
	e.apply_emp(0.2, null)
	f._physics_process(DT)
	assert_false(a.busy(), "the telegraph was dropped")
	for _i in int(1.0 / DT):
		f._physics_process(DT)
	assert_false(a.locked, "never retried")
	var sample := f.origin() + f.timeline().sample(f.route_time()).position
	assert_lt(e.global_position.distance_to(sample), 0.01, "back on the route")


func test_the_swarm_dash_is_deterministic() -> void:
	var one := _swarm_trace()
	var two := _swarm_trace()
	assert_gt(one.size(), 100, "the trace is not empty")
	assert_eq(one, two, "two runs produce the same positions and rotations")


func _swarm_trace() -> Array:
	var h := _world()
	h.player.velocity = Vector2(120.0, -40.0)
	var e := _ship(h, SWARM, _route(150.0, [_cue(&"dash", 0.5)]))
	var f := _follower(e)
	var out: Array = []
	for i in int(2.5 / DT):
		if e.is_queued_for_deletion():
			break
		h.player.global_position += (h.player.velocity as Vector2) * DT
		f._physics_process(DT)
		out.append([e.global_position, e.rotation])
	h.root.get_parent().remove_child(h.root)  # out of the tree now: a second world must not see this player
	h.root.queue_free()
	return out


func test_swarm_describe_is_static_and_ends_the_route() -> void:
	var d: Dictionary = RouteActions.describe_scene(SWARM)[&"dash"]
	var cfg := load("res://assault/scenes/enemies/swarm_drone/swarm_drone_config.tres") as SwarmDroneConfig
	assert_true(d["ends_route"])
	assert_almost_eq(d["duration"] as float, cfg.route_dash_telegraph + cfg.route_dash_seconds, EPS)
	assert_eq(d["params"]["speed"], cfg.route_dash_speed)


# --- Razor Drone ------------------------------------------------------------------------------------------------------------

func _live_rounds(h: RefCounted) -> Array[EnemyBullet]:
	var out: Array[EnemyBullet] = []
	for c in h.root.get_children():
		if c is EnemyBullet and (c as EnemyBullet).visible:
			out.append(c)
	return out


func test_the_razor_dash_uses_its_config_and_pulses_right_after_it() -> void:
	var h := _world()
	var e := _ship(h, RAZOR, _route(150.0, [_cue(&"dash", 0.5)]))
	var cfg := (e as RazorDrone).config
	var f := _follower(e)
	var a := f.actions() as RouteDash
	assert_eq(_live_rounds(h).size(), 0)
	var end_time := -1.0
	for _i in int(4.0 / DT):
		f._physics_process(DT)
		if end_time < 0.0 and not a.busy() and a.locked:
			end_time = f.route_time()
		if end_time >= 0.0:
			break
	assert_almost_eq(a.speed, cfg.dash_speed, EPS)
	assert_almost_eq(a.seconds, cfg.max_dash_seconds, EPS)
	assert_almost_eq(a.telegraph, cfg.windup_seconds, EPS)
	assert_almost_eq(end_time - 0.5, cfg.windup_seconds + cfg.max_dash_seconds, 2.0 * DT, "the dash lasts telegraph + seconds")
	var rounds := _live_rounds(h)
	assert_eq(rounds.size(), 3, "a three-round pulse on the dash's last tick")
	for b in rounds:
		assert_eq((b.get_node("HitBox") as HitBox).damage, cfg.pulse_damage)
		assert_eq(b.speed, cfg.pulse_speed)
	# Symmetric about the line to the player, 12 degrees across.
	var to := ((h.player.global_position as Vector2) - e.global_position).normalized()
	var dirs: Array[Vector2] = []
	for b in rounds:
		dirs.append(Vector2.from_angle(b.rotation + PI / 2.0))
	assert_almost_eq(_angle_between(dirs[0], dirs[2]), 12.0, 0.05, "12 degrees across")
	assert_lt(_angle_between(dirs[1], to), 0.5, "the middle round at the player")


func test_a_razor_pulse_is_skipped_when_the_hull_is_out_of_view() -> void:
	var h := _world()
	h.player.global_position = Vector2(100.0, 700.0)
	var e := _ship(h, RAZOR, _route(-300.0, [_cue(&"dash", 0.5, {"speed": 300.0, "seconds": 0.2})]))
	var f := _follower(e)
	for _i in int(2.0 / DT):
		if e.is_queued_for_deletion():
			break
		f._physics_process(DT)
	assert_eq(_live_rounds(h).size(), 0, "no round leaves a hull outside the view")


func test_a_standalone_pulse_cue_fires_a_fixed_fan() -> void:
	var h := _world()
	var e := _ship(h, RAZOR, _route(150.0, [_cue(&"pulse", 0.5, {"count": 2, "spread": 20.0})]))
	var f := _follower(e)
	for _i in int(0.7 / DT):
		f._physics_process(DT)
	assert_eq(_live_rounds(h).size(), 2)
	var d: Dictionary = RouteActions.describe_scene(RAZOR)[&"pulse"]
	assert_true(d["fires"])
	assert_false(d["ends_route"])


func test_an_emp_cut_razor_dash_fires_no_pulse() -> void:
	var h := _world()
	var e := _ship(h, RAZOR, _route(150.0, [_cue(&"dash", 0.5)]))
	var f := _follower(e)
	_until_lock(h, e)
	e.apply_emp(0.3, null)
	for _i in 4:
		f._physics_process(DT)
	assert_eq(_live_rounds(h).size(), 0, "a dash cut by an EMP releases nothing")


# --- Ram Corvette -----------------------------------------------------------------------------------------------------------

func _ram_lead(cfg: RamCorvetteConfig, distance: float) -> float:
	return Steering.clamped_lead_time(distance, cfg.charge_speed, cfg.lead_min, cfg.lead_max)


func test_the_ram_charges_at_where_a_sideways_player_is_heading() -> void:
	var h := _world()
	h.player.velocity = Vector2(300.0, 0.0)
	var e := _ship(h, RAM, _route(150.0, [_cue(&"charge", 0.5)]))
	var cfg := (e as RamCorvette).config
	var lock := _until_lock(h, e)
	assert_false(lock.is_empty())
	var p: Vector2 = h.player.global_position
	var lead := _ram_lead(cfg, (lock["lock_pos"] as Vector2).distance_to(p))
	var want := ((p + (h.player.velocity as Vector2) * lead) - (lock["lock_pos"] as Vector2)).normalized()
	assert_lt(_angle_between(lock["dir"], want), 1.0, "within 1 degree of aim_point(lead) at the lock")
	var plain := (p - (lock["lock_pos"] as Vector2)).normalized()
	assert_gt(_angle_between(want, plain), 3.0, "control: the lead moves the aim")


func test_the_ram_charges_at_where_a_diagonal_player_is_heading() -> void:
	var h := _world()
	h.player.velocity = Vector2(212.0, 212.0)
	h.player.global_position = Vector2(500.0, 450.0)
	var e := _ship(h, RAM, _route(150.0, [_cue(&"charge", 0.5)]))
	var cfg := (e as RamCorvette).config
	var lock := _until_lock(h, e)
	var p: Vector2 = h.player.global_position
	var lead := _ram_lead(cfg, (lock["lock_pos"] as Vector2).distance_to(p))
	var want := ((p + (h.player.velocity as Vector2) * lead) - (lock["lock_pos"] as Vector2)).normalized()
	assert_lt(_angle_between(lock["dir"], want), 1.0, "within 1 degree of aim_point(lead) at the lock")


func test_the_ram_uses_the_config_numbers_and_the_charge_keeps_its_direction() -> void:
	var h := _world()
	var e := _ship(h, RAM, _route(150.0, [_cue(&"charge", 0.5)]))
	var cfg := (e as RamCorvette).config
	var f := _follower(e)
	var a := f.actions() as RouteDash
	_until_lock(h, e)
	assert_almost_eq(a.telegraph, cfg.wind_up_seconds, EPS)
	assert_almost_eq(a.speed, cfg.charge_speed, EPS)
	assert_almost_eq(a.seconds, cfg.charge_max_time, EPS)
	var dir: Vector2 = a.dir
	var last := e.global_position
	for _i in 10:
		h.player.global_position += Vector2(30.0, -10.0)
		f._physics_process(DT)
		assert_lt(_angle_between(e.global_position - last, dir), 0.01)
		last = e.global_position


func test_the_plates_glow_across_the_telegraph_and_the_contact_is_the_configs_during_the_charge() -> void:
	var h := _world()
	var e := _ship(h, RAM, _route(150.0, [_cue(&"charge", 0.5)])) as RamCorvette
	var cfg := e.config
	var f := _follower(e)
	var plate := e.get_node("Plates/PlateFront") as ArmorPlate
	var glows: Array[float] = []
	var locked_tick := -1
	var a := f.actions() as RouteDash
	for i in int(1.5 / DT):
		f._physics_process(DT)
		glows.append(plate.sprite.modulate.b)
		if a.locked and locked_tick < 0:
			locked_tick = i
	assert_gt(locked_tick, 0, "it locked")
	# Blue falls as the glow rises (white -> warm yellow).
	assert_lt(glows[locked_tick], glows[int(0.5 / DT)], "the glow rose through the telegraph")
	assert_almost_eq(glows[locked_tick + 2], glows[locked_tick], 0.001, "and stays lit through the charge")
	assert_true(e.contact_profile.is_armed(), "the ARMOR contact is armed on the charge")
	assert_eq(e.contact_hit_box.damage, cfg.collision_damage, "and deals the config's contact damage")


func test_ram_charge_ends_the_route_and_ends_dark() -> void:
	var h := _world()
	var e := _ship(h, RAM, _route(150.0, [_cue(&"charge", 0.5), _cue(&"wait", 3.0)]))
	var f := _follower(e)
	var fired: Array[int] = []
	f.cue_fired.connect(func(i: int) -> void: fired.append(i))
	for _i in int(8.0 / DT):
		if e.is_queued_for_deletion():
			break
		f._physics_process(DT)
	assert_true(e.is_queued_for_deletion(), "freed by the end rule")
	assert_eq(fired, [0] as Array[int], "no cue after the charge")


func test_the_ram_charge_is_deterministic() -> void:
	var one := _ram_trace()
	var two := _ram_trace()
	assert_gt(one.size(), 100)
	assert_eq(one, two)


func _ram_trace() -> Array:
	var h := _world()
	h.player.velocity = Vector2(-150.0, 90.0)
	var e := _ship(h, RAM, _route(150.0, [_cue(&"charge", 0.5)]))
	var f := _follower(e)
	var out: Array = []
	for _i in int(3.0 / DT):
		if e.is_queued_for_deletion():
			break
		h.player.global_position += (h.player.velocity as Vector2) * DT
		f._physics_process(DT)
		out.append([e.global_position, e.rotation])
	h.root.get_parent().remove_child(h.root)  # out of the tree now: a second world must not see this player
	h.root.queue_free()
	return out


func test_ram_describe_reads_the_config() -> void:
	var d: Dictionary = RouteActions.describe_scene(RAM)[&"charge"]
	var cfg := load("res://assault/scenes/enemies/ram_corvette/ram_corvette_config.tres") as RamCorvetteConfig
	assert_true(d["ends_route"])
	assert_almost_eq(d["duration"] as float, cfg.wind_up_seconds + cfg.charge_max_time, EPS)
	assert_eq(RouteActions.script_for_scene(RAM).resource_path.get_file(), "ram_corvette_route_actions.gd")
	assert_eq(RouteActions.script_for_scene(SWARM).resource_path.get_file(), "swarm_drone_route_actions.gd")
	assert_eq(RouteActions.script_for_scene(RAZOR).resource_path.get_file(), "razor_drone_route_actions.gd")


func test_there_is_no_rail_fallback_left_on_the_three_families() -> void:
	for path in ["res://assault/scenes/enemies/swarm_drone/", "res://assault/scenes/enemies/razor_drone/", "res://assault/scenes/enemies/ram_corvette/"]:
		for file in DirAccess.get_files_at(path):
			if not (file.ends_with(".gd") or file.ends_with(".tres")):
				continue
			assert_false(FileAccess.get_file_as_string(path + file).contains("rail_"), "no rail_* field in %s%s" % [path, file])
