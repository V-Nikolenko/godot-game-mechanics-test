## INTENT tests for Phase 15 t16 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.17; task plan
## docs/plans/cmxw5vw4h003jpk2xb1sj6rxn/3-plan.md): the Twin-Laser Drone's `beam_on` / `beam_off` and the Laser Tender's `launch_pair`
## route actions. `beam_on` lights the pair's TWIN beam between the two live drones (it hurts a player stub crossing it once lit, never
## in its telegraph), `beam_off` fades it, a drone's death collapses it, an EMP, A's route end or a drone leaving the view ends it;
## a tender's `launch_pair` puts its drones on two launch routes flown from their cradles, forwards seeds, and the same player
## trajectory gives the same run.
##
## Hand-ticked at dt = 1/64 on the real scenes in an Assault harness (view (0, 0)-(1280, 720), camera physics off), every ship spawned
## through a real `WaveManager` (`spawn_now()`, so the follower's `wave_manager` and `live_spawn()` are production wiring) with its
## follower's physics off. Drone B's follower is ticked before drone A's, so A's beam reads B's position of the same tick.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const DRONE_PATH := "res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone.tscn"
const TENDER_PATH := "res://assault/scenes/enemies/laser_tender/laser_tender.tscn"
const DRONE_ACTIONS_PATH := "res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone_route_actions.gd"
const TENDER_ACTIONS_PATH := "res://assault/scenes/enemies/laser_tender/laser_tender_route_actions.gd"
const TWIN_BEAM_PATH := "res://assault/scenes/projectiles/enemy_beams/twin_beam.tscn"
const DT := 1.0 / 64.0
const EPS := 1e-6
const SEED := 4242
const LETHAL := 100000
const STUB_RADIUS := 14.0

const TELEGRAPH := EnemyBeam.Phase.TELEGRAPH
const ACTIVE := EnemyBeam.Phase.ACTIVE
const FADE := EnemyBeam.Phase.FADE
const OFF := EnemyBeam.Phase.OFF

## The pair's start points (view pixels = world here); both drift down at `DRIFT` px/s, so the endpoints move every tick.
const A0 := Vector2(400.0, 300.0)
const B0 := Vector2(720.0, 300.0)
const DRIFT := 20.0

var _wm: WaveManager
var _roots: Array[Node] = []
var _hits: Array = []
var _t := 0.0


func after_each() -> void:
	_roots.clear()


# --- fixtures ------------------------------------------------------------------------------------------------------------

func _world(player_at: Vector2 = Vector2(640.0, 660.0)) -> RefCounted:
	for r in _roots:
		if is_instance_valid(r):
			r.free()
	_roots.clear()
	var h: RefCounted = HARNESS.assault()
	add_child_autofree(h.root)
	_roots.append(h.root)
	h.player.global_position = player_at
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	_wm = WaveManager.new()
	_wm.enemy_container = h.root
	h.root.add_child(_wm)
	_wm.set_physics_process(false)
	_t = 0.0
	_hits = []
	return h


## The harness player made a beam target: a 14 px `HurtBox` with no physics layers; hits logged as the test clock.
func _arm_stub(h: RefCounted) -> void:
	var hb := HurtBox.new()
	hb.name = "HurtBox"
	hb.collision_layer = 0
	hb.collision_mask = 0
	var cs := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = STUB_RADIUS
	cs.shape = circle
	hb.add_child(cs)
	h.player.add_child(hb)
	hb.received_damage.connect(func(_damage: int) -> void: _hits.append(_t))


func _cue(time: float, action: StringName, params: Dictionary = {}) -> RouteCue:
	var c := RouteCue.new()
	c.time = time
	c.action = action
	c.params = params
	return c


## `from` to `from + delta` at `speed` px/s.
func _route(from: Vector2, delta: Vector2, speed: float, cues: Array = []) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(from)
	c.add_point(from + delta)
	r.curve = c
	r.speed = speed
	r.cues.assign(cues)
	return r


