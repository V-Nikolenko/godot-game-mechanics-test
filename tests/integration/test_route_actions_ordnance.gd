## INTENT tests for Phase 15 t14 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.15; task plan
## docs/plans/cmxw5vw4b003bpk2x6cqraya3/3-plan.md): the Bomber's `mines` / `gravity_bomb` / `pursuit_bomb`, the Mine Layer's
## `lay` and the Missile Corvette's `salvo` route actions. Each launches exactly its count at the described times and
## positions through the root's own seam; mines rest where they were dropped; rockets fly at the point locked at the end of
## the telegraph; nothing launches with the hull out of view; `ordnance_tail` equals the numbers the scenes and configs
## author; the same route and player trajectory give the same launches; and the old rail fallbacks are gone.
##
## Hand-ticked at dt = 1/64 on the real scenes with a `RouteFollower` whose physics is off, in an Assault harness (view
## (0, 0)-(1280, 720)), except one 16x real-physics row (a route corvette never hits itself with its own salvo).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const BOMBER_PATH := "res://assault/scenes/enemies/bomber/bomber.tscn"
const LAYER_PATH := "res://assault/scenes/enemies/mine_layer/mine_layer.tscn"
const CORVETTE_PATH := "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn"
const BOMBER_CONFIG_PATH := "res://assault/scenes/enemies/bomber/bomber_config.tres"
const LAYER_CONFIG_PATH := "res://assault/scenes/enemies/mine_layer/mine_layer_config.tres"
const CORVETTE_CONFIG_PATH := "res://assault/scenes/enemies/missile_corvette/missile_corvette_config.tres"
const DT := 1.0 / 64.0
const EPS := 1e-6

const _SPEEDUP := 16  # tests/README.md -> Gate time rule 1
var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8
var _clock_scaled: bool = false


func after_each() -> void:
	_restore_clock()


# --- fixtures ------------------------------------------------------------------------------------------------------------

func _world() -> RefCounted:
	var h: RefCounted = HARNESS.assault()
	add_child_autofree(h.root)
	h.player.global_position = Vector2(640.0, 640.0)
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	return h


func _cue(time: float, action: StringName, params: Dictionary = {}) -> RouteCue:
	var c := RouteCue.new()
	c.time = time
	c.action = action
	c.params = params
	return c


## Left to right at `y` (view pixels), from x 300 to 900 at 100 px/s (6 s), facing its travel.
func _route(y: float, cues: Array, speed := 100.0) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(Vector2(300.0, y))
	c.add_point(Vector2(900.0, y))
	r.curve = c
	r.speed = speed
	r.cues.assign(cues)
	return r


func _ship(h: RefCounted, path: String, route: EnemyRoute, hand_ticked := true) -> BaseEnemy:
	var e := (load(path) as PackedScene).instantiate() as BaseEnemy
	var f := RouteFollower.new()
	f.route = route
	e.add_child(f)
	h.root.add_child(e)
	if hand_ticked:
		f.set_physics_process(false)
	return e


func _follower(e: Node) -> RouteFollower:
	for c in e.get_children():
		if c is RouteFollower:
			return c
	return null


func _ordnance(h: RefCounted) -> Array[EnemyOrdnance]:
	var out: Array[EnemyOrdnance] = []
	for c in h.root.get_children():
		if c is EnemyOrdnance:
			out.append(c)
	return out


func _rockets(h: RefCounted) -> Array[EnemyRocket]:
	var out: Array[EnemyRocket] = []
	for c in h.root.get_children():
		if c is EnemyRocket:
			out.append(c)
	return out


## Ticks the follower until its route clock reaches `until`. `before` (optional) runs before each tick with the time that tick
## will have; `after` (optional) after it with the route time.
func _run_to(f: RouteFollower, until: float, after: Callable = Callable(), before: Callable = Callable()) -> void:
	while until - f.route_time() > EPS:
		if before.is_valid():
			before.call(f.route_time() + DT)
		f._physics_process(DT)
		if after.is_valid():
			after.call(f.route_time())


## The first tick time at or after `t` on the 1/64 grid (the follower's cue / clock rule).
func _tick_at(t: float) -> float:
	return ceilf(t / DT - 1e-6) * DT


## Records [route time, node] for every new child of `kind` the root gains, tick by tick.
func _recorder(h: RefCounted, seen: Array, kind: String) -> Callable:
	return func(t: float) -> void:
		for c in h.root.get_children():
			var wanted: bool = c is EnemyRocket if kind == "rocket" else c is EnemyOrdnance
			if wanted:
				var known := false
				for s: Array in seen:
					if s[1] == c:
						known = true
						break
				if not known:
					seen.append([t, c, (c as Node2D).global_position])


# --- describe and ordnance_tail ---------------------------------------------------------------------------------------------

func test_each_scene_resolves_to_its_actions_file_and_describes_its_actions() -> void:
	var cases := {
		BOMBER_PATH: [&"mines", &"gravity_bomb", &"pursuit_bomb"],
		LAYER_PATH: [&"lay"],
		CORVETTE_PATH: [&"salvo"],
	}
	for path: String in cases:
		var scene := load(path) as PackedScene
		var expected_file := path.get_basename() + "_route_actions.gd"
		assert_true(RouteActions.script_for_scene(scene) == load(expected_file), "%s -> %s" % [path, expected_file])
		var d := RouteActions.describe_scene(scene)
		for action: StringName in cases[path]:
			assert_true(d.has(action), "%s describes %s" % [path, action])
			var info: Dictionary = d[action]
			assert_true(info["fires"], "%s fires" % action)
			assert_false(info["needs_stop"], "%s needs no stop" % action)
			assert_false(info["ends_route"], "%s does not end the route" % action)
			assert_true(info["ordnance_tail"] > 0.0 and not is_inf(float(info["ordnance_tail"])), "%s has a finite tail" % action)
		assert_true(d.has(&"wait"), "the generic actions stay")


