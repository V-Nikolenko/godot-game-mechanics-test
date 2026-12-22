## INTENT tests for Phase 15 t11 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.12): the Fighter's `aimed_burst` / `forward_burst`
## and the Gatling Interceptor's `stream` route actions. A route ship fires only on a cue: a telegraph light, then a fixed number of
## rounds at fixed times in one direction fixed at the first round, released only while the hull is inside the shake-free view.
##
## Hand-ticked at dt = 1/64 on real fighter / gatling scenes with a `RouteFollower` whose physics is off, in an Assault harness
## (an `ArenaCamera`, a player stub). The rounds stay where they were released: nothing awaits, so no bullet's own physics runs.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIGHTER_PATH := "res://assault/scenes/enemies/fighter/fighter.tscn"
const GATLING_PATH := "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn"
const FIGHTER_CONFIG_PATH := "res://assault/scenes/enemies/fighter/fighter_config.tres"
const GATLING_CONFIG_PATH := "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor_config.tres"
const DT := 1.0 / 64.0
const EPS := 1e-6

## Loaded per use rather than preloaded: a scene preloaded into a test script's constants stays open at exit when the file runs
## alone (README: leak trap), and this file must pass `scripts/check-test-leaks.sh` on its own.
var FIGHTER_SCENE: PackedScene = null
var GATLING_SCENE: PackedScene = null
var FIGHTER_CONFIG: FighterConfig = null
var GATLING_CONFIG: GatlingInterceptorConfig = null


func before_each() -> void:
	FIGHTER_SCENE = load(FIGHTER_PATH)
	GATLING_SCENE = load(GATLING_PATH)
	FIGHTER_CONFIG = load(FIGHTER_CONFIG_PATH)
	GATLING_CONFIG = load(GATLING_CONFIG_PATH)


func after_each() -> void:
	FIGHTER_SCENE = null
	GATLING_SCENE = null
	FIGHTER_CONFIG = null
	GATLING_CONFIG = null


# --- fixtures ------------------------------------------------------------------------------------------------------------

func _world() -> RefCounted:
	var h: RefCounted = HARNESS.assault()
	add_child_autofree(h.root)
	h.player.global_position = Vector2(640.0, 640.0)
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	return h


func _cue(action: StringName, time: float, params: Dictionary = {}) -> RouteCue:
	var c := RouteCue.new()
	c.time = time
	c.action = action
	c.params = params
	return c


## A 6 s straight route at `y` (view pixels), left to right, carrying `cues`.
func _route(y: float, cues: Array) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(Vector2(300.0, y))
	c.add_point(Vector2(900.0, y))
	r.curve = c
	r.speed = 100.0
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


func _live_rounds(h: RefCounted) -> Array[EnemyBullet]:
	var out: Array[EnemyBullet] = []
	for c in h.root.get_children():
		if c is EnemyBullet and (c as EnemyBullet).visible:
			out.append(c)
	return out


func _dir_of(b: EnemyBullet) -> Vector2:
	return Vector2.from_angle(b.rotation + PI / 2.0)


## Ticks the follower for `seconds` and returns one record per released round: [route_time, position, direction, damage, speed].
## `on_tick` (optional) runs after every tick with the tick index, to move the player mid-burst.
func _run(h: RefCounted, e: BaseEnemy, seconds: float, on_tick: Callable = Callable()) -> Array:
	var f := _follower(e)
	var seen := 0
	var out: Array = []
	for i in int(ceil(seconds / DT)):
		f._physics_process(DT)
		var rounds := _live_rounds(h)
		while seen < rounds.size():
			var b := rounds[seen]
			var hb := b.get_node("HitBox") as HitBox
			out.append([f.route_time(), b.global_position, _dir_of(b), hb.damage, b.speed])
			seen += 1
		if on_tick.is_valid():
			on_tick.call(i)
	return out


## The route time a due-at-`planned`-seconds-after-start event is released at: the first tick at or after it.
func _tick_time(start_time: float, planned: float) -> float:
	return ceil((start_time + planned - EPS) / DT) * DT