func _spawn(path: String, route: EnemyRoute, spawn_name: StringName = &"", launch_routes: Dictionary = {}) -> BaseEnemy:
	var d := {"ship": {"scene": load(path)}, "route": route, "rng_seed": SEED}
	if spawn_name != &"":
		d["spawn_name"] = spawn_name
	if not launch_routes.is_empty():
		d["launch_routes"] = launch_routes
	var e := _wm.spawn_now(d) as BaseEnemy
	assert_not_null(e, "spawned %s" % path)
	if e != null:
		_follower(e).set_physics_process(false)
	return e


func _follower(e: Node) -> RouteFollower:
	return e.get_node_or_null(^"RouteFollower") as RouteFollower


func _actions(e: Node) -> RouteActions:
	return _follower(e).actions() as RouteActions


func _live(n: Variant) -> bool:
	return is_instance_valid(n) and not (n as Node).is_queued_for_deletion()


## One test tick: every live ship's follower in `ships` order (B before A), then the clock.
func _tick(ships: Array) -> void:
	for s: Variant in ships:
		if _live(s):
			_follower(s)._physics_process(DT)
	_t += DT


## A and B, named "A" / "B", drifting down; A carries `cues`.
func _pair(cues: Array, b_route: EnemyRoute = null) -> Array:
	var b := _spawn(DRONE_PATH, b_route if b_route != null else _route(B0, Vector2(0.0, 200.0), DRIFT), &"B")
	var a := _spawn(DRONE_PATH, _route(A0, Vector2(0.0, 200.0), DRIFT, cues), &"A")
	return [b, a]


func _beam_of(a: Node) -> EnemyBeam:
	var rig := (_actions(a) as Object).call(&"rig") as TwinLaserPair
	return rig.beam if rig != null and is_instance_valid(rig.beam) else null


func _light(d: Node) -> int:
	return (d.call(&"state_light") as StateLight).get_state()


func _run_until(ships: Array, until: float, each: Callable = Callable()) -> void:
	while until - _t > EPS:
		_tick(ships)
		if each.is_valid():
			each.call()


func _ticks(seconds: float) -> int:
	return int(ceil(seconds / DT - 1e-6))


# --- resolution and describe -----------------------------------------------------------------------------------------------

func test_the_twin_drone_and_the_tender_resolve_their_route_actions_and_describe_them_statically() -> void:
	assert_eq(RouteActions.script_for_scene(load(DRONE_PATH)).resource_path, DRONE_ACTIONS_PATH)
	assert_eq(RouteActions.script_for_scene(load(TENDER_PATH)).resource_path, TENDER_ACTIONS_PATH)
	var drone := RouteActions.describe_scene(load(DRONE_PATH))
	var tender := RouteActions.describe_scene(load(TENDER_PATH))
	assert_true(drone.has(&"beam_on") and drone.has(&"beam_off") and drone.has(&"face_player"), "drone actions + generic ones")
	assert_true(tender.has(&"launch_pair") and tender.has(&"light"), "tender actions + generic ones")
	assert_eq((drone[&"beam_on"] as Dictionary)["params"], {"partner": &""})
	assert_eq((tender[&"launch_pair"] as Dictionary)["params"], {"route_a": &"", "route_b": &"", "beam_on": 1.0, "beam_off": 4.0})
	var telegraph: float = EnemyBeamScenes.export_of_scene(load(TWIN_BEAM_PATH), &"telegraph_seconds", -1.0)
	assert_gt(telegraph, 0.0, "the scene authors its telegraph")
	assert_almost_eq(float((drone[&"beam_on"] as Dictionary)["duration"]), telegraph, EPS, "beam_on lasts the scene's telegraph")
	assert_true(bool((drone[&"beam_on"] as Dictionary)["fires"]) and bool((tender[&"launch_pair"] as Dictionary)["fires"]),
			"both are fire actions for lint L6")


# --- the beam between two route drones ------------------------------------------------------------------------------------