func test_durations_come_from_the_shipped_configs() -> void:
	var bomber := RouteActions.describe_scene(load(BOMBER_PATH))
	assert_almost_eq(float(bomber[&"mines"]["duration"]), 3.0 * 0.25, EPS, "4 mines 0.25 s apart")
	assert_eq(float(bomber[&"gravity_bomb"]["duration"]), 0.0)
	assert_eq(float(bomber[&"pursuit_bomb"]["duration"]), 0.0)
	var lcfg := load(LAYER_CONFIG_PATH) as MineLayerConfig
	assert_almost_eq(float(RouteActions.describe_scene(load(LAYER_PATH))[&"lay"]["duration"]),
			float(lcfg.mines_per_pass - 1) * lcfg.mine_step / lcfg.lay_speed, EPS, "the brain's pass, in time")
	var ccfg := load(CORVETTE_CONFIG_PATH) as MissileCorvetteConfig
	assert_almost_eq(float(RouteActions.describe_scene(load(CORVETTE_PATH))[&"salvo"]["duration"]),
			ccfg.salvo_telegraph + float(maxi(ccfg.salvo_count, ccfg.warhead_salvo_count) - 1) * ccfg.salvo_gap, EPS)


## A child node's property as the scene authors it (read without instantiating).
func _scene_prop(scene: PackedScene, node: String, prop: StringName) -> Variant:
	var state := scene.get_state()
	for n in state.get_node_count():
		if String(state.get_node_path(n)) == node:
			for i in state.get_node_property_count(n):
				if state.get_node_property_name(n, i) == prop:
					return state.get_node_property_value(n, i)
	return null


func test_ordnance_tails_equal_the_scene_and_config_numbers() -> void:
	# Literal pins of the shipped results (review round 1, finding 4a): a formula change shows here.
	var bomber := RouteActions.describe_scene(load(BOMBER_PATH))
	var layer := RouteActions.describe_scene(load(LAYER_PATH))
	var corvette := RouteActions.describe_scene(load(CORVETTE_PATH))
	assert_almost_eq(float(bomber[&"mines"]["ordnance_tail"]), 8.45, EPS, "mines: life 8 + warning 0.25 + chain 0.2")
	assert_almost_eq(float(bomber[&"gravity_bomb"]["ordnance_tail"]), 16.0, EPS, "the gravity bomb's backstop")
	assert_almost_eq(float(bomber[&"pursuit_bomb"]["ordnance_tail"]), 10.0, EPS, "the pursuit bomb's backstop")
	assert_almost_eq(float(layer[&"lay"]["ordnance_tail"]), 9.45, EPS, "lay: Assault life 9 + warning 0.25 + chain 0.2")
	assert_almost_eq(float(corvette[&"salvo"]["ordnance_tail"]), 7.0, EPS, "the delayed warhead's 7 s")

	# The same numbers recomputed from the scenes and configs as they author them.
	var bcfg := load(BOMBER_CONFIG_PATH) as BomberConfig
	var max_chain := 0.0
	for v: int in EnemyMine.Variant.values():
		var vs := EnemyMineScenes.scene_for(v)
		if vs != null:
			var ch: Variant = _scene_prop(vs, ".", &"chain_delay")
			max_chain = maxf(max_chain, float(ch) if ch != null else 0.2)
	assert_almost_eq(max_chain, 0.2, EPS, "sanity: the chain mine's 0.2 s is the longest chain delay")
	var mine := load("res://assault/scenes/projectiles/enemy_ordnance/mine.tscn") as PackedScene
	var fz0: Variant = _scene_prop(mine, ".", &"fizzle_time")
	var fizzle := float(fz0) if fz0 != null else 0.3
	var backstop := float(_scene_prop(mine, "./ProjectileLifetime", &"max_time"))
	assert_eq(backstop, 10.0, "sanity: the mine backstop")
	var expect_mines := minf(bcfg.mine_life + maxf(fizzle, bcfg.mine_warning + max_chain), backstop)
	assert_almost_eq(float(bomber[&"mines"]["ordnance_tail"]), expect_mines, EPS, "life + its longest end, capped")
	assert_gt(float(bomber[&"mines"]["ordnance_tail"]), bcfg.mine_life, "never shorter than the life itself")
	assert_eq(float(bomber[&"gravity_bomb"]["ordnance_tail"]),
			float(_scene_prop(load("res://assault/scenes/projectiles/enemy_ordnance/gravity_bomb.tscn"), "./ProjectileLifetime", &"max_time")))
	assert_eq(float(bomber[&"pursuit_bomb"]["ordnance_tail"]),
			float(_scene_prop(load("res://assault/scenes/projectiles/enemy_ordnance/pursuit_bomb.tscn"), "./ProjectileLifetime", &"max_time")))

	var lcfg := load(LAYER_CONFIG_PATH) as MineLayerConfig
	var worst := 0.0
	for v: EnemyMine.Variant in [EnemyMine.Variant.PROXIMITY, EnemyMine.Variant.CHAIN, EnemyMine.Variant.PULSE, EnemyMine.Variant.HOMING]:
		var vs := EnemyMineScenes.scene_for(v)
		var w: Variant = _scene_prop(vs, ".", &"warning_time")
		var fz: Variant = _scene_prop(vs, ".", &"fizzle_time")
		var end := maxf(float(fz) if fz != null else 0.3, (float(w) if w != null else 1.0) + max_chain)
		worst = maxf(worst, minf(lcfg.assault_mine_life + end, float(_scene_prop(vs, "./ProjectileLifetime", &"max_time"))))
	assert_almost_eq(float(layer[&"lay"]["ordnance_tail"]), worst, EPS, "the worst of the four variants at the Assault life")

	var rockets := 0.0
	for k: EnemyRocket.Kind in [EnemyRocket.Kind.DUMB, EnemyRocket.Kind.PURSUIT, EnemyRocket.Kind.CLUSTER, EnemyRocket.Kind.WARHEAD]:
		rockets = maxf(rockets, float(_scene_prop(EnemyRocketScenes.scene_for(k), ".", &"max_time")))
	var sp: Variant = _scene_prop(EnemyRocketScenes.CLUSTER, ".", &"split_time")
	rockets = maxf(rockets, (float(sp) if sp != null else 2.0) + float(_scene_prop(EnemyRocketScenes.SUBMUNITION, ".", &"max_time")))
	assert_almost_eq(float(corvette[&"salvo"]["ordnance_tail"]), rockets, EPS)


