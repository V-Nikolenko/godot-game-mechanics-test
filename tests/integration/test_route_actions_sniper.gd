## INTENT tests for Phase 15 t13 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.14): the Sniper's `rail_shot` route action. A route
## sniper shoots only from a pause (a stop) on screen: the `SniperTelegraph` line tracks the player during aim, freezes for lock, then
## exactly one `RailPool` round leaves the muzzle along the frozen line; nothing is shown or fired out of view; and the old rail
## fallback cycle (and its `rail_*` fields) is gone.
##
## Hand-ticked at dt = 1/64 on the real sniper scene with a `RouteFollower` whose physics is off, in an Assault harness.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SNIPER_PATH := "res://assault/scenes/enemies/sniper/sniper.tscn"
const CONFIG_PATH := "res://assault/scenes/enemies/sniper/sniper_config.tres"
const DT := 1.0 / 64.0
const EPS := 1e-6

## Loaded per use, not preloaded (README: leak trap).
var SNIPER_SCENE: PackedScene = null
var CONFIG: SniperConfig = null


func before_each() -> void:
	SNIPER_SCENE = load(SNIPER_PATH)
	CONFIG = load(CONFIG_PATH)


func after_each() -> void:
	SNIPER_SCENE = null
	CONFIG = null


# --- fixtures ------------------------------------------------------------------------------------------------------------

func _world() -> RefCounted:
	var h: RefCounted = HARNESS.assault()
	add_child_autofree(h.root)
	h.player.global_position = Vector2(640.0, 640.0)
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	return h


func _cue(time: float, params: Dictionary = {}, stop := -1, action := &"rail_shot") -> RouteCue:
	var c := RouteCue.new()
	c.time = time
	c.stop = stop
	c.action = action
	c.params = params
	return c


## Left to right at `y` (view pixels) at 100 px/s: point 1 is a stop of `hold` seconds, reached at 3.0 s.
func _route(y: float, cues: Array, hold := 3.0) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(Vector2(300.0, y))
	c.add_point(Vector2(600.0, y))
	c.add_point(Vector2(900.0, y))
	r.curve = c
	r.speed = 100.0
	var s := RouteStop.new()
	s.point = 1
	s.hold = hold
	r.stops.assign([s])
	r.cues.assign(cues)
	return r


func _ship(h: RefCounted, route: EnemyRoute) -> Sniper:
	var e := SNIPER_SCENE.instantiate() as Sniper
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


func _rounds(h: RefCounted) -> Array[EnemyBullet]:
	var out: Array[EnemyBullet] = []
	for c in h.root.get_children():
		if c is EnemyBullet and (c as EnemyBullet).visible:
			out.append(c)
	return out


func _dir_of(b: EnemyBullet) -> Vector2:
	return Vector2.from_angle(b.rotation + PI / 2.0)


## Ticks the follower until its route clock reaches `until`; `on_tick` (optional) runs after every tick with the route time.
func _run_to(f: RouteFollower, until: float, on_tick: Callable = Callable()) -> void:
	while until - f.route_time() > EPS:
		f._physics_process(DT)
		if on_tick.is_valid():
			on_tick.call(f.route_time())


# --- the action's description ----------------------------------------------------------------------------------------------

func test_describe_gives_needs_stop_and_the_shipped_aim_plus_lock() -> void:
	var d: Dictionary = RouteActions.describe_scene(SNIPER_SCENE)[&"rail_shot"]
	assert_true(d["needs_stop"])
	assert_true(d["fires"])
	assert_false(d["ends_route"])
	assert_almost_eq(float(d["duration"]), CONFIG.aim_seconds + CONFIG.lock_seconds, EPS, "duration = the shipped aim + lock")
	assert_gt(float(d["duration"]), 1.0, "a real, readable warning")
	assert_true(RouteActions.script_for_scene(SNIPER_SCENE) == load("res://assault/scenes/enemies/sniper/sniper_route_actions.gd"))


# --- the line, the lock and the round ---------------------------------------------------------------------------------------