func test_beam_on_lights_the_beam_between_the_live_drones_and_hurts_a_stub_crossing_it_only_once_lit() -> void:
	var h := _world()
	_arm_stub(h)
	var ships := _pair([_cue(0.25, &"beam_on", {"partner": &"B"}), _cue(2.6, &"beam_off")])
	var b: BaseEnemy = ships[0]
	var a: BaseEnemy = ships[1]
	var hp := [a.health.current_health, b.health.current_health]
	var phases: Array = []
	var telegraph_hits := [0]
	var lethal_ticks := [0]
	var seg_err := [0.0]
	var line_y := [0.0]
	_run_until(ships, 0.25)
	var beam := _beam_of(a)
	assert_not_null(beam, "beam_on bound a rig and has a beam")
	if beam == null:
		return
	assert_eq(beam.phase(), TELEGRAPH, "TELEGRAPH on the cue tick")
	assert_same((a as TwinLaserDrone).pair(), (b as TwinLaserDrone).pair(), "one rig for both drones")
	assert_same((a as TwinLaserDrone).pair().drone_a, a, "A is drone A")
	beam.phase_changed.connect(func(p: int) -> void: phases.append([p, _t]))
	_run_until(ships, 2.5, func() -> void:
		line_y[0] = a.global_position.y
		if beam.phase() == TELEGRAPH:
			h.player.global_position = Vector2(560.0, line_y[0])  # on the line: a telegraph never hurts
			telegraph_hits[0] = _hits.size()
		elif _t >= 1.4:
			h.player.global_position = Vector2(560.0, line_y[0] - 120.0 + (_t - 1.4) * 400.0)  # crossing down at 400 px/s
		else:
			h.player.global_position = Vector2(560.0, 660.0)
		if beam.is_lethal():
			lethal_ticks[0] += 1
			var seg: PackedVector2Array = beam.hit_segments()[0]
			seg_err[0] = maxf(seg_err[0], maxf(seg[0].distance_to(a.global_position), seg[1].distance_to(b.global_position))))
	assert_eq(telegraph_hits[0], 0, "a stub on the line takes nothing during the telegraph")
	assert_gt(lethal_ticks[0], 60, "the beam was lethal for most of ACTIVE (%d ticks)" % lethal_ticks[0])
	assert_lt(seg_err[0], 0.01, "every lethal tick the beam runs A -> B at their current positions")
	assert_gte(_hits.size(), 1, "the crossing stub is hit once the beam is lit")
	assert_eq(phases.size(), 1, "one phase change before beam_off: %s" % [phases])
	if phases.size() >= 1:
		assert_eq(phases[0][0], ACTIVE)
		assert_almost_eq(float(phases[0][1]), 0.25 + 0.8, 2.0 * DT + EPS, "ACTIVE 0.8 s after the cue (one tick of slack each end)")
	assert_eq([a.health.current_health, b.health.current_health], hp, "neither drone's health changes")


func test_beam_off_fades_the_beam_and_nothing_is_hit_after_it() -> void:
	var h := _world()
	_arm_stub(h)
	var ships := _pair([_cue(0.25, &"beam_on", {"partner": &"B"}), _cue(2.0, &"beam_off")])
	var b: BaseEnemy = ships[0]
	var a: BaseEnemy = ships[1]
	var lights: Dictionary = {}
	_run_until(ships, 2.0 - DT, func() -> void: lights[_light(a)] = true; lights[_light(b)] = true)
	assert_true(lights.has(StateLight.State.CHARGING) and lights.has(StateLight.State.ARMED), "both lights showed CHARGING then ARMED")
	var beam := _beam_of(a)
	assert_eq(beam.phase(), ACTIVE, "precondition: lit")
	_tick(ships)
	assert_eq(beam.phase(), FADE, "FADE on the beam_off tick")
	var hits_at_off := _hits.size()
	var fade_ticks := 0
	while beam.phase() == FADE and fade_ticks < 100:
		h.player.global_position = Vector2(560.0, a.global_position.y)  # on the old line
		_tick(ships)
		fade_ticks += 1
	assert_eq(beam.phase(), OFF, "OFF after the fade")
	assert_almost_eq(fade_ticks * DT, float(beam.fade_seconds), DT + EPS, "the scene's fade")
	for i in 20:
		h.player.global_position = Vector2(560.0, a.global_position.y)
		_tick(ships)
	assert_eq(_hits.size(), hits_at_off, "nothing is hit after beam_off")
	assert_eq([_light(a), _light(b)], [StateLight.State.OFF, StateLight.State.OFF], "both lights OFF")