## One dropped Bomber mine (via `mines`), hand-ticked from its drop. `set_off_at` (s of its clock): the player sets it off
## then (the trigger poll, written as the poll would); `chain_at` (s since it started warning): a CHAIN mine's blast reaches
## it then, with the longest chain delay any mine authors. Returns its life from the drop to `expired`, in s.
func _mine_life_until_expired(set_off_at: float, chain_at: float) -> float:
	var h := _world()
	h.player.global_position = Vector2(640.0, 5000.0)  # never near it: only the test sets it off
	var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(0.5, &"mines", {"count": 1})]))
	_run_to(_follower(e), 0.5)
	var mines := _ordnance(h)
	assert_eq(mines.size(), 1, "sanity: one mine dropped")
	if mines.is_empty():
		return INF
	var m := mines[0] as EnemyMine
	m.get_node("ProjectileLifetime").set_physics_process(false)
	var ended := [false]
	m.expired.connect(func() -> void: ended[0] = true)
	var t := 0.0
	var warned_at := -1.0
	var chained := false
	while not ended[0] and t < 60.0:
		if set_off_at >= 0.0 and warned_at < 0.0 and t - set_off_at >= -EPS:
			m.set(&"_warning", true)
			m.set(&"_warning_clock", 0.0)
			warned_at = t
		if chain_at >= 0.0 and warned_at >= 0.0 and not chained and t - warned_at - chain_at >= -EPS:
			m.chain_trigger(EnemyMineScenes.max_chain_delay())
			chained = true
		m._physics_process(DT)
		t += DT
	_retire(h)
	return t


func test_a_mines_tail_bounds_its_real_end() -> void:
	var cfg := load(BOMBER_CONFIG_PATH) as BomberConfig
	var tail := float(RouteActions.describe_scene(load(BOMBER_PATH))[&"mines"]["ordnance_tail"])
	var last := cfg.mine_life - DT  # the last tick before its life runs out
	var alone := _mine_life_until_expired(-1.0, -1.0)
	var set_off := _mine_life_until_expired(last, -1.0)
	var chained := _mine_life_until_expired(last, cfg.mine_warning - DT)
	assert_almost_eq(alone, cfg.mine_life + 0.3, 2.0 * DT, "sanity: left alone it fizzles at its life")
	assert_gt(chained, set_off, "sanity: a chain late in the warning is the longest end")
	assert_gt(chained, cfg.mine_life + cfg.mine_warning, "sanity: longer than life + warning (the old tail)")
	for pair: Array in [["left alone", alone], ["set off on its last tick", set_off], ["chained while warning", chained]]:
		assert_lte(float(pair[1]), tail + DT, "%s: ends inside the tail (%.3f s of %.3f)" % [pair[0], pair[1], tail])


func test_a_mine_that_never_fizzles_has_an_endless_tail() -> void:
	assert_true(is_inf(EnemyMineScenes.tail_of(EnemyMine.Variant.PROXIMITY, 0.0)), "life 0 = never ends")
	assert_almost_eq(EnemyMineScenes.tail_of(EnemyMine.Variant.PROXIMITY, 100.0), 10.0, EPS, "the backstop caps a long life")


# --- the Bomber -----------------------------------------------------------------------------------------------------------

func test_bomber_mines_drop_exactly_four_at_the_spacing_and_rest_where_dropped() -> void:
	var h := _world()
	var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(1.0, &"mines")]))
	var f := _follower(e)
	var light := e.get_node("StateLight") as StateLight
	var seen: Array = []
	var lights: Array = []
	var hulls: Array = []
	var rec := _recorder(h, seen, "ordnance")
	_run_to(f, 2.5, func(t: float) -> void:
		var before := seen.size()
		rec.call(t)
		if seen.size() > before:
			hulls.append(e.global_position)
		lights.append([t, light.get_state()]))
	assert_eq(seen.size(), 4, "exactly four mines")
	for k in seen.size():
		var expect_t := 1.0 + 0.25 * k
		assert_almost_eq(float(seen[k][0]), expect_t, EPS, "mine %d at the cue + %d x 0.25 s" % [k, k])
		var o := seen[k][1] as EnemyOrdnance
		assert_eq(o.kind, EnemyOrdnance.Kind.MINE)
		assert_almost_eq((seen[k][2] as Vector2).distance_to(hulls[k]), 0.0, 1e-3, "mine %d dropped at the hull" % k)
		assert_almost_eq((hulls[k] as Vector2).distance_to(Vector2(300.0 + 100.0 * expect_t, 200.0)), 0.0, 0.05,
				"sanity: the hull is where its route puts it")
	for _i in int(1.5 / DT):
		for s: Array in seen:
			(s[1] as EnemyOrdnance)._physics_process(DT)
	for s: Array in seen:
		assert_almost_eq((s[1] as Node2D).global_position.distance_to(s[2]), 0.0, 1e-4, "it rests where it was dropped")
	for l: Array in lights:
		var t := float(l[0])
		if t > 1.0 - EPS and t < 1.75 - EPS:
			assert_eq(int(l[1]), StateLight.State.ARMED, "ARMED while dropping (t %.3f)" % t)
		elif t > 1.75 + EPS:
			assert_eq(int(l[1]), StateLight.State.OFF, "OFF after (t %.3f)" % t)


func test_bomber_mines_take_count_and_spacing_params() -> void:
	var h := _world()
	var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(0.5, &"mines", {"count": 2, "spacing": 0.5})]))
	var seen: Array = []
	_run_to(_follower(e), 3.0, _recorder(h, seen, "ordnance"))
	assert_eq(seen.size(), 2)
	assert_almost_eq(float(seen[1][0]) - float(seen[0][0]), 0.5, EPS)