func _start_time(cue_time: float) -> float:
	return ceil((cue_time - EPS) / DT) * DT


# --- Fighter ------------------------------------------------------------------------------------------------------------------

func test_aimed_burst_releases_exactly_count_rounds_at_the_described_times() -> void:
	var h := _world()
	var e := _ship(h, FIGHTER_SCENE, _route(200.0, [_cue(&"aimed_burst", 0.5)]))
	var rounds := _run(h, e, 3.0)
	var d: Dictionary = RouteActions.describe_scene(FIGHTER_SCENE)[&"aimed_burst"]
	assert_eq(rounds.size(), 4, "the default burst is four rounds")
	var t0 := _start_time(0.5)
	for i in rounds.size():
		assert_almost_eq(rounds[i][0], _tick_time(t0, 0.25 + 0.12 * i), EPS, "round %d on its tick" % i)
	assert_almost_eq(rounds[3][0] - t0, d["duration"], DT + EPS, "describe()'s duration is the first round's telegraph to the last round")
	assert_true(d["fires"])
	assert_false(d["needs_stop"])
	assert_eq(rounds[0][3], FIGHTER_CONFIG.bullet_damage, "damage is config.bullet_damage")
	assert_eq(rounds[0][4], FIGHTER_CONFIG.aimed_speed, "speed defaults to config.aimed_speed")


func test_an_aimed_burst_keeps_the_direction_fixed_at_its_first_round() -> void:
	var h := _world()
	var e := _ship(h, FIGHTER_SCENE, _route(200.0, [_cue(&"aimed_burst", 0.5)]))
	var rounds := _run(h, e, 3.0, func(i: int) -> void: h.player.global_position = Vector2(100.0 + 8.0 * i, 640.0))
	assert_eq(rounds.size(), 4)
	var first_dir: Vector2 = rounds[0][2]
	for r in rounds:
		assert_gt((r[2] as Vector2).dot(first_dir), 0.99999, "every round shares the first round's direction")
	# The player kept moving, so a per-round re-aim would have turned the later rounds.
	var re_aimed := ((h.player.global_position as Vector2) - (rounds[3][1] as Vector2)).normalized()
	assert_lt(re_aimed.dot(first_dir), 0.9999, "control: the player's bearing did change during the burst")
	# The first direction is the bearing to the player at the first round.
	var at_first := (Vector2(100.0 + 8.0 * (ceil((rounds[0][0] as float) / DT) - 2.0), 640.0) - (rounds[0][1] as Vector2)).normalized()
	assert_gt(at_first.dot(first_dir), 0.999, "aimed at the player when the first round left")


func test_forward_burst_fires_along_the_nose() -> void:
	var h := _world()
	var e := _ship(h, FIGHTER_SCENE, _route(200.0, [_cue(&"forward_burst", 0.5)]))
	var rounds := _run(h, e, 3.0)
	assert_eq(rounds.size(), 6, "the default forward burst is six rounds")
	var t0 := _start_time(0.5)
	for i in rounds.size():
		assert_almost_eq(rounds[i][0], _tick_time(t0, 0.2 + 0.08 * i), EPS)
	var nose := Vector2.RIGHT.rotated(e.rotation + EnemyMover.sprite_forward_angle_of(e))
	var first_dir: Vector2 = rounds[0][2]
	assert_gt(first_dir.dot(nose), 0.9999, "forward = the hull's nose")
	for r in rounds:
		assert_gt((r[2] as Vector2).dot(first_dir), 0.99999)
		assert_eq(r[4], FIGHTER_CONFIG.forward_speed)
		assert_eq(r[3], FIGHTER_CONFIG.bullet_damage)
	var d: Dictionary = RouteActions.describe_scene(FIGHTER_SCENE)[&"forward_burst"]
	assert_almost_eq(rounds[5][0] - t0, d["duration"], DT + EPS)