func test_the_line_tracks_a_moving_player_during_aim_then_freezes_during_lock() -> void:
	var h := _world()
	var e := _ship(h, _route(200.0, [_cue(3.0)]))
	var f := _follower(e)
	var line := e.get_node("Telegraph") as SniperTelegraph
	var lock_start := 3.0 + CONFIG.aim_seconds
	var dirs_aim: Array[Vector2] = []
	var dirs_lock: Array[Vector2] = []
	var moving := func(t: float) -> void:
		h.player.global_position = Vector2(200.0 + 150.0 * (t - 3.0), 640.0)
		if t < 3.0 + 1e-3 or not line.line_visible:
			return
		var pts := line.line_points()
		var dir := (pts[1] - pts[0]).normalized()
		if t < lock_start - DT:
			dirs_aim.append(dir)
		elif t > lock_start + DT and t < lock_start + CONFIG.lock_seconds - DT:
			dirs_lock.append(dir)
	_run_to(f, 3.0 + CONFIG.aim_seconds + CONFIG.lock_seconds - 2.0 * DT, moving)
	assert_gt(dirs_aim.size(), 20, "the line was shown through aim")
	assert_gt(dirs_lock.size(), 10, "and through lock")
	assert_gt(dirs_aim[0].dot(dirs_aim[-1]), -1.0)
	assert_lt(dirs_aim[0].dot(dirs_aim[-1]), 0.9999, "the aim line turns with the moving player")
	for d in dirs_lock:
		assert_gt(d.dot(dirs_lock[0]), 0.999999, "the locked line never moves")
	assert_true(line.line_locked, "bright while locked")
	assert_eq(line.line_width, SniperTelegraph.LOCKED_WIDTH)
	assert_eq(e.get_node("StateLight").get_state(), StateLight.State.COMMIT, "white commit light in lock")


func test_exactly_one_round_per_cue_along_the_locked_point() -> void:
	var h := _world()
	var e := _ship(h, _route(200.0, [_cue(3.0)]))
	var f := _follower(e)
	var actions = f.actions()
	var muzzle := e.get_node("Muzzle") as Marker2D
	var fired_at := -1.0
	var muzzle_at_fire := Vector2.ZERO
	var round_: EnemyBullet = null
	var player_at_fire := Vector2.ZERO
	var seen := 0
	for i in int(7.0 / DT):
		f._physics_process(DT)
		h.player.global_position = Vector2(200.0 + 40.0 * f.route_time(), 640.0)
		if round_ == null and not _rounds(h).is_empty():
			round_ = _rounds(h)[0]
			fired_at = f.route_time()
			muzzle_at_fire = muzzle.global_position
			player_at_fire = h.player.global_position
		seen = maxi(seen, _rounds(h).size())
	assert_eq(seen, 1, "one round for one cue")
	assert_eq(actions.rounds_fired, 1)
	assert_almost_eq(fired_at, 3.0 + CONFIG.aim_seconds + CONFIG.lock_seconds, DT + EPS, "at aim + lock after the cue")
	assert_eq(round_.speed, CONFIG.rail_speed)
	assert_eq((round_.get_node("HitBox") as HitBox).damage, CONFIG.rail_damage)
	assert_almost_eq(round_.global_position.distance_to(muzzle_at_fire), 0.0, 1e-3, "it leaves the muzzle")
	var want: Vector2 = (actions.lock_point() - muzzle_at_fire).normalized()
	var got := Vector2.from_angle(round_.rotation + PI / 2.0)
	assert_gt(got.dot(want), 0.9999, "along the frozen line")
	var later: Vector2 = (player_at_fire - muzzle_at_fire).normalized()
	assert_lt(got.dot(later), 0.99999, "control: the player had moved on since the lock")
	assert_false(actions.busy())
	assert_false((e.get_node("Telegraph") as SniperTelegraph).line_visible, "the line is gone after the shot")
	assert_eq(e.get_node("StateLight").get_state(), StateLight.State.OFF)


func test_the_barrel_unfolds_in_aim_and_folds_after_the_shot() -> void:
	var h := _world()
	var e := _ship(h, _route(200.0, [_cue(3.0)]))
	var f := _follower(e)
	var brain := e.get_node("Brain") as SniperBrain
	_run_to(f, 3.0 + CONFIG.barrel_unfold_seconds + 0.1)
	assert_eq(brain.barrel_open, 1.0, "fully unfolded in aim")
	_run_to(f, 3.0 + CONFIG.aim_seconds + CONFIG.lock_seconds + CONFIG.barrel_fold_seconds + 0.2)
	assert_eq(brain.barrel_open, 0.0, "folded again after the shot")


# --- refusals ---------------------------------------------------------------------------------------------------------------