func test_bomber_gravity_bomb_leaves_along_the_nose_at_the_config_or_cue_speed() -> void:
	var cfg := load(BOMBER_CONFIG_PATH) as BomberConfig
	for speed: float in [0.0, 200.0]:
		var h := _world()
		h.player.global_position = Vector2(300.0, 640.0)  # behind the hull's nose at the drop (hull x 400)
		var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(1.0, &"gravity_bomb", {"speed": speed})]))
		var seen: Array = []
		_run_to(_follower(e), 1.5, _recorder(h, seen, "ordnance"))
		assert_eq(seen.size(), 1, "one bomb")
		if seen.is_empty():
			continue
		var bomb := seen[0][1] as EnemyOrdnance
		assert_eq(bomb.kind, EnemyOrdnance.Kind.GRAVITY_BOMB)
		assert_almost_eq(float(seen[0][0]), 1.0, EPS, "on the cue tick")
		assert_almost_eq(bomb.heading().distance_to(Vector2.RIGHT), 0.0, 1e-4, "along the nose (the route travels right)")
		var before := bomb.global_position
		bomb._physics_process(0.5)
		var expect := (cfg.gravity_bomb_speed if speed == 0.0 else speed) * 0.5
		assert_almost_eq(bomb.global_position.distance_to(before), expect, 0.01, "at speed %.0f" % (expect * 2.0))
		# The player is behind the nose: the bomb is aimed at the release floor for its speed (120 and 140 px).
		var reach := (bomb.get(&"_target_point") as Vector2).distance_to(seen[0][2] as Vector2)
		assert_almost_eq(reach, maxf(cfg.gravity_release_lead, cfg.trigger_radius + expect * 2.0 * cfg.gravity_bomb_arm_delay),
				1e-3, "aimed at the release floor for %.0f px/s" % (expect * 2.0))


func test_bomber_pursuit_bomb_heads_for_the_led_player_point() -> void:
	var cfg := load(BOMBER_CONFIG_PATH) as BomberConfig
	var h := _world()
	h.player.velocity = Vector2(200.0, 0.0)
	var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(1.0, &"pursuit_bomb")]))
	var seen: Array = []
	_run_to(_follower(e), 1.0, _recorder(h, seen, "ordnance"))
	assert_eq(seen.size(), 1, "one bomb")
	if seen.is_empty():
		return
	var bomb := seen[0][1] as EnemyOrdnance
	assert_eq(bomb.kind, EnemyOrdnance.Kind.PURSUIT_BOMB)
	var target := Vector2(640.0, 640.0) + Vector2(200.0, 0.0) * cfg.pursuit_lead
	assert_almost_eq(bomb.heading().distance_to((target - (seen[0][2] as Vector2)).normalized()), 0.0, 1e-4,
			"toward player + v x pursuit_lead")
	assert_almost_eq((bomb.get(&"_target_point") as Vector2).distance_to(target), 0.0, 1e-3)
	assert_almost_eq(float(bomb.get(&"_launch_speed")), cfg.pursuit_launch_speed, EPS)


# --- the Mine Layer -------------------------------------------------------------------------------------------------------

func test_lay_drops_the_count_at_the_interval_and_each_mine_rests_at_the_dispenser() -> void:
	var cfg := load(LAYER_CONFIG_PATH) as MineLayerConfig
	var h := _world()
	var e := _ship(h, LAYER_PATH, _route(200.0, [_cue(1.0, &"lay", {"variant": &"CHAIN"})])) as MineLayer
	var f := _follower(e)
	var seen: Array = []
	var dispensers: Array = []
	var rec := _recorder(h, seen, "ordnance")
	_run_to(f, 5.0, func(t: float) -> void:
		var before := seen.size()
		rec.call(t)
		if seen.size() > before:
			dispensers.append(e.dispenser.global_position))
	var interval := cfg.mine_step / cfg.lay_speed
	assert_eq(seen.size(), cfg.mines_per_pass, "the config's count")
	for k in seen.size():
		assert_almost_eq(float(seen[k][0]), 1.0 + _tick_at(k * interval), EPS, "mine %d on the first tick at or after k x interval" % k)
		var m := seen[k][1] as EnemyMine
		assert_eq(m.variant, EnemyMine.Variant.CHAIN, "the cue's variant")
		assert_eq(m.mine_life, cfg.assault_mine_life, "the Assault life")
		assert_almost_eq((seen[k][2] as Vector2).distance_to(dispensers[k]), 0.0, 1e-3, "dropped at the dispenser")
	for _i in int(1.0 / DT):
		for s: Array in seen:
			(s[1] as EnemyOrdnance)._physics_process(DT)
	for s: Array in seen:
		assert_almost_eq((s[1] as Node2D).global_position.distance_to(s[2]), 0.0, 1e-4, "it rests where it was dropped")


func test_lay_opens_the_hatch_while_laying_and_closes_it_after() -> void:
	var cfg := load(LAYER_CONFIG_PATH) as MineLayerConfig
	var h := _world()
	var e := _ship(h, LAYER_PATH, _route(200.0, [_cue(1.0, &"lay", {"count": 3, "interval": 0.5})])) as MineLayer
	var f := _follower(e)
	_run_to(f, 1.0 + cfg.hatch_seconds + DT)
	assert_almost_eq(e.hatch_open(), 1.0, EPS, "open hatch_seconds into the lay")
	assert_true((f.actions() as RouteActions).busy(), "still laying")
	_run_to(f, 2.0 + cfg.hatch_seconds + 2.0 * DT)
	assert_false((f.actions() as RouteActions).busy(), "done after the third mine")
	assert_almost_eq(e.hatch_open(), 0.0, EPS, "closed again hatch_seconds after")
	assert_eq((e.get_node("StateLight") as StateLight).get_state(), StateLight.State.OFF)