func test_killing_drone_b_collapses_the_beam_which_fades_on_a_and_never_relights() -> void:
	var h := _world()
	_arm_stub(h)
	var ships := _pair([_cue(0.25, &"beam_on", {"partner": &"B"}), _cue(2.5, &"beam_on", {"partner": &"B"})])
	var b: BaseEnemy = ships[0]
	var a: BaseEnemy = ships[1]
	_run_until(ships, 1.5)
	var beam := _beam_of(a)
	assert_true(beam.is_lethal(), "precondition: lethal")
	var rig := (a as TwinLaserDrone).pair()
	b.hurt_box.received_damage.emit(LETHAL)
	assert_false(beam.is_lethal(), "not lethal before any further tick")
	assert_true(rig.is_broken(), "the rig broke")
	var phases: Array = []
	beam.phase_changed.connect(func(p: int) -> void: phases.append(p))
	_run_until(ships, 3.0)
	assert_eq(beam.phase(), OFF, "A's ticks faded it out")
	assert_false(phases.has(TELEGRAPH) or phases.has(ACTIVE), "the later beam_on cue was refused: never relit (%s)" % [phases])


func test_killing_drone_a_frees_the_beam_with_it() -> void:
	var h := _world()
	var ships := _pair([_cue(0.25, &"beam_on", {"partner": &"B"})])
	var a: BaseEnemy = ships[1]
	_run_until(ships, 1.5)
	var beam := _beam_of(a)
	assert_true(beam.is_lethal(), "precondition: lethal")
	a.hurt_box.received_damage.emit(LETHAL)
	assert_false(beam.is_lethal(), "not lethal on A's death")
	await get_tree().process_frame
	assert_false(is_instance_valid(beam), "freed with A")
	_run_until(ships, 2.0)
	assert_true(h.root.is_inside_tree(), "B keeps flying its route")


func test_refused_beam_on_starts_leave_no_lit_beam() -> void:
	# A missing name, a partner out of view, a cue on drone B, a beam_off with no beam: none lights anything.
	var h := _world()
	var off_view := _route(Vector2(720.0, -200.0), Vector2(0.0, 40.0), DRIFT)
	var b := _spawn(DRONE_PATH, off_view, &"B")
	var c := _spawn(DRONE_PATH, _route(Vector2(900.0, 300.0), Vector2(0.0, 40.0), DRIFT, [_cue(0.5, &"beam_on", {"partner": &"A"})]), &"C")
	var a := _spawn(DRONE_PATH, _route(A0, Vector2(0.0, 40.0), DRIFT, [
		_cue(0.1, &"beam_off"),
		_cue(0.2, &"beam_on", {"partner": &"NOBODY"}),
		_cue(0.3, &"beam_on", {"partner": &"B"}),
	]), &"A")
	var refused: Array = []
	for s: BaseEnemy in [a, c]:
		_follower(s).cue_fired.connect(func(i: int) -> void: refused.append([s.name, i, _actions(s).busy()]))
	_run_until([b, c, a], 0.4)
	assert_null((a as TwinLaserDrone).pair(), "no rig bound: missing name, then partner out of view")
	assert_eq(refused.size(), 3, "A's three cues fired")
	# Now pair A with C by a direct start, then C's own beam_on (C is drone B of that rig) is refused.
	var acts := _actions(a)
	assert_true(acts.start(&"beam_on", {"partner": &"C"}), "a valid partner in view is accepted")
	assert_eq(_beam_of(a).phase(), TELEGRAPH)
	assert_false(acts.start(&"beam_on", {"partner": &"C"}), "a second beam_on while lit is refused")
	assert_false(_actions(c).start(&"beam_on", {"partner": &"A"}), "drone B of the rig cannot drive it")
	assert_null((_actions(c) as Object).call(&"rig"), "C drives nothing")
	assert_false(_actions(c).start(&"beam_off", {}), "beam_off with no beam of its own is refused")


