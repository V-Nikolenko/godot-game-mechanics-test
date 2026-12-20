## INTENT tests for Phase 15 t4 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.5): route cues and the per-ship action set.
## `RouteFollower` fires each `RouteCue` on the first tick its route clock reaches the cue time and starts the named action on the
## ship's `RouteActions`; `RouteActions` finds a ship's actions by the `<root script basename>_route_actions.gd` rule without ever
## instantiating an enemy scene (editor-safe), and gives every action set the generic helpers.
##
## Hand-ticked at dt = 1/64 (the follower's physics is off; the test calls `_physics_process`). The fixture enemy's actions file
## (`tests/helpers/fixture_enemy_route_actions.gd`) records every start attempt, tick and cancel.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIXTURE_ENEMY: PackedScene = preload("res://tests/helpers/fixture_enemy.tscn")
const FIXTURE_SUB: PackedScene = preload("res://tests/helpers/fixture_enemy_sub.tscn")
const FIXTURE_INHERITED: PackedScene = preload("res://tests/helpers/fixture_enemy_inherited.tscn")
const FIXTURE_PLAIN: PackedScene = preload("res://tests/helpers/fixture_plain_enemy.tscn")
const BIG_ASTEROID: PackedScene = preload("res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn")
const ALLY_FIGHTER: PackedScene = preload("res://assault/scenes/allies/ally_fighter/ally_fighter.tscn")
const PULSE_ROUND: PackedScene = preload("res://assault/scenes/projectiles/enemy_bullet/rounds/pulse_round.tscn")
const FIXTURE_ACTIONS_PATH := "res://tests/helpers/fixture_enemy_route_actions.gd"
const DT := 1.0 / 64.0
const R := 16.0


# --- fixtures ------------------------------------------------------------------------------------------------------------

func _world() -> RefCounted:
	var h: RefCounted = HARNESS.assault()
	add_child_autofree(h.root)
	h.player.global_position = Vector2(640.0, 360.0)
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	return h


func _route(points: Array, speed: float = 200.0) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	for p: Vector2 in points:
		c.add_point(p)
	r.curve = c
	r.speed = speed
	return r


func _stop(point: int, hold: float) -> RouteStop:
	var s := RouteStop.new()
	s.point = point
	s.hold = hold
	return s


func _cue(action: StringName, time: float, params: Dictionary = {}) -> RouteCue:
	var c := RouteCue.new()
	c.time = time
	c.action = action
	c.params = params
	return c


func _stop_cue(action: StringName, stop: int, offset: float) -> RouteCue:
	var c := RouteCue.new()
	c.stop = stop
	c.offset = offset
	c.action = action
	return c


func _circle(radius: float) -> CollisionShape2D:
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var shape := CircleShape2D.new()
	shape.radius = radius
	cs.shape = shape
	return cs


## A scene's enemy with a body and hurtbox circle and a follower on `route`, hand-ticked.
func _ship(h: RefCounted, route: EnemyRoute, scene: PackedScene = FIXTURE_ENEMY, extra: Node = null) -> BaseEnemy:
	var e := scene.instantiate() as BaseEnemy
	e.add_child(_circle(R))
	e.get_node("HurtBox").add_child(_circle(R))
	if extra != null:
		e.add_child(extra)
	var f := RouteFollower.new()
	f.route = route
	e.add_child(f)
	h.root.add_child(e)
	f.set_physics_process(false)
	return e


func _f(e: Node) -> RouteFollower:
	for c in e.get_children():
		if c is RouteFollower:
			return c
	return null


func _a(e: Node) -> RefCounted:
	return _f(e).actions()


func _tick(f: RouteFollower, n: int = 1) -> void:
	for i in n:
		f._physics_process(DT)


## A 3.0 s straight route whose end is in view and whose cues are `cues`.
func _long_route(cues: Array) -> EnemyRoute:
	var r := _route([Vector2(100, 100), Vector2(700, 100)])
	r.cues.assign(cues)
	return r


# --- firing ----------------------------------------------------------------------------------------------------------------