func test_lay_refuses_a_variant_a_route_may_not_lay() -> void:
	var h := _world()
	var e := _ship(h, LAYER_PATH, _route(200.0, [_cue(1.0, &"lay", {"variant": &"EMP"}), _cue(1.5, &"lay", {"variant": &"DRIFTING"})]))
	var f := _follower(e)
	_run_to(f, 3.0)
	assert_eq(_ordnance(h).size(), 0, "EMP and DRIFTING are refused")
	var a := f.actions() as RouteActions
	assert_true(a.start(&"lay", {"variant": EnemyMine.Variant.PULSE, "count": 1}), "an int variant is fine")


func test_a_default_pulse_lay_falls_back_to_proximity_when_its_pool_runs_dry() -> void:
	var cfg := load(LAYER_CONFIG_PATH) as MineLayerConfig
	var h := _world()
	var e := _ship(h, LAYER_PATH, _route(200.0, [_cue(0.5, &"lay", {"variant": &"PULSE"})]))
	var pool_size := (e.get_node("PulsePool") as BulletPool).pool_size
	assert_eq(pool_size, 5, "sanity: the Pulse pool holds 5")
	assert_eq(cfg.mines_per_pass, 6, "sanity: a default pass is 6")
	var seen: Array = []
	_run_to(_follower(e), 4.0, _recorder(h, seen, "ordnance"))
	assert_eq(seen.size(), 6, "every slot laid")
	for k in seen.size():
		var expect := EnemyMine.Variant.PULSE if k < pool_size else EnemyMine.Variant.PROXIMITY
		assert_eq((seen[k][1] as EnemyMine).variant, expect, "mine %d is %s" % [k, EnemyMine.Variant.keys()[expect]])


func test_a_slow_gravity_bomb_cue_is_raised_to_the_bomb_scenes_floor() -> void:
	var floor_speed: float = load("res://assault/scenes/enemies/bomber/bomber_route_actions.gd").min_gravity_bomb_speed()
	assert_almost_eq(floor_speed, 1800.0 / 16.0, EPS, "max_distance / max_time of gravity_bomb.tscn")
	var h := _world()
	var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(0.5, &"gravity_bomb", {"speed": 60.0})]))
	_run_to(_follower(e), 0.5)
	var bombs := _ordnance(h)
	assert_eq(bombs.size(), 1, "one bomb")
	if bombs.is_empty():
		return
	var before := bombs[0].global_position
	bombs[0]._physics_process(0.5)
	assert_almost_eq(bombs[0].global_position.distance_to(before), floor_speed * 0.5, 0.01, "at the floor, not 60 px/s")


# --- the Missile Corvette ---------------------------------------------------------------------------------------------------

func test_salvo_telegraphs_then_fires_every_rocket_at_the_locked_point() -> void:
	var cfg := load(CORVETTE_CONFIG_PATH) as MissileCorvetteConfig
	var h := _world()
	var e := _ship(h, CORVETTE_PATH, _route(200.0, [_cue(1.0, &"salvo")])) as MissileCorvette
	var f := _follower(e)
	var a := f.actions()
	var light := e.get_node("StateLight") as StateLight
	var lamp := e.get_node("Tubes/TubeLightL") as Sprite2D
	var seen: Array = []
	var tubes: Array = []
	var lock_tick := 1.0 + _tick_at(cfg.salvo_telegraph)
	var lock_seen: Array = []  # a lambda captures a local by value: the player's position at the lock goes in here
	var rec := _recorder(h, seen, "rocket")
	var states: Array = []
	_run_to(f, 3.0, func(t: float) -> void:
		var before := seen.size()
		rec.call(t)
		if seen.size() > before:
			tubes.append([e.get_node("Tubes/TubeL").global_position, e.get_node("Tubes/TubeR").global_position])
		states.append([t, light.get_state(), lamp.modulate.a]),
		func(t: float) -> void:
			# The player keeps moving, before and after the lock.
			h.player.global_position = Vector2(200.0 + 150.0 * t, 640.0)
			if absf(t - lock_tick) < EPS:
				lock_seen.append(h.player.global_position))
	var player_at_lock: Vector2 = lock_seen[0] if lock_seen.size() == 1 else Vector2.INF
	assert_eq(seen.size(), cfg.salvo_count, "the brain's DUMB salvo size")
	assert_true(player_at_lock.is_finite(), "sanity: the lock tick ran")
	assert_almost_eq(a.lock_point().distance_to(player_at_lock), 0.0, 1e-3, "locked on the player at the telegraph's end")
	for i in seen.size():
		var r := seen[i][1] as EnemyRocket
		assert_eq(r.kind, EnemyRocket.Kind.DUMB)
		assert_almost_eq(float(seen[i][0]), 1.0 + _tick_at(cfg.salvo_telegraph + i * cfg.salvo_gap), EPS, "rocket %d time" % i)
		assert_almost_eq(r.aim_point().distance_to(player_at_lock), 0.0, 1e-3, "rocket %d flies at the locked point" % i)
		var tube: Vector2 = tubes[i][i % 2]
		assert_almost_eq((seen[i][2] as Vector2).distance_to(tube), 0.0, 1e-3, "rocket %d leaves tube %d (alternating)" % [i, i % 2])
	for s: Array in states:
		var t := float(s[0])
		if t > 1.0 + EPS and t < lock_tick - EPS:
			assert_eq(int(s[1]), StateLight.State.CHARGING, "CHARGING through the telegraph (t %.3f)" % t)
		elif t > lock_tick - EPS and float(seen[-1][0]) - t > EPS:
			assert_eq(int(s[1]), StateLight.State.ARMED, "ARMED through the salvo (t %.3f)" % t)
		elif t > float(seen[-1][0]) - EPS:
			assert_eq(int(s[1]), StateLight.State.OFF, "OFF after (t %.3f)" % t)
			assert_almost_eq(float(s[2]), 0.0, 1e-4, "the lamps dark after")