func test_an_emp_on_either_drone_ends_the_lit_beam_at_once() -> void:
	for who in ["A", "B"]:
		var h := _world()
		_arm_stub(h)
		var ships := _pair([_cue(0.25, &"beam_on", {"partner": &"B"})])
		var b: BaseEnemy = ships[0]
		var a: BaseEnemy = ships[1]
		_run_until(ships, 1.5)
		var beam := _beam_of(a)
		assert_true(beam.is_lethal(), "%s: precondition: lethal" % who)
		(a if who == "A" else b).apply_emp(2.0, null)
		_tick(ships)
		assert_eq(beam.phase(), OFF, "%s: OFF on the next tick" % who)
		assert_null(beam.hazard_info(), "%s: no laser wall left registered" % who)
		var hits := _hits.size()
		for i in _ticks(3.0):
			h.player.global_position = Vector2(560.0, a.global_position.y)
			_tick(ships)
		assert_eq(_hits.size(), hits, "%s: nothing hit afterwards" % who)
		assert_eq(beam.phase(), OFF, "%s: the cancelled cue is not retried" % who)


func test_a_route_end_while_lit_turns_the_beam_off_at_once() -> void:
	var h := _world()
	var b := _spawn(DRONE_PATH, _route(B0, Vector2(0.0, 200.0), DRIFT), &"B")
	# A's route ends at 1.5 s, in view (it overruns along its heading).
	var a := _spawn(DRONE_PATH, _route(A0, Vector2(0.0, 30.0), DRIFT, [_cue(0.25, &"beam_on", {"partner": &"B"})]), &"A")
	_run_until([b, a], 1.5 - DT)
	var beam := _beam_of(a)
	assert_eq(beam.phase(), ACTIVE, "precondition: lit")
	assert_not_null(beam.hazard_info(), "precondition: a laser wall while lit")
	_tick([b, a])
	assert_true(_follower(a).is_exiting(), "A's route ended in view")
	assert_eq(beam.phase(), OFF, "OFF on the route's last tick")
	assert_null(beam.hazard_info(), "no laser wall left")


func test_a_drone_leaving_the_view_while_lit_fades_the_beam() -> void:
	var h := _world()
	# B heads up and out of the view (its centre leaves y 0 at 2.0 s).
	var ships := _pair([_cue(0.25, &"beam_on", {"partner": &"B"})], _route(B0, Vector2(0.0, -600.0), 150.0))
	var b: BaseEnemy = ships[0]
	var a: BaseEnemy = ships[1]
	_run_until(ships, 1.5)
	var beam := _beam_of(a)
	assert_eq(beam.phase(), ACTIVE, "precondition: lit with B still in view")
	var faded_at := [-1.0]
	beam.phase_changed.connect(func(p: int) -> void:
		if p == FADE and faded_at[0] < 0.0:
			faded_at[0] = _t)
	var out_at := -1.0
	while _t < 2.5:
		_tick(ships)
		if out_at < 0.0 and b.global_position.y < 0.0:
			out_at = _t - DT
	assert_gt(out_at, 0.0, "B left the view")
	assert_almost_eq(faded_at[0], out_at, DT + EPS, "FADE on A's first tick with B out of view")
	assert_eq(beam.phase(), OFF, "then OFF")


func test_drone_b_own_cancel_never_touches_the_beam() -> void:
	var h := _world()
	var ships := _pair([_cue(0.25, &"beam_on", {"partner": &"B"})])
	var b: BaseEnemy = ships[0]
	var a: BaseEnemy = ships[1]
	_run_until(ships, 1.5)
	var beam := _beam_of(a)
	assert_eq(beam.phase(), ACTIVE, "precondition")
	_actions(b).cancel()
	_tick(ships)
	assert_eq(beam.phase(), ACTIVE, "still ACTIVE: only A's actions drive it")