func test_a_burst_params_override_count_gap_and_speed() -> void:
	var h := _world()
	var e := _ship(h, FIGHTER_SCENE, _route(200.0, [_cue(&"aimed_burst", 0.5, {"count": 2, "gap": 0.2, "speed": 111.0, "telegraph": 0.1})]))
	var rounds := _run(h, e, 3.0)
	assert_eq(rounds.size(), 2)
	assert_eq(rounds[0][4], 111.0)
	assert_almost_eq(rounds[1][0] - rounds[0][0], 0.2, DT + EPS)


func test_a_telegraph_light_shows_charging_then_armed() -> void:
	var h := _world()
	var e := _ship(h, FIGHTER_SCENE, _route(200.0, [_cue(&"aimed_burst", 0.5)]))
	var light := e.get_node("StateLight") as StateLight
	var f := _follower(e)
	var seen: Array = []
	for i in int(3.0 / DT):
		f._physics_process(DT)
		if seen.is_empty() or seen[-1] != light.get_state():
			seen.append(light.get_state())
	assert_eq(seen, [StateLight.State.OFF, StateLight.State.CHARGING, StateLight.State.ARMED, StateLight.State.OFF],
		"off, the yellow telegraph, armed while firing, off again")


func test_a_burst_from_outside_the_view_releases_no_rounds() -> void:
	var h := _world()
	var e := _ship(h, FIGHTER_SCENE, _route(-300.0, [_cue(&"aimed_burst", 0.5), _cue(&"forward_burst", 2.0)]))
	var rounds := _run(h, e, 4.0)
	assert_false(EnemyWorld.view_rect(get_tree()).has_point(e.global_position), "precondition: the hull is outside the view")
	assert_eq(rounds.size(), 0, "no round leaves a ship that is out of view")


func test_a_burst_from_inside_the_view_releases_every_round() -> void:
	var h := _world()
	var e := _ship(h, FIGHTER_SCENE, _route(200.0, [_cue(&"aimed_burst", 0.5), _cue(&"forward_burst", 2.0)]))
	var rounds := _run(h, e, 4.0)
	assert_true(EnemyWorld.view_rect(get_tree()).has_point(e.global_position))
	assert_eq(rounds.size(), 10, "4 aimed + 6 forward")


func test_a_burst_that_crosses_the_view_edge_releases_only_its_in_view_rounds() -> void:
	# Route from above the view down into it: the first rounds are skipped, the later ones released, the direction still fixed at the first.
	var h := _world()
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(Vector2(640.0, -100.0))
	c.add_point(Vector2(640.0, 400.0))
	r.curve = c
	r.speed = 200.0
	r.cues.assign([_cue(&"aimed_burst", 0.0, {"count": 5, "gap": 0.5, "telegraph": 0.25})])
	var e := _ship(h, FIGHTER_SCENE, r)
	var rounds := _run(h, e, 3.0)
	# The hull is above the view until t = 0.5 s: the round due at 0.25 s is skipped, the other four leave.
	assert_eq(rounds.size(), 4, "the round due while the hull was above the view was skipped")
	assert_gt((rounds[0][0] as float), 0.5, "the first released round left after the hull entered the view")


func test_two_identical_runs_give_identical_rounds() -> void:
	var runs: Array = []
	for _k in 2:
		var h := _world()
		var e := _ship(h, FIGHTER_SCENE, _route(200.0, [_cue(&"aimed_burst", 0.5), _cue(&"forward_burst", 1.7)]))
		var rounds := _run(h, e, 4.0, func(i: int) -> void: h.player.global_position = Vector2(100.0 + 5.0 * i, 640.0))
		runs.append(rounds)
		h.root.free()
		await get_tree().process_frame
	assert_eq(runs[0].size(), 10)
	assert_eq(runs[0], runs[1], "same level, same player path: the same rounds at the same times, places and directions")


func test_a_fighter_on_a_route_with_no_cue_fires_nothing() -> void:
	var h := _world()
	var e := _ship(h, FIGHTER_SCENE, _route(200.0, []))
	var rounds := _run(h, e, 5.0)
	assert_eq(rounds.size(), 0, "on_suspended() starts no fire: a route ship acts only on cues")
	assert_false((e.get_node("AimedAttack") as AttackController).enabled)
	assert_false((e.get_node("ForwardAttack") as AttackController).enabled)