func test_a_warhead_salvo_is_a_pair_across_the_locked_point() -> void:
	var cfg := load(CORVETTE_CONFIG_PATH) as MissileCorvetteConfig
	var h := _world()
	var e := _ship(h, CORVETTE_PATH, _route(200.0, [_cue(1.0, &"salvo", {"kind": &"WARHEAD"})]))
	var f := _follower(e)
	_run_to(f, 3.0)
	var rs := _rockets(h)
	assert_eq(rs.size(), cfg.warhead_salvo_count, "the brain's warhead count")
	if rs.size() < 2:
		return
	var lock: Vector2 = f.actions().lock_point()
	for r in rs:
		assert_eq(r.kind, EnemyRocket.Kind.WARHEAD)
		assert_almost_eq(r.aim_point().distance_to(lock), cfg.warhead_offset, 1e-3, "warhead_offset from the lock")
	assert_lt((rs[0].aim_point() - lock).dot(rs[1].aim_point() - lock), 0.0, "on opposite sides")


func test_salvo_takes_kind_count_gap_and_telegraph_params() -> void:
	var h := _world()
	var e := _ship(h, CORVETTE_PATH, _route(200.0, [_cue(1.0, &"salvo",
			{"kind": &"PURSUIT", "count": 5, "gap": 0.125, "telegraph": 0.25})]))
	var seen: Array = []
	_run_to(_follower(e), 3.0, _recorder(h, seen, "rocket"))
	assert_eq(seen.size(), 5)
	for i in seen.size():
		assert_eq((seen[i][1] as EnemyRocket).kind, EnemyRocket.Kind.PURSUIT)
		assert_almost_eq(float(seen[i][0]), 1.25 + 0.125 * i, EPS)
	var a := _follower(e).actions() as RouteActions
	assert_false(a.start(&"salvo", {"kind": &"SUBMUNITION"}), "a submunition is no salvo kind")


# --- out of view, cancel, determinism ---------------------------------------------------------------------------------------

func _launch_count(y: float) -> int:
	var h := _world()
	var b := _ship(h, BOMBER_PATH, _route(y, [_cue(0.5, &"mines"), _cue(1.5, &"gravity_bomb"), _cue(2.0, &"pursuit_bomb")]))
	var l := _ship(h, LAYER_PATH, _route(y, [_cue(0.5, &"lay", {"count": 3, "interval": 0.25})]))
	var c := _ship(h, CORVETTE_PATH, _route(y, [_cue(0.5, &"salvo")]))
	for _i in int(3.0 / DT):
		for e in [b, l, c]:
			_follower(e)._physics_process(DT)
	var n := _ordnance(h).size() + _rockets(h).size()
	_retire(h)
	return n


func test_nothing_launches_with_the_hull_out_of_view() -> void:
	assert_eq(_launch_count(-200.0), 0, "above the view: no mine, bomb or rocket")
	assert_eq(_launch_count(200.0), 4 + 1 + 1 + 3 + 3, "control: the same cues in view launch everything")


func test_cancel_stops_a_running_salvo_and_lay() -> void:
	var h := _world()
	var c := _ship(h, CORVETTE_PATH, _route(200.0, [_cue(1.0, &"salvo")])) as MissileCorvette
	var l := _ship(h, LAYER_PATH, _route(260.0, [_cue(1.0, &"lay", {"count": 5, "interval": 0.25})])) as MineLayer
	var fc := _follower(c)
	var fl := _follower(l)
	var cfg := load(CORVETTE_CONFIG_PATH) as MissileCorvetteConfig
	var mid := 1.0 + cfg.salvo_telegraph + cfg.salvo_gap * 0.5  # after the first rocket, before the second
	while mid - fc.route_time() > EPS:
		fc._physics_process(DT)
		fl._physics_process(DT)
	assert_eq(_rockets(h).size(), 1, "sanity: one rocket out")
	var mines := _ordnance(h).size()
	assert_gt(mines, 0, "sanity: mines laid")
	fc.actions().cancel()
	fl.actions().cancel()
	for _i in int(2.0 / DT):
		fc._physics_process(DT)
		fl._physics_process(DT)
	assert_eq(_rockets(h).size(), 1, "no rocket after the cancel")
	assert_eq(_ordnance(h).size(), mines, "no mine after the cancel")
	assert_eq((c.get_node("StateLight") as StateLight).get_state(), StateLight.State.OFF)
	assert_almost_eq((c.get_node("Tubes/TubeLightL") as Sprite2D).modulate.a, 0.0, 1e-4, "lamps dark")
	assert_almost_eq(l.hatch_open(), 0.0, EPS, "hatch shut")


func _replay() -> Array:
	var h := _world()
	var b := _ship(h, BOMBER_PATH, _route(200.0, [_cue(0.5, &"mines"), _cue(1.5, &"pursuit_bomb")]))
	var c := _ship(h, CORVETTE_PATH, _route(300.0, [_cue(0.4, &"salvo", {"kind": &"WARHEAD"}), _cue(2.0, &"salvo")]))
	var out: Array = []
	var known: Dictionary = {}
	var t := 0.0
	for i in int(3.5 / DT):
		t = (i + 1) * DT
		h.player.global_position = Vector2(640.0 + 200.0 * sin(t * 1.7), 600.0 - 40.0 * t)
		h.player.velocity = Vector2(340.0 * cos(t * 1.7), -40.0)
		_follower(b)._physics_process(DT)
		_follower(c)._physics_process(DT)
		for n in h.root.get_children():
			if (n is EnemyOrdnance or n is EnemyRocket) and not known.has(n):
				known[n] = true
				var aim: Vector2 = (n as EnemyRocket).aim_point() if n is EnemyRocket else (n.get(&"_target_point") as Vector2)
				out.append([i, n.get_class(), (n as Node2D).global_position, aim])
	_retire(h)
	return out


## Takes a world out of the tree (autofree still frees it), so the next world's player is the only one in group `player`.
func _retire(h: RefCounted) -> void:
	h.root.get_parent().remove_child(h.root)