# --- the tender's launch -------------------------------------------------------------------------------------------------

func _launch_routes() -> Dictionary:
	var left := _route(Vector2.ZERO, Vector2(-160.0, 420.0), 120.0)
	var right := _route(Vector2.ZERO, Vector2(170.0, 400.0), 110.0)
	return {&"Left": left, &"Right": right}


## A tender parked in view at (640, 150) with a `launch_pair` cue at 0.5 s. Returns [tender, launch tick time, cradle world positions].
func _tender_run(h: RefCounted, params: Dictionary, routes: Dictionary, record: Array = []) -> Array:
	var cue := _cue(0.5, &"launch_pair", params)
	var tender := _spawn(TENDER_PATH, _route(Vector2(640.0, 150.0), Vector2(0.0, 40.0), 1.0, [cue]), &"T", routes) as LaserTender
	var cradles: Array = []
	var launched_at := -1.0
	var drones: Array = []
	while _t < 4.0:
		h.player.global_position = Vector2(500.0 + _t * 60.0, 600.0)  # the scripted trajectory
		var before := tender.launches()
		_tick([tender] + drones)
		if tender.launches() > before:
			launched_at = _t
			drones = tender.launched_drones()
			for c: Marker2D in tender.cradles():
				cradles.append(c.global_position)
			for d: Node in drones:
				_follower(d).set_physics_process(false)
			drones = [drones[1], drones[0]]  # B ticks before A
		var row: Array = [_t]
		for d: Variant in drones:
			row.append((d as Node2D).global_position if _live(d) else null)
		var rig := tender.pair()
		row.append(rig.beam.phase() if rig != null and is_instance_valid(rig.beam) else -1)
		record.append(row)
	return [tender, launched_at, cradles]


func test_the_tender_launches_its_pair_onto_the_two_routes_from_its_cradles() -> void:
	var h := _world()
	var routes := _launch_routes()
	var record: Array = []
	var out := _tender_run(h, {"route_a": &"Left", "route_b": &"Right", "beam_on": 1.0, "beam_off": 2.5}, routes, record)
	var tender: LaserTender = out[0]
	assert_almost_eq(float(out[1]), 0.5, DT + EPS, "launched on the cue tick")
	assert_eq(tender.launches(), 1)
	assert_eq(tender.docked_count(), 0, "the cradles are empty")
	var drones := tender.launched_drones()
	assert_eq(drones.size(), 2, "two drones")
	if drones.size() != 2:
		return
	var rig := tender.pair()
	assert_same(rig.drone_a, drones[0], "the CradleL drone is A")
	assert_same(rig.controller, tender, "the tender controls the rig")
	assert_true(tender.is_in_group(rig.owner_group), "the tender is in the owner group: the beam never hurts it")
	assert_false(rig.is_broken(), "the pair survived the launch (drones suspended before the bind)")
	for i in 2:
		var d: TwinLaserDrone = drones[i]
		var f := _follower(d)
		assert_eq(d.get_parent(), tender.get_parent(), "drone %d is the tender's sibling" % i)
		assert_true(d.is_ai_suspended() and d.is_route_driven(), "drone %d is route-driven" % i)
		assert_eq(f.origin_override, out[2][i], "drone %d flies from its cradle's world position at launch" % i)
		var expect := WaveManager.member_seed(SEED, i)
		assert_eq(d.brain().rng_seed, expect, "drone %d seed forwarded from the tender's" % i)
		var route: EnemyRoute = routes[&"Left" if i == 0 else &"Right"]
		var tl := RouteTimeline.new(route)
		var worst := 0.0
		for row: Array in record:
			if row.size() < 4 or row[2 - i] == null:
				continue
			var dt_since := float(row[0]) - float(out[1])
			if dt_since > tl.total_time() - EPS:
				continue
			worst = maxf(worst, (row[2 - i] as Vector2).distance_to(f.origin_override + tl.sample(dt_since).position))
		assert_lt(worst, 0.01, "drone %d sits on cradle + its route every tick" % i)
	assert_eq(rig.drone_a.get_node("RouteFollower").route.cues.size(), 2, "A's route carries beam_on and beam_off")
	assert_eq((routes[&"Left"] as EnemyRoute).cues.size(), 0, "the shared launch route was not written")
	var on_at := -1.0
	var off_at := -1.0
	for row: Array in record:
		if row.size() >= 4 and on_at < 0.0 and row[3] == TELEGRAPH:
			on_at = float(row[0])
		if row.size() >= 4 and off_at < 0.0 and row[3] == FADE:
			off_at = float(row[0])
	assert_almost_eq(on_at - float(out[1]), 1.0, DT + EPS, "TELEGRAPH beam_on s after launch")
	assert_almost_eq(off_at - float(out[1]), 2.5, DT + EPS, "FADE beam_off s after launch")