func test_a_cue_at_a_time_fires_on_the_first_tick_at_or_after_it() -> void:
	var h := _world()
	var e := _ship(h, _long_route([_cue(&"burst", 0.505, {"n": 7})]))
	var f := _f(e)
	assert_not_null(_a(e), "the fixture enemy has an action set")
	_tick(f, 32)
	assert_eq(_a(e).starts.size(), 0, "tick 32 (t = 0.5) is before 0.505")
	_tick(f)
	assert_eq(_a(e).starts.size(), 1, "tick 33 (t = 0.5156) fires it")
	assert_eq(_a(e).starts[0][0], &"burst")
	assert_eq(_a(e).starts[0][1], {"n": 7}, "the cue's params are passed through")
	assert_almost_eq(_a(e).starts[0][2], 33.0 * DT, 1e-9)
	_tick(f, 20)
	assert_eq(_a(e).starts.size(), 1, "fired once")


func test_a_cue_on_a_stop_fires_at_arrival_plus_offset() -> void:
	var h := _world()
	var r := _route([Vector2(100, 100), Vector2(300, 100), Vector2(700, 100)])
	r.stops = [_stop(1, 1.0)] as Array[RouteStop]
	r.cues = [_stop_cue(&"burst", 0, 0.25)] as Array[RouteCue]
	var e := _ship(h, r)
	var f := _f(e)
	var at := RouteTimeline.new(r).time_at_stop(0).x + 0.25
	var want := int(ceil((at - 1e-6) / DT))
	_tick(f, want - 1)
	assert_eq(_a(e).starts.size(), 0, "not before arrival + offset")
	_tick(f)
	assert_eq(_a(e).starts.size(), 1, "on the first tick at or after it")
	assert_lt(_a(e).starts[0][2] - at, DT + 1e-9)


func test_ties_keep_array_order() -> void:
	var h := _world()
	var e := _ship(h, _long_route([_cue(&"burst", 0.5, {"n": 1}), _cue(&"wait", 0.5), _cue(&"burst", 0.5, {"n": 2})]))
	_tick(_f(e), 40)
	var order: Array = []
	for a: Array in _a(e).attempts:
		order.append(a[0])
	assert_eq(order, [&"burst", &"wait", &"burst"], "array order on a tie")
	assert_eq(_a(e).attempts[0][1], {"n": 1})
	assert_eq(_a(e).attempts[2][1], {"n": 2})


func test_cues_fire_in_time_order_not_array_order() -> void:
	var h := _world()
	var e := _ship(h, _long_route([_cue(&"burst", 1.0, {"n": 2}), _cue(&"burst", 0.5, {"n": 1})]))
	_tick(_f(e), 70)
	assert_eq(_a(e).attempts.map(func(a: Array) -> int: return a[1]["n"]), [1, 2])


func test_an_ends_route_action_stops_later_cues() -> void:
	var h := _world()
	var e := _ship(h, _long_route([_cue(&"finale", 0.5), _cue(&"burst", 1.0)]))
	var f := _f(e)
	var finished := [0]
	f.route_finished.connect(func() -> void: finished[0] += 1)
	_tick(f, 100)
	assert_eq(_a(e).attempts.size(), 1, "only the finale was attempted")
	assert_eq(finished[0], 1)
	assert_true(f.is_exiting(), "the hull is in view: it leaves by the end rule")


func test_an_ends_route_action_closes_the_cue_list_even_if_it_does_not_finish_the_route() -> void:
	var h := _world()
	var e := _ship(h, _long_route([_cue(&"finale", 0.5), _cue(&"burst", 1.0)]))
	var f := _f(e)
	# Replace the fixture's finale with one that does not call finish_route(): the described flag alone closes the cues.
	var quiet := _QuietFinale.new()
	quiet.setup(e, f)
	f._actions = quiet
	f._described = quiet.describe()
	_tick(f, 100)
	assert_eq(quiet.attempts, [&"finale"], "no later cue fired")
	assert_false(f._finished, "the route itself was left running")


class _QuietFinale extends RouteActions:
	var attempts: Array = []
	func describe() -> Dictionary:
		return {&"finale": RouteActions.entry(0.0, false, false, true), &"burst": RouteActions.entry(1.0, false, true)}
	func start(action: StringName, _params: Dictionary) -> bool:
		attempts.append(action)
		return true