func test_the_same_route_and_player_path_give_the_same_launches() -> void:
	var first := _replay()
	var second := _replay()
	assert_eq(first.size(), 4 + 1 + 2 + 3, "sanity: everything launched")
	assert_eq(second.size(), first.size())
	for i in mini(first.size(), second.size()):
		assert_eq(first[i][0], second[i][0], "launch %d on the same tick" % i)
		assert_eq(first[i][2], second[i][2], "launch %d at the same point" % i)
		assert_eq(first[i][3], second[i][3], "launch %d at the same aim" % i)



# --- the Bomber's bay (Phase 17 t5) ----------------------------------------------------------------------------------------

## Ticks the follower to `until` and records `[route time, light, bay open]` after every tick.
func _bay_trace(e: BaseEnemy, until: float) -> Array:
	var out: Array = []
	var light := e.get_node("StateLight") as StateLight
	var bomber := e as Bomber
	_run_to(_follower(e), until, func(t: float) -> void:
		out.append([t, light.get_state(), bomber.is_bay_open()]))
	return out


## Every traced tick in [from, to) shows `light` and the bay `open`.
func _assert_span(trace: Array, from: float, to: float, light: int, open: bool, what: String) -> void:
	var checked := 0
	var bad: Array = []
	for row: Array in trace:
		var t := float(row[0])
		if t > from - EPS and t < to - EPS:
			checked += 1
			if int(row[1]) != light or bool(row[2]) != open:
				bad.append(row)
	assert_gt(checked, 0, "%s: ticks in [%.3f, %.3f)" % [what, from, to])
	assert_eq(bad, [], what)


func test_bay_is_described_as_a_half_second_cue_that_fires_nothing() -> void:
	var info: Dictionary = RouteActions.describe_scene(load(BOMBER_PATH))[&"bay"]
	assert_almost_eq(float(info["duration"]), 0.5, EPS)
	assert_false(info["fires"])
	assert_false(info["needs_stop"])
	assert_false(info["ends_route"])
	assert_almost_eq(float(info["ordnance_tail"]), 0.0, EPS)


func test_bay_opens_and_shows_yellow_for_its_seconds() -> void:
	for seconds: float in [0.5, 0.25]:
		var h := _world()
		var params := {} if seconds == 0.5 else {"seconds": seconds}
		var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(1.0, &"bay", params)]))
		var trace := _bay_trace(e, 2.0)
		_assert_span(trace, DT, 1.0, StateLight.State.OFF, false, "closed before the cue")
		_assert_span(trace, 1.0, 1.0 + seconds, StateLight.State.CHARGING, true, "open and yellow for %.2f s" % seconds)
		_assert_span(trace, 1.0 + seconds, 2.0, StateLight.State.OFF, false, "closed and unlit after")
		assert_eq(_ordnance(h).size(), 0, "a bay cue drops nothing")


func test_mines_hold_the_bay_open_and_a_bay_during_them_stays_red() -> void:
	var h := _world()
	# bay 0.5..0.9, mines 0.9..1.65 (four at 0.25 s), bay again inside them.
	var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(0.5, &"bay", {"seconds": 0.4}), _cue(0.9, &"mines"),
			_cue(1.2, &"bay", {"seconds": 0.2})]))
	var trace := _bay_trace(e, 2.5)
	_assert_span(trace, 0.5, _tick_at(0.9), StateLight.State.CHARGING, true, "yellow from the bay cue to the mines")
	_assert_span(trace, _tick_at(0.9), 1.65, StateLight.State.ARMED, true, "red and open while the mines drop, bay cue or not")
	_assert_span(trace, _tick_at(1.65), 2.5, StateLight.State.OFF, false, "closed after the last mine")


func test_a_bay_that_outlasts_the_mines_goes_back_to_yellow() -> void:
	var h := _world()
	var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(0.5, &"mines", {"count": 2}), _cue(0.625, &"bay", {"seconds": 1.0})]))
	var trace := _bay_trace(e, 2.5)
	_assert_span(trace, 0.5, 0.75, StateLight.State.ARMED, true, "red while the mines drop")
	_assert_span(trace, 0.75, 1.625, StateLight.State.CHARGING, true, "then the bay cue's yellow")
	_assert_span(trace, 1.625, 2.5, StateLight.State.OFF, false, "then closed")


func test_a_bomb_drop_opens_the_bay_for_a_moment_after_it() -> void:
	for action: StringName in [&"gravity_bomb", &"pursuit_bomb"]:
		var h := _world()
		var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(1.0, action)]))
		var trace := _bay_trace(e, 2.0)
		_assert_span(trace, DT, 1.0, StateLight.State.OFF, false, "%s: closed before" % action)
		_assert_span(trace, 1.0, _tick_at(1.4), StateLight.State.OFF, true, "%s: open 0.4 s after the drop" % action)
		_assert_span(trace, _tick_at(1.4), 2.0, StateLight.State.OFF, false, "%s: closed again" % action)
	var out := _world()
	var high := _ship(out, BOMBER_PATH, _route(-200.0, [_cue(1.0, &"gravity_bomb")]))
	_assert_span(_bay_trace(high, 1.3), DT, 1.3, StateLight.State.OFF, false, "nothing dropped out of view, nothing opened")


## The level-1 shape: the bay cue 0.5 s before the bomb ends on the drop's tick, and the doors never shut between them.
func test_a_bay_cue_ahead_of_a_bomb_keeps_the_doors_open_through_the_drop() -> void:
	var h := _world()
	var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(1.0, &"bay"), _cue(1.5, &"gravity_bomb")]))
	var trace := _bay_trace(e, 2.5)
	_assert_span(trace, 1.0, 1.5, StateLight.State.CHARGING, true, "yellow ahead of the bomb")
	_assert_span(trace, 1.5, _tick_at(1.9), StateLight.State.OFF, true, "open through the drop")
	_assert_span(trace, _tick_at(1.9), 2.5, StateLight.State.OFF, false, "then closed")