func test_tender_launch_refusals() -> void:
	# An unknown route name, then a second cue with the cradles empty, then a tender out of view: one launch in all.
	var h := _world()
	var cues := [
		_cue(0.2, &"launch_pair", {"route_a": &"Left", "route_b": &"Nowhere"}),
		_cue(0.4, &"launch_pair", {"route_a": &"Left", "route_b": &"Right", "beam_on": -1.0}),
		_cue(0.6, &"launch_pair", {"route_a": &"Left", "route_b": &"Right"}),
	]
	var tender := _spawn(TENDER_PATH, _route(Vector2(640.0, 150.0), Vector2(0.0, 40.0), 1.0, cues), &"T", _launch_routes()) as LaserTender
	_run_until([tender], 0.3)
	assert_eq(tender.launches(), 0, "an unknown route name launches nothing")
	_run_until([tender], 0.5)
	assert_eq(tender.launches(), 1, "the valid cue launches")
	var a := tender.pair().drone_a
	assert_eq(a.get_node("RouteFollower").route.cues.size(), 1, "beam_on < 0: no beam_on cue on A (beam_off only)")
	_run_until([tender], 0.7)
	assert_eq(tender.launches(), 1, "a second cue with empty cradles is refused")
	var off := _world()
	var far := _spawn(TENDER_PATH, _route(Vector2(640.0, -300.0), Vector2(0.0, 40.0), 1.0,
			[_cue(0.1, &"launch_pair", {"route_a": &"Left", "route_b": &"Right"})]), &"T", _launch_routes()) as LaserTender
	_run_until([far], 0.2)
	assert_eq(far.launches(), 0, "out of view: refused")


func test_the_old_launch_pair_draws_the_drone_seeds_from_the_tender_rng_in_order() -> void:
	var h := _world()
	var tender := (load(TENDER_PATH) as PackedScene).instantiate() as LaserTender
	(tender.get_node("Brain") as EnemyBrain).rng_seed = SEED
	h.root.add_child(tender)
	tender.global_position = Vector2(640.0, 200.0)
	tender.set_physics_process(false)
	var rng: RandomNumberGenerator = tender.brain().rng
	var probe := RandomNumberGenerator.new()
	probe.seed = rng.seed
	probe.state = rng.state
	var expect := [probe.randi_range(1, 0x7FFFFFFF), probe.randi_range(1, 0x7FFFFFFF)]
	var rig := tender.launch_pair(PackedVector2Array([Vector2(500.0, 400.0), Vector2(780.0, 400.0)]))
	assert_not_null(rig)
	if rig == null:
		return
	assert_eq([(rig.drone_a as TwinLaserDrone).brain().rng_seed, (rig.drone_b as TwinLaserDrone).brain().rng_seed], expect,
			"A then B, drawn from the tender brain's rng")
	assert_eq(rig.phase, TwinLaserPair.Phase.LAUNCHED, "the AI launch still puts the rig in LAUNCHED")
	assert_false(rig.drone_a.has_node("RouteFollower"), "and gives no follower")


# --- the lint's ordnance tail ------------------------------------------------------------------------------------------------