func test_a_refused_start_is_skipped_and_never_retried() -> void:
	var h := _world()
	var e := _ship(h, _long_route([_cue(&"no_such_action", 0.5), _cue(&"burst", 0.75)]))
	var f := _f(e)
	var fired: Array = []
	f.cue_fired.connect(func(i: int) -> void: fired.append(i))
	_tick(f, 120)
	assert_eq(_a(e).attempts.size(), 2, "each cue attempted exactly once")
	assert_eq(_a(e).starts.size(), 1, "the refused one never started")
	assert_eq(fired, [0, 1], "cue_fired once per cue")


func test_a_cue_after_total_time_never_fires() -> void:
	var h := _world()
	var r := _route([Vector2(100, 100), Vector2(300, 100)])  # 1.0 s
	r.cues = [_cue(&"burst", 5.0), _cue(&"burst", 0.5)] as Array[RouteCue]
	var e := _ship(h, r)
	var f := _f(e)
	var a := _a(e)
	_tick(f, 200)
	assert_eq(a.attempts.size(), 1, "only the cue inside the route fired")


func test_a_running_action_ticks_with_the_follower() -> void:
	var h := _world()
	var e := _ship(h, _long_route([_cue(&"burst", 0.0)]))
	var f := _f(e)
	_tick(f, 10)
	assert_eq(_a(e).ticks, 10)
	assert_true(_a(e).busy())


# --- cancel ----------------------------------------------------------------------------------------------------------------

func test_cancel_runs_on_route_end() -> void:
	var h := _world()
	var r := _route([Vector2(640, 300), Vector2(640, 900)])  # ends off view: freed on the end tick
	r.cues.assign([_cue(&"long", 0.1)])
	var e := _ship(h, r)
	var f := _f(e)
	var a := _a(e)
	_tick(f, 20)
	assert_true(a.busy(), "precondition: the long action runs")
	assert_eq(a.cancel_calls, 0)
	var n := int(ceil((f.timeline().total_time() - 1e-6) / DT))
	_tick(f, n)
	assert_eq(a.cancel_calls, 1, "cancelled once at the route's end")
	assert_eq(a.cancels, 1, "a running action was stopped")


func test_cancel_runs_when_the_actor_leaves_the_tree_mid_action() -> void:
	var h := _world()
	var e := _ship(h, _long_route([_cue(&"burst", 0.1)]))
	var f := _f(e)
	var a := _a(e)
	_tick(f, 20)
	assert_true(a.busy())
	h.root.remove_child(e)
	assert_eq(a.cancels, 1, "tree_exiting cancelled the running action")
	e.free()


# --- helpers ---------------------------------------------------------------------------------------------------------------

func test_fan_is_symmetric_and_identical_across_calls() -> void:
	var h := _world()
	var a: RouteActions = _a(_ship(h, _long_route([])))
	var one := a.fan(Vector2.DOWN, 5, 40.0)
	var two := a.fan(Vector2.DOWN, 5, 40.0)
	assert_eq(one, two, "no RNG: the same fan every call")
	assert_eq(one.size(), 5)
	assert_almost_eq(one[2].angle(), Vector2.DOWN.angle(), 1e-6, "the middle one is the axis")
	for i in 2:
		var left: float = angle_difference(Vector2.DOWN.angle(), one[i].angle())
		var right: float = angle_difference(Vector2.DOWN.angle(), one[4 - i].angle())
		assert_almost_eq(left, -right, 1e-6, "mirrored about the axis")
	assert_almost_eq(absf(angle_difference(one[0].angle(), one[4].angle())), deg_to_rad(40.0), 1e-6, "the total spread")
	assert_eq(a.fan(Vector2.RIGHT, 1, 90.0), [Vector2.RIGHT] as Array[Vector2], "one round goes straight")
	assert_eq(a.fan(Vector2.RIGHT, 0, 90.0).size(), 0, "boundary: none")