func test_a_second_burst_is_refused_while_one_runs() -> void:
	var h := _world()
	var e := _ship(h, FIGHTER_SCENE, _route(200.0, [_cue(&"aimed_burst", 0.5), _cue(&"forward_burst", 0.6)]))
	var rounds := _run(h, e, 3.0)
	assert_eq(rounds.size(), 4, "the forward cue arrived mid-burst and was refused, never retried")


# --- Gatling Interceptor ------------------------------------------------------------------------------------------------------

func test_stream_releases_its_rounds_at_the_described_times_in_one_fixed_direction() -> void:
	var h := _world()
	var e := _ship(h, GATLING_SCENE, _route(200.0, [_cue(&"stream", 0.5)]))
	var rounds := _run(h, e, 3.0, func(i: int) -> void: h.player.global_position = Vector2(100.0 + 8.0 * i, 640.0))
	assert_eq(rounds.size(), 10)
	var t0 := _start_time(0.5)
	for i in rounds.size():
		assert_almost_eq(rounds[i][0], _tick_time(t0, 0.25 + 0.06 * i), EPS)
	var d: Dictionary = RouteActions.describe_scene(GATLING_SCENE)[&"stream"]
	assert_true(d["fires"])
	assert_almost_eq(rounds[9][0] - t0, d["duration"], DT + EPS)
	# A fixed alternating +-3 degree jitter about one aim direction, no RNG.
	var base: Vector2 = (rounds[0][2] as Vector2).rotated(-deg_to_rad(3.0))
	for i in rounds.size():
		var want := base.rotated(deg_to_rad(3.0) if i % 2 == 0 else -deg_to_rad(3.0))
		assert_gt((rounds[i][2] as Vector2).dot(want), 0.99999, "round %d" % i)
		assert_eq(rounds[i][3], GATLING_CONFIG.round_damage)
		assert_eq(rounds[i][4], GATLING_CONFIG.round_speed)


func test_stream_from_outside_the_view_releases_nothing_and_with_no_cue_nothing_fires() -> void:
	var h := _world()
	var out := _ship(h, GATLING_SCENE, _route(-300.0, [_cue(&"stream", 0.5)]))
	assert_eq(_run(h, out, 3.0).size(), 0)
	var h2 := _world()
	var quiet := _ship(h2, GATLING_SCENE, _route(200.0, []))
	assert_eq(_run(h2, quiet, 5.0).size(), 0, "no cue, no fire in 5 s")
	assert_false((quiet.get_node("Attack") as AttackController).enabled)


func test_stream_is_identical_across_runs() -> void:
	var runs: Array = []
	for _k in 2:
		var h := _world()
		var e := _ship(h, GATLING_SCENE, _route(200.0, [_cue(&"stream", 0.5), _cue(&"stream", 2.0, {"aimed": false})]))
		runs.append(_run(h, e, 4.0))
		h.root.free()
		await get_tree().process_frame
	assert_eq(runs[0].size(), 20)
	assert_eq(runs[0], runs[1])


# --- describe() / rails gone -----------------------------------------------------------------------------------------------------

func test_describe_lists_the_family_actions_and_the_rail_fields_are_gone() -> void:
	var fighter := RouteActions.describe_scene(FIGHTER_SCENE)
	assert_true(fighter.has(&"aimed_burst") and fighter.has(&"forward_burst") and fighter.has(&"face_player"))
	assert_true(RouteActions.describe_scene(GATLING_SCENE).has(&"stream"))
	for name in ["rail_aimed_speed", "rail_forward_speed", "rail_forward_interval", "fire_interval", "aim_mode"]:
		assert_false(name in FIGHTER_CONFIG, "FighterConfig.%s is deleted" % name)
	for name in ["rail_stream_interval", "rail_stream_speed", "rail_spread", "rail_damage"]:
		assert_false(name in GATLING_CONFIG, "GatlingInterceptorConfig.%s is deleted" % name)