func test_a_rail_shot_while_the_route_is_moving_is_refused() -> void:
	var h := _world()
	# A cue at 1.0 s: the ship is still flying to its stop (reached at 3.0 s).
	var e := _ship(h, _route(200.0, [_cue(1.0)]))
	var f := _follower(e)
	var line := e.get_node("Telegraph") as SniperTelegraph
	var shown := {"v": false}  # a lambda captures a bool by value: a Dictionary is the shared cell
	_run_to(f, 7.0, func(_t: float) -> void: shown["v"] = shown["v"] or line.line_visible)
	assert_false(shown["v"], "no line")
	assert_eq(_rounds(h).size(), 0, "no round")
	assert_false(f.actions().busy())
	# And on the route's last leg, after the stop (hold over at 6.0 s).
	var h2 := _world()
	var e2 := _ship(h2, _route(200.0, [_cue(6.5)]))
	_run_to(_follower(e2), 8.5)
	assert_eq(_rounds(h2).size(), 0, "after the stop's hold the cue is refused too")


func test_a_second_rail_shot_while_one_runs_is_refused_and_a_stop_cue_works() -> void:
	var h := _world()
	var e := _ship(h, _route(200.0, [_cue(-1.0, {}, 0, &"rail_shot"), _cue(3.5)]))
	var f := _follower(e)
	_run_to(f, 8.0)
	assert_eq(f.actions().rounds_fired, 1, "the cue on the stop fires; the overlapping one is refused")


func test_unknown_params_default_to_the_shipped_config_and_overrides_win() -> void:
	var h := _world()
	var e := _ship(h, _route(200.0, [_cue(3.0, {"aim": 0.5, "lock": 0.25})]))
	var f := _follower(e)
	var fired := {"at": -1.0}
	_run_to(f, 5.0, func(t: float) -> void:
		if fired["at"] < 0.0 and not _rounds(h).is_empty():
			fired["at"] = t)
	assert_almost_eq(fired["at"], 3.75, DT + EPS)


# --- view -------------------------------------------------------------------------------------------------------------------

func test_nothing_is_shown_or_fired_out_of_view() -> void:
	var h := _world()
	var e := _ship(h, _route(-300.0, [_cue(3.0)]))
	var f := _follower(e)
	var line := e.get_node("Telegraph") as SniperTelegraph
	var shown := {"v": false}  # a lambda captures a bool by value: a Dictionary is the shared cell
	_run_to(f, 7.0, func(_t: float) -> void: shown["v"] = shown["v"] or line.line_visible)
	assert_false(EnemyWorld.view_rect(get_tree()).has_point(e.global_position), "precondition: the hull is outside the view")
	assert_false(shown["v"], "no telegraph out of view")
	assert_eq(_rounds(h).size(), 0, "no round out of view")
	assert_eq(f.actions().rounds_fired, 0)


# --- the rail fallback is gone -------------------------------------------------------------------------------------------------

func test_the_rail_fallback_cycle_and_its_fields_are_gone() -> void:
	var h := _world()
	var e := _ship(h, _route(200.0, []))
	var f := _follower(e)
	var line := e.get_node("Telegraph") as SniperTelegraph
	var shown := {"v": false}  # a lambda captures a bool by value: a Dictionary is the shared cell
	_run_to(f, 7.0, func(_t: float) -> void: shown["v"] = shown["v"] or line.line_visible)
	assert_false(shown["v"], "a suspended sniper with no cue shows no line")
	assert_eq(_rounds(h).size(), 0, "and fires nothing on its own")
	assert_false(line.has_method(&"start_rail_cycle"))
	assert_false(line.has_method(&"stop_rail_cycle"))
	for field in ["rail_aim_seconds", "rail_track_rate", "rail_lock_seconds", "rail_fallback_speed", "rail_fallback_damage", "rail_shot_count"]:
		assert_false(field in CONFIG, "SniperConfig no longer has %s" % field)
	assert_true("rail_speed" in CONFIG and "rail_damage" in CONFIG, "the shot's own numbers stay")


# --- determinism ------------------------------------------------------------------------------------------------------------

func _signature() -> Array:
	var h := _world()
	var e := _ship(h, _route(200.0, [_cue(3.0)]))
	var f := _follower(e)
	var out: Array = []
	var seen := 0
	for i in int(7.0 / DT):
		f._physics_process(DT)
		h.player.global_position = Vector2(200.0 + 40.0 * f.route_time(), 640.0)
		var rounds := _rounds(h)
		while seen < rounds.size():
			out.append([f.route_time(), rounds[seen].global_position, _dir_of(rounds[seen])])
			seen += 1
	h.root.free()  # the second run must not find this run's player in the group
	return out


func test_two_runs_fire_the_same_round_at_the_same_time_and_direction() -> void:
	var a := _signature()
	var b := _signature()
	assert_eq(a.size(), 1)
	assert_eq(a, b)