func test_aim_point_with_lead() -> void:
	var h := _world()
	var a: RouteActions = _a(_ship(h, _long_route([])))
	h.player.global_position = Vector2(300.0, 200.0)
	h.player.velocity = Vector2(100.0, -40.0)
	assert_eq(a.aim_point(), Vector2(300.0, 200.0))
	assert_eq(a.aim_point(0.5), Vector2(350.0, 180.0), "position + velocity x lead")
	h.player.remove_from_group(&"player")
	assert_eq(a.aim_point(0.5), a.actor.global_position + Vector2.DOWN, "no player: straight down, no error")
	assert_null(a.player())


func test_in_view_ignores_camera_shake() -> void:
	var h := _world()
	var cam := h.root.get_node("ArenaCamera") as ArenaCamera
	var e := _ship(h, _long_route([]))
	var a: RouteActions = _a(e)
	e.global_position = Vector2(1270.0, 360.0)
	assert_true(a.in_view(), "inside the 1280 px view")
	e.global_position = Vector2(1290.0, 360.0)
	assert_false(a.in_view(), "outside it")
	CameraShake.add(1.0)
	cam._physics_process(1.0 / 60.0)
	assert_gt(cam.offset.distance_to(cam.follow_offset()), 1e-3, "precondition: the camera shook")
	e.global_position = Vector2(1270.0, 360.0)
	assert_true(a.in_view(), "shake does not move the edge in")
	e.global_position = Vector2(1290.0, 360.0)
	assert_false(a.in_view(), "or out")
	CameraShake._trauma = 0.0


func test_pool_fire_sets_direction_speed_and_damage() -> void:
	var h := _world()
	var e := _ship(h, _long_route([]))
	var pool := BulletPool.new()
	pool.bullet_scene = PULSE_ROUND
	pool.pool_size = 2
	e.add_child(pool)
	var a: RouteActions = _a(e)
	var spawned := a.pool_fire(pool, Vector2(200.0, 100.0), Vector2.RIGHT, 321.0, 13)
	assert_true(spawned)
	var bullet: EnemyBullet = null
	for c in h.root.get_children():
		if c is EnemyBullet:
			bullet = c
	assert_not_null(bullet, "the round is in the pool's container")
	assert_eq(bullet.global_position, Vector2(200.0, 100.0))
	assert_eq(bullet.speed, 321.0)
	assert_eq(bullet._direction, Vector2.RIGHT)
	assert_eq(bullet.get_node("HitBox").damage, 13)
	assert_true(a.pool_fire(pool, Vector2.ZERO, Vector2.DOWN, 100.0, 1))
	assert_false(a.pool_fire(pool, Vector2.ZERO, Vector2.DOWN, 100.0, 1), "boundary: a dry pool refuses")
	assert_false(a.pool_fire(null, Vector2.ZERO, Vector2.DOWN, 100.0, 1))


func test_launch_route_reads_the_followers_named_routes() -> void:
	var h := _world()
	var e := _ship(h, _long_route([]))
	var f := _f(e)
	var launch := _route([Vector2(0, 0), Vector2(0, 100)])
	f.launch_routes = {&"PortDrones": launch}
	var a: RouteActions = _a(e)
	assert_eq(a.launch_route(&"PortDrones"), launch)
	assert_null(a.launch_route(&"Missing"), "a missing name is null")


# --- the generic actions ----------------------------------------------------------------------------------------------------

func test_wait_and_unknown_actions() -> void:
	var h := _world()
	var a: RouteActions = _a(_ship(h, _long_route([]), FIXTURE_PLAIN))
	assert_true(a.start(&"wait", {}))
	assert_false(a.start(&"nope", {}), "an unknown action is refused")
	assert_false(a.start(&"light", {"state": "ARMED"}), "a ship with no StateLight refuses `light`")


func test_light_sets_the_ships_state_light() -> void:
	var h := _world()
	var light := StateLight.new()
	light.name = "StateLight"
	var e := _ship(h, _long_route([_cue(&"light", 0.1, {"state": "ARMED"}), _cue(&"light", 0.2, {"state": StateLight.State.CHARGING})]), FIXTURE_ENEMY, light)
	var f := _f(e)
	_tick(f, 8)
	assert_eq(light.get_state(), StateLight.State.ARMED, "by name")
	_tick(f, 8)
	assert_eq(light.get_state(), StateLight.State.CHARGING, "by enum value")