func test_an_emp_closes_the_bay_and_turns_the_light_off() -> void:
	var h := _world()
	var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(1.0, &"bay")])) as Bomber
	var f := _follower(e)
	var light := e.get_node("StateLight") as StateLight
	_run_to(f, 1.25)
	assert_true(e.is_bay_open(), "sanity: open")
	assert_eq(light.get_state(), StateLight.State.CHARGING, "sanity: yellow")
	e.apply_emp(0.5, e)
	var lit := 0
	for _i in int(1.5 / DT):
		f._physics_process(DT)
		if e.is_bay_open() or light.get_state() != StateLight.State.OFF:
			lit += 1
	assert_false(e.is_emp_disrupted(), "sanity: the window is over")
	assert_eq(lit, 0, "closed and unlit from the first held tick on, and it does not reopen")


func test_cancel_closes_the_bay_after_a_drop() -> void:
	var h := _world()
	var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(1.0, &"pursuit_bomb")])) as Bomber
	var f := _follower(e)
	_run_to(f, 1.125)
	assert_true(e.is_bay_open(), "sanity: open after the drop")
	f.actions().cancel()
	assert_false(e.is_bay_open())
	assert_false((f.actions() as RouteActions).busy())


# --- the rail fallbacks are gone ------------------------------------------------------------------------------------------

func test_the_rail_fallbacks_are_gone() -> void:
	for cfg: Object in [load(BOMBER_CONFIG_PATH), load(LAYER_CONFIG_PATH), load(CORVETTE_CONFIG_PATH)]:
		for p: Dictionary in cfg.get_property_list():
			assert_false(String(p["name"]).begins_with("rail_"), "%s has no rail field (%s)" % [cfg.resource_path, p["name"]])
	var h := _world()
	var ships: Array = []
	for path: String in [BOMBER_PATH, LAYER_PATH, CORVETTE_PATH]:
		var e := _ship(h, path, _route(200.0, []))
		e.set_process(true)
		ships.append(e)
	for _i in int(3.0 / DT):
		for e: BaseEnemy in ships:
			_follower(e)._physics_process(DT)
	await wait_frames(2)  # a stray `_process` clock would run here too
	assert_eq(_ordnance(h).size() + _rockets(h).size(), 0, "a route ship with no cue launches nothing")
	for e: BaseEnemy in ships:
		assert_true(e.is_ai_suspended(), "sanity: the route suspended %s" % e.name)


# --- ordnance outlives its dropper; a route corvette never hits itself ------------------------------------------------------

func test_a_route_bombers_bomb_outlives_the_bomber() -> void:
	var h := _world()
	var e := _ship(h, BOMBER_PATH, _route(200.0, [_cue(0.5, &"gravity_bomb")]))
	_run_to(_follower(e), 0.6)
	var bombs := _ordnance(h)
	assert_eq(bombs.size(), 1, "sanity: one bomb in flight")
	if bombs.is_empty():
		return
	var bomb := bombs[0]
	e.health.decrease(e.health.current_health)
	await wait_frames(3)
	assert_true(not is_instance_valid(e) or e.is_queued_for_deletion() or not e.is_inside_tree(), "sanity: the bomber is gone")
	assert_true(is_instance_valid(bomb) and bomb.is_inside_tree() and not bomb.is_queued_for_deletion(), "the bomb is still in the level")


func _scale_clock() -> void:
	if _clock_scaled:
		return
	_saved_time_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_max_steps = Engine.max_physics_steps_per_frame
	_clock_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_max_steps * _SPEEDUP
	Engine.time_scale = _saved_time_scale * _SPEEDUP


func _restore_clock() -> void:
	if not _clock_scaled:
		return
	_clock_scaled = false
	Engine.time_scale = _saved_time_scale
	Engine.physics_ticks_per_second = _saved_ticks
	Engine.max_physics_steps_per_frame = _saved_max_steps


## Real physics: a corvette flying a route straight down at 330 px/s fires a DUMB salvo down its own path. Its rockets start
## at launch speed plus the observed route speed and arm only once clear of the hull, so it keeps its health, each rocket only
## pulls away and each arms (the intent of the deleted railed-fallback row, on a route).
func test_a_route_corvette_never_hits_itself_with_its_salvo() -> void:
	var h := _world()
	h.player.global_position = Vector2(640.0, 1400.0)
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(Vector2(640.0, 60.0))
	c.add_point(Vector2(640.0, 700.0))
	r.curve = c
	r.speed = 330.0
	r.cues.assign([_cue(0.1, &"salvo")])
	var e := _ship(h, CORVETTE_PATH, r, false) as MissileCorvette
	var start_hp := e.health.current_health
	_scale_clock()
	var seen: Dictionary = {}
	var grew := true
	var speed_reads: Array[Vector2] = []
	var elapsed := 0.0
	while elapsed < 1.6:
		await get_tree().physics_frame
		elapsed += 1.0 / 60.0
		if not is_instance_valid(e):
			break
		for rocket in _rockets(h):
			var d := rocket.global_position.distance_to(e.global_position)
			if seen.has(rocket) and d < float(seen[rocket]) - 0.01:
				grew = false
			seen[rocket] = d
		if elapsed > 0.5 and speed_reads.is_empty():
			speed_reads.append(e.launch_velocity())
	var armed_all := true
	for rocket in seen:
		if is_instance_valid(rocket) and not (rocket as EnemyRocket).is_armed():
			armed_all = false
	_restore_clock()
	assert_true(is_instance_valid(e), "the corvette is still here")
	if is_instance_valid(e):
		assert_eq(e.health.current_health, start_hp, "not hit by its own rockets")
	assert_eq(seen.size(), 3, "the whole salvo flew")
	assert_true(grew, "every rocket's distance to the corvette only grows")
	assert_true(armed_all, "each rocket armed")
	if speed_reads.size() == 1:
		assert_almost_eq(speed_reads[0].y, 330.0, 5.0, "launch_velocity on the route")