func test_the_launch_pair_tail_is_the_longer_launch_route_and_the_lint_reads_it() -> void:
	var routes := _launch_routes()
	var acts := (load(TENDER_ACTIONS_PATH) as GDScript).new() as RouteActions
	var left := RouteTimeline.new(routes[&"Left"]).total_time()
	var right := RouteTimeline.new(routes[&"Right"]).total_time()
	assert_ne(left, right, "precondition: different totals")
	var params := {"route_a": &"Left", "route_b": &"Right"}
	assert_almost_eq(acts.cue_tail(&"launch_pair", params, routes), maxf(left, right), EPS, "the longer route's total")
	assert_eq(acts.cue_tail(&"launch_pair", {"route_a": &"Left", "route_b": &"Nowhere"}, routes), left, "a missing route counts 0")
	assert_eq(acts.cue_tail(&"light", {}, routes), 0.0, "a generic action keeps its static tail")
	var wave := LayoutWave.new()
	var entry := SpawnEntryResource.new()
	entry.ship_scene = load(TENDER_PATH)
	entry.route = _route(Vector2(640.0, 150.0), Vector2(0.0, 40.0), 10.0, [_cue(0.5, &"launch_pair", params)])
	entry.launch_routes = routes
	var copies: Array = LayoutLint._copies(wave, ^"T", entry, Array([], TYPE_STRING_NAME, &"", null))
	assert_almost_eq(float(copies[0]["tail"]), maxf(left, right), EPS, "LayoutLint's entry tail is the cue_tail")
	var bomber := SpawnEntryResource.new()
	bomber.ship_scene = load("res://assault/scenes/enemies/bomber/bomber.tscn")
	bomber.route = _route(Vector2(640.0, 150.0), Vector2(0.0, 40.0), 10.0, [_cue(0.5, &"mines", {})])
	var static_tail := float((RouteActions.describe_scene(bomber.ship_scene)[&"mines"] as Dictionary)["ordnance_tail"])
	var bomber_copies: Array = LayoutLint._copies(wave, ^"B", bomber, Array([], TYPE_STRING_NAME, &"", null))
	assert_eq(float(bomber_copies[0]["tail"]), static_tail, "another family's tail is its static ordnance_tail")
	wave.free()


# --- determinism and source rules ----------------------------------------------------------------------------------------------

func test_the_same_player_trajectory_gives_the_same_launch_and_beam() -> void:
	var runs: Array = []
	for i in 2:
		var h := _world()
		_arm_stub(h)
		var record: Array = []
		_tender_run(h, {"route_a": &"Left", "route_b": &"Right", "beam_on": 0.6, "beam_off": 3.0}, _launch_routes(), record)
		runs.append([record, _hits.duplicate()])
	assert_gt((runs[0][0] as Array).size(), 200, "precondition: a long run")
	assert_eq(runs[0][0], runs[1][0], "identical drone positions and beam phases per tick")
	assert_eq(runs[0][1], runs[1][1], "identical hit ticks")


const _MOTION_WRITE := "(\\b(velocity|rotation|global_position|position)\\s*[-+]?=[^=])|move_and_slide\\("


func _motion_writes(source: String) -> Array:
	var re := RegEx.new()
	re.compile(_MOTION_WRITE)
	var out: Array = []
	for line in source.split("\n"):
		var code := line
		var hash_at := code.find("#")
		if hash_at >= 0:
			code = code.substr(0, hash_at)
		if re.search(code) != null:
			out.append(line.strip_edges())
	return out


func test_the_new_action_files_write_no_motion() -> void:
	for path in [DRONE_ACTIONS_PATH, TENDER_ACTIONS_PATH]:
		assert_eq(_motion_writes(FileAccess.get_file_as_string(path)), [], "%s writes no motion" % path)
	assert_eq(_motion_writes("\tactor.global_position = Vector2.ZERO  # synthetic").size(), 1, "the sweep can fire")
	assert_eq(_motion_writes("\t# actor.rotation = 0.0").size(), 0, "comments are blanked")