func test_face_player_turns_at_the_configured_rate_and_returns() -> void:
	var h := _world()
	var r := _route([Vector2(100, 300), Vector2(800, 300)], 100.0)
	r.cues = [_cue(&"face_player", 0.1, {"seconds": 0.5})] as Array[RouteCue]
	var e := _ship(h, r)
	var f := _f(e)
	h.player.global_position = Vector2(900.0, 700.0)
	_tick(f, 6)
	var base_rot := e.rotation
	var cap := f.face_turn_rate * DT + 1e-9
	var toward_player: float = (h.player.global_position - e.global_position).angle() - EnemyMover.sprite_forward_angle_of(e)
	var moved := false
	var prev := e.rotation
	for i in 20:
		_tick(f)
		assert_lte(absf(angle_difference(prev, e.rotation)), cap, "never faster than face_turn_rate")
		if absf(angle_difference(prev, e.rotation)) > 1e-6:
			moved = true
		prev = e.rotation
	assert_true(moved, "it turned")
	assert_gt(absf(angle_difference(base_rot, e.rotation)), 0.2, "away from the route's face")
	assert_lt(absf(angle_difference(e.rotation, toward_player)), absf(angle_difference(base_rot, toward_player)), "toward the player")
	# After the 0.5 s it returns, at the same rate, to the route's own face.
	for i in 120:
		var before := e.rotation
		_tick(f)
		assert_lte(absf(angle_difference(before, e.rotation)), cap + 1e-9, "the return is rate-limited too")
	assert_almost_eq(angle_difference(e.rotation, -EnemyMover.sprite_forward_angle_of(e)), 0.0, 1e-4, "back on the route's face (heading +x)")
	assert_false(_a(e).busy())


# --- EMP -------------------------------------------------------------------------------------------------------------------

func test_an_emp_window_cancels_a_running_action_once_and_the_next_cue_fires_on_the_frozen_clock() -> void:
	var h := _world()
	var e := _ship(h, _long_route([_cue(&"burst", 0.25), _cue(&"burst", 1.0, {"n": 2})]))
	var f := _f(e)
	var a := _a(e)
	_tick(f, 32)  # t = 0.5: the first burst is running
	assert_true(a.busy())
	assert_eq(a.starts.size(), 1)
	var frozen := f.route_time()
	e.apply_emp(0.5, null)
	var n := 0
	while e.is_emp_disrupted() and n < 200:
		_tick(f)
		n += 1
	assert_eq(n, 32, "the window lasts 0.5 s of ticks")
	assert_eq(a.cancel_calls, 1, "cancelled exactly once for the window")
	assert_eq(a.cancels, 1)
	assert_almost_eq(f.route_time(), frozen + DT, 1e-9, "frozen for the window; it resumes on the tick the window ends")
	assert_eq(a.starts.size(), 1, "the cancelled cue is not retried")
	# The route resumes on the tick the window ends; the next cue fires when the clock reaches 1.0.
	var guard := 0
	while a.starts.size() < 2 and guard < 200:
		_tick(f)
		guard += 1
	assert_eq(a.starts.size(), 2)
	assert_gte(a.starts[1][2], 1.0 - 1e-6)
	assert_lt(a.starts[1][2], 1.0 + DT + 1e-9, "on the first tick the frozen clock reaches it")
	assert_eq(a.starts[1][1], {"n": 2})
	assert_eq(a.starts.filter(func(s: Array) -> bool: return s[1].get("n", 0) == 0 and s[0] == &"burst").size(), 1, "the first cue started once")


# --- resolution (editor-safe: scenes are read, never instantiated) -----------------------------------------------------------

func test_script_for_scene_finds_the_root_scripts_actions_file() -> void:
	var s := RouteActions.script_for_scene(FIXTURE_ENEMY)
	assert_not_null(s)
	assert_eq(s.resource_path, FIXTURE_ACTIONS_PATH)


func test_a_subclass_scene_resolves_to_its_parents_actions() -> void:
	assert_eq(RouteActions.script_for_scene(FIXTURE_SUB).resource_path, FIXTURE_ACTIONS_PATH, "root script extends fixture_enemy.gd")
	assert_eq(RouteActions.script_for_scene(FIXTURE_INHERITED).resource_path, FIXTURE_ACTIONS_PATH, "an inherited scene without its own script")


func test_a_plain_base_enemy_gets_the_base_actions() -> void:
	var s := RouteActions.script_for_scene(FIXTURE_PLAIN)
	assert_not_null(s)
	assert_eq(s.resource_path, RouteActions.BASE_ACTIONS_PATH)
	assert_eq(RouteActions.script_for_script(BaseEnemy), s, "BaseEnemy itself")


func test_asteroids_allies_and_nothing_get_no_actions() -> void:
	assert_null(RouteActions.script_for_scene(BIG_ASTEROID), "an asteroid")
	assert_null(RouteActions.script_for_scene(ALLY_FIGHTER), "an ally")
	assert_null(RouteActions.script_for_scene(null))
	assert_null(RouteActions.script_for_script(null))
	assert_eq(RouteActions.describe_scene(BIG_ASTEROID), {}, "no actions describe as empty")


func test_describe_scene_equals_a_live_ships_describe() -> void:
	var h := _world()
	var e := _ship(h, _long_route([]))
	var live: Dictionary = _a(e).describe()
	var scene := RouteActions.describe_scene(FIXTURE_ENEMY)
	assert_eq(scene.hash(), live.hash(), "same data, built without instantiating the enemy")
	assert_true(scene.has(&"burst") and scene.has(&"face_player") and scene.has(&"light") and scene.has(&"wait"))
	for key in [&"duration", &"needs_stop", &"fires", &"ends_route", &"ordnance_tail", &"params"]:
		assert_true(scene[&"burst"].has(key), "describe() entry carries %s" % key)
	assert_eq(scene[&"long"][&"ordnance_tail"], INF, "INF = never ends")
	assert_true(scene[&"finale"][&"ends_route"])
	assert_eq(RouteActions.describe_scene(FIXTURE_PLAIN).keys(), [&"face_player", &"light", &"wait"], "the base's generic actions")


# --- the non-instantiation sweep ---------------------------------------------------------------------------------------------

## Lines of `source` that call `.instantiate(` (comments blanked), except on an `AssaultLayout` scene.
static func _instantiate_lines(source: String) -> PackedStringArray:
	var out := PackedStringArray()
	var n := 0
	for raw in source.split("\n"):
		n += 1
		var line: String = raw
		var hash_at := line.find("#")
		if hash_at >= 0:
			line = line.substr(0, hash_at)
		if line.contains(".instantiate(") and not line.contains("AssaultLayout"):
			out.append("%d: %s" % [n, raw.strip_edges()])
	return out


func _gd_files(dir: String, into: PackedStringArray) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		_gd_files(dir.path_join(sub), into)
	for f in d.get_files():
		if f.ends_with(".gd"):
			into.append(dir.path_join(f))


func test_the_editor_side_never_instantiates_an_enemy_scene() -> void:
	var files := PackedStringArray(["res://assault/scenes/systems/routes/route_actions.gd"])
	_gd_files("res://assault/layout", files)
	_gd_files("res://addons/assault_layout", files)
	assert_true(FileAccess.file_exists(files[0]), "precondition: route_actions.gd is swept")
	var offenders := PackedStringArray()
	for path in files:
		for line in _instantiate_lines(FileAccess.get_file_as_string(path)):
			offenders.append("%s:%s" % [path, line])
	assert_eq(offenders, PackedStringArray(), "no `.instantiate(` outside an AssaultLayout scene")


func test_the_sweep_fires_on_a_synthetic_instantiate() -> void:
	assert_eq(_instantiate_lines("var e := enemy_scene.instantiate()\n").size(), 1, "a synthetic line is caught")
	assert_eq(_instantiate_lines("var l := AssaultLayoutScene.instantiate()\n").size(), 0, "an AssaultLayout scene is allowed")
	assert_eq(_instantiate_lines("# enemy_scene.instantiate() in a comment\nvar x := 1\n").size(), 0, "comments are blanked")
