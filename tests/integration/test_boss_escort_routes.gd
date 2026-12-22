## Boss escorts on drawn routes (Phase 15 t18; epic plan docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.19). Intent tests.
##
## `ReinforcementBay.assault_routes` is compiled in `_ready()` from `RouteLaunchPath` children named `AssaultRoute<N>` (`LayoutCompiler.route_from_path()`); in
## Assault `BossReinforcements` gives each escort of such a bay a `RouteFollower` (origin = the mouth, route `i mod n`, mirrored for a bay left of the host)
## instead of `start_engaged`. Authored for the Space Fortress's fighter / Gatling bays only; the Dreadnought's bays and the fortress hangar stay empty.
##
## Rows: the shipped bays carry the routes; escorts follow them from the mouth; the container rule; the seeds; a scuttle kills route escorts; the mirror; an
## empty `assault_routes` (and Open Space) launches exactly as before (control); the fortress section slice replays identically (12 s at 16x).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const REPLAY: GDScript = preload("res://tests/helpers/level1_slice_replay.gd")
const SCENE: PackedScene = preload("res://assault/scenes/enemies/space_fortress/space_fortress.tscn")
const FIGHTER_PATH := "res://assault/scenes/enemies/fighter/fighter.tscn"
const GATLING_PATH := "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn"
const SHIPPED: SpaceFortressConfig = preload("res://assault/scenes/enemies/space_fortress/space_fortress_config.tres")  # read only

const DT := 1.0 / 60.0
const SPAWN := Vector2(640.0, 360.0)
const BIG_CAP := {"escort_cap_open_space": 40, "escort_cap_assault": 40}
const NORTH := "ShieldNorth"
const SOUTH := "ShieldSouth"
const _SPEEDUP := 16
const SLICE_SECONDS := 12.0
const SAMPLE_EVERY := 0.5

var _saved_time_scale := 1.0
var _saved_ticks := 60
var _saved_max_steps := 8
var _clock_scaled := false


func after_each() -> void:
	_restore_clock()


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


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

func _world(assault: bool = true):
	var h = HARNESS.assault() if assault else HARNESS.open_space()
	add_child_autofree(h.root)
	h.player.global_position = Vector2(640.0, 560.0) if assault else Vector2(640.0, 1000.0)
	return h


func _spawn(h, rot: float = PI, props: Dictionary = BIG_CAP) -> SpaceFortress:
	var f := SCENE.instantiate() as SpaceFortress
	for key in props:
		f.config.set(key, props[key])
	f.global_position = Vector2(640.0, SHIPPED.assault_hold_y)
	f.rotation = rot
	h.root.add_child(f)
	f.set_physics_process(false)
	return f


func _bay(f: SpaceFortress, part_name: String) -> ReinforcementBay:
	return f.get_node("Modules/%s/Bay" % part_name) as ReinforcementBay


## Loses a battery of [param bay_part]'s sector, ticks the bays until the pair is out and returns the escorts.
func _launch(f: SpaceFortress, battery: StringName) -> Array:
	f.part(battery).destroy()
	await get_tree().process_frame
	var waited := 0.0
	while f.reinforcements().live_count() == 0 and waited < 3.0:
		f.reinforcements().tick(DT, true)
		waited += DT
	return f.reinforcements().escorts()


func _follower(escort: Node) -> RouteFollower:
	for child in escort.get_children():
		if child is RouteFollower:
			return child
	return null


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# ══ 1. The shipped bays carry their routes ══════════════════════════════════════════════════════

func test_the_fighter_and_gatling_bays_carry_compiled_routes_and_nothing_else_does() -> void:
	var h = _world()
	var f := _spawn(h)
	for part_name in [NORTH, SOUTH]:
		var bay := _bay(f, part_name)
		assert_eq(bay.assault_routes.size(), 2, "%s: two drawn routes" % part_name)
		for r in bay.assault_routes:
			assert_eq(r.curve.get_point_position(0), Vector2.ZERO, "%s: points are relative to the mouth (point 0 at 0, 0)" % part_name)
			assert_gt(r.curve.point_count, 2, "%s: a drawn curve" % part_name)
			assert_eq(r.stops.size(), 1, "%s: one stop marker compiled" % part_name)
			assert_eq(r.cues.size(), 2, "%s: two cue markers compiled" % part_name)
	var north_actions := _bay(f, NORTH).assault_routes[0].cues.map(func(c: RouteCue) -> StringName: return c.action)
	var south_actions := _bay(f, SOUTH).assault_routes[0].cues.map(func(c: RouteCue) -> StringName: return c.action)
	assert_eq(north_actions, [&"aimed_burst", &"aimed_burst"], "the fighters fire through aimed bursts")
	assert_eq(south_actions, [&"stream", &"stream"], "the gatlings fire through streams")
	assert_true(_bay(f, "Hangar").assault_routes.is_empty(), "the hangar's drones are not authored")
	assert_false(_bay(f, "Hangar").has_assault_routes(), "has_assault_routes() agrees")

	var dread := FileAccess.get_file_as_string("res://assault/scenes/enemies/dreadnought/dreadnought.tscn")
	assert_false(dread.contains("AssaultRoute"), "the Dreadnought scene authors no escort route")
	var f_text := FileAccess.get_file_as_string("res://assault/scenes/enemies/space_fortress/space_fortress.tscn")
	assert_gt(f_text.count("AssaultRoute"), 0, "control: the fortress scene does")


func test_every_authored_route_cue_names_an_action_of_its_escort() -> void:
	var h = _world()
	var f := _spawn(h)
	for row in [[NORTH, FIGHTER_PATH], [SOUTH, GATLING_PATH]]:
		var actions := RouteActions.describe_scene(load(row[1]) as PackedScene)
		for r in _bay(f, row[0]).assault_routes:
			for cue in r.cues:
				assert_true(actions.has(cue.action), "%s: %s is an action of %s" % [row[0], cue.action, String(row[1]).get_file()])


# ══ 2. Escorts fly their routes from the mouth ══════════════════════════════════════════════════

func test_escorts_follow_their_routes_from_the_mouth() -> void:
	var h = _world()
	var f := _spawn(h)
	var mouth := _bay(f, NORTH).mouth_position()
	var escorts := await _launch(f, &"battery_artillery")
	assert_eq(escorts.size(), 2, "precondition: the north pair is out")
	await _frames(1)
	var origins: Array[Vector2] = []
	var curves: Array[Vector2] = []
	for i in escorts.size():
		var e: BaseEnemy = escorts[i]
		var fl := _follower(e)
		assert_not_null(fl, "escort %d has a RouteFollower" % i)
		assert_eq(fl.origin(), mouth, "escort %d's route starts at the bay's mouth" % i)
		assert_true(e.is_route_driven(), "escort %d is route driven" % i)
		assert_true(e.is_ai_suspended(), "escort %d's brain is suspended" % i)
		origins.append(fl.origin())
		curves.append(fl.route.curve.get_point_position(1))
	assert_ne(curves[0], curves[1], "the two escorts take the two different routes")
	assert_eq(curves[0].x, -curves[1].x, "the pair is a mirrored pair here (the bay is not left of the host)")

	await _frames(40)
	for i in escorts.size():
		var e2: BaseEnemy = escorts[i]
		var fl2 := _follower(e2)
		var want := fl2.origin() + fl2.timeline().sample(fl2.route_time()).position
		assert_lt(e2.global_position.distance_to(want), 0.5, "escort %d sits on its route at t = %.2f" % [i, fl2.route_time()])
		assert_gt(fl2.route_time(), 0.3, "sanity: the route clock ran")
		assert_gt(e2.global_position.distance_to(mouth), 20.0, "and it left the mouth")


func test_a_launch_beyond_the_route_count_wraps_modulo() -> void:
	var h = _world()
	var f := _spawn(h)
	var bay := _bay(f, NORTH)
	assert_eq(bay.route_for(0).curve.get_point_position(1), bay.assault_routes[0].curve.get_point_position(1), "escort 0 takes route 0")
	assert_eq(bay.route_for(2).curve.get_point_position(1), bay.assault_routes[0].curve.get_point_position(1), "escort 2 wraps to route 0")
	assert_eq(bay.route_for(3).curve.get_point_position(1), bay.assault_routes[1].curve.get_point_position(1), "escort 3 wraps to route 1")


func test_a_bay_left_of_the_host_flies_the_routes_mirrored() -> void:
	var h = _world()
	var f := _spawn(h, PI / 2.0)
	var south := _bay(f, SOUTH)
	assert_lt(south.mouth_position().x, f.global_position.x - 1.0, "precondition: the south mouth lies left of the host")
	var drawn := south.assault_routes[0].curve.get_point_position(1)
	var flown := south.route_for(0).curve.get_point_position(1)
	assert_eq(flown, Vector2(-drawn.x, drawn.y), "mirrored about 0")
	assert_eq(south.assault_routes[0].curve.get_point_position(1), drawn, "the authored route is never written")
	var f2 := _spawn(h, 0.0)
	f2.global_position = Vector2(640.0, 300.0)
	var north := _bay(f2, NORTH)
	assert_eq(north.route_for(0).curve.get_point_position(1), north.assault_routes[0].curve.get_point_position(1), "a bay straight above the centre is not mirrored")


# ══ 3. The container rule and the seeds ═════════════════════════════════════════════════════════

func test_route_escorts_land_in_the_escort_container_and_are_announced_as_boss_escorts() -> void:
	var h = _world()
	var f := _spawn(h)
	var announced: Array = []
	var orphans: Array = []
	var on_escort := func(e: Node, boss: Node) -> void: announced.append([e, boss])
	var on_orphan := func(e: Node) -> void: orphans.append(e)
	EventBus.boss_escort_spawned.connect(on_escort)
	EventBus.enemy_spawned_orphan.connect(on_orphan)
	var escorts := await _launch(f, &"battery_artillery")
	EventBus.boss_escort_spawned.disconnect(on_escort)
	EventBus.enemy_spawned_orphan.disconnect(on_orphan)
	assert_eq(escorts.size(), 2)
	var container := EscortContainer.of(f)
	assert_not_null(container, "the boss has its escort container")
	assert_eq(container.name, "%sEscorts" % f.name, "named for the boss")
	for e in escorts:
		assert_eq(e.get_parent(), container, "a route escort is a child of the escort container")
		assert_true(_follower(e) != null and _follower(e).get_parent() == e, "its follower is the escort's own child")
	assert_eq(announced.size(), 2, "each escort is announced on boss_escort_spawned")
	assert_eq(orphans.size(), 0, "and never on enemy_spawned_orphan")
	assert_eq(announced[0][1], f, "with the boss as its source")


func test_escort_seeds_are_derived_nonzero_and_repeat_across_runs() -> void:
	var seeds: Array = []
	for run in 2:
		var h = _world()
		var f := _spawn(h)
		f.get_node("Brain").set("rng_seed", 4242)
		var north := await _launch(f, &"battery_artillery")
		seeds.append(north.map(func(e: Node) -> int: return int(e.get_node("Brain").get("rng_seed"))))
		for old in h.root.get_children():
			if old is SpaceFortress:
				old.free()
	assert_eq(seeds[0].size(), 2)
	assert_eq(seeds[0], seeds[1], "the same boss seed gives the same escort seeds")
	assert_ne(seeds[0][0], seeds[0][1], "the two escorts of a launch differ")
	for v in seeds[0]:
		assert_gt(v, 0, "never 0 (0 would randomize)")
	var h2 = _world()
	var f2 := _spawn(h2)
	f2.get_node("Brain").set("rng_seed", 99)
	var other := await _launch(f2, &"battery_artillery")
	var other_seeds := other.map(func(e: Node) -> int: return int(e.get_node("Brain").get("rng_seed")))
	assert_ne(other_seeds, seeds[0], "a different boss seed gives different escort seeds")


# ══ 4. Fire through cues ═════════════════════════════════════════════════════════════════════════

func test_route_escorts_fire_through_their_cues() -> void:
	_scale_clock()
	var h = _world()
	h.player.global_position = Vector2(640.0, 620.0)
	var f := _spawn(h)
	var escorts := await _launch(f, &"battery_artillery")
	assert_eq(escorts.size(), 2)
	var fired := 0
	var waited := 0.0
	while waited < 6.0 and fired == 0:
		await get_tree().physics_frame
		waited += 1.0 / Engine.physics_ticks_per_second * Engine.time_scale
		for child in EscortContainer.of(f).get_children():
			if child is EnemyBullet:
				fired += 1
	assert_gt(fired, 0, "a launched fighter pair puts a round into the escort container through its aimed_burst cues (waited %.2f s)" % waited)


# ══ 5. Scuttle ═══════════════════════════════════════════════════════════════════════════════════

func test_scuttle_kills_route_escorts_like_any_other() -> void:
	var h = _world()
	var f := _spawn(h)
	var escorts := await _launch(f, &"battery_spread")
	assert_eq(escorts.size(), 2, "precondition: the gatling pair is out")
	f.reinforcements().scuttle_all()
	await _frames(3)
	for e in escorts:
		assert_true(not is_instance_valid(e) or e.is_queued_for_deletion() or (e as BaseEnemy).health.current_health <= 0, "a route escort is scuttled with the boss")
	assert_eq(f.reinforcements().live_count(), 0, "no live escort is left")


# ══ 6. Controls: empty routes and Open Space ═════════════════════════════════════════════════════

func test_a_bay_with_empty_assault_routes_launches_start_engaged_escorts_as_before() -> void:
	var h = _world()
	var f := _spawn(h)
	_bay(f, NORTH).assault_routes = []
	var escorts := await _launch(f, &"battery_artillery")
	assert_eq(escorts.size(), 2)
	await _frames(2)
	for e in escorts:
		assert_null(_follower(e), "no follower on an unrouted escort")
		assert_false(e.is_route_driven(), "not route driven")
		assert_true(e.get_node("Brain").get("start_engaged"), "start_engaged exactly as before")
		assert_false(e.is_ai_suspended(), "its brain runs")
	assert_eq(f.reinforcements().escorts().size(), 2)


func test_open_space_ignores_the_routes() -> void:
	var h = _world(false)
	var f := _spawn(h)
	assert_eq(_bay(f, NORTH).assault_routes.size(), 2, "the routes are compiled regardless of the mode")
	var escorts := await _launch(f, &"battery_artillery")
	assert_eq(escorts.size(), 2)
	for e in escorts:
		assert_null(_follower(e), "no follower in Open Space")
		assert_true(e.get_node("Brain").get("start_engaged"), "start_engaged")


# ══ 7. The fortress section replays identically ═════════════════════════════════════════════════

## One 12 s slice of level 1's fortress section at 16x with a scripted player; one sample per half second.
func _slice() -> Array:
	var h = HARNESS.assault()
	add_child(h.root)
	h.player.global_position = Vector2(640.0, 560.0)
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var wm := WaveManager.new()
	wm.enemy_container = container
	h.root.add_child(wm)
	var director := LevelDirector.new()
	director.wave_manager = wm
	h.root.add_child(director)
	var section: LevelSection = REPLAY.section(&"station_assault")
	section.transition_in_duration = 0.0
	director.add_section(section)
	var holder := {"f": null}
	wm.enemy_spawned.connect(func(enemy: Node, _i: int) -> void:
		if enemy is SpaceFortress and holder["f"] == null:
			holder["f"] = enemy)
	director.start()
	var samples: Array = []
	## The clock scales ticks and time together, so one tick is `time_scale / ticks_per_second` game seconds (1/60).
	var tick_seconds := Engine.time_scale / float(Engine.physics_ticks_per_second)
	var frame := 0
	var sample_every := roundi(SAMPLE_EVERY / tick_seconds)
	var total := roundi(SLICE_SECONDS / tick_seconds)
	var killed := false
	while frame < total:
		await get_tree().physics_frame
		frame += 1
		h.player.global_position = Vector2(640.0 + 220.0 * sin(float(frame) * tick_seconds * 0.9), 560.0)
		var boss: SpaceFortress = holder["f"]
		if boss != null and is_instance_valid(boss) and not killed and frame >= roundi(1.0 / tick_seconds):
			killed = true
			boss.part(&"battery_artillery").destroy()
			boss.part(&"battery_spread").destroy()
		if frame % sample_every != 0:
			continue
		var row := [frame]
		if boss != null and is_instance_valid(boss):
			row.append_array([boss.global_position, boss.rotation, boss.reinforcements().live_count()])
			var rounds := 0
			var escort_pos := Vector2.ZERO
			var box := EscortContainer.of(boss)
			for node in container.get_children() + (box.get_children() if box != null else []):
				if node is EnemyBullet:
					rounds += 1
				elif node is BaseEnemy:
					escort_pos += node.global_position
			row.append_array([rounds, escort_pos])
		samples.append(row)
	h.root.queue_free()
	await get_tree().process_frame
	return samples


func test_the_fortress_section_slice_is_identical_across_two_runs() -> void:
	_scale_clock()
	var a := await _slice()
	var b := await _slice()
	assert_eq(a.size(), b.size(), "same number of samples")
	assert_gt(a.size(), 20, "the slice sampled the 12 s")
	var spawned := 0
	var escorts_seen := 0
	for row in a:
		if row.size() > 1:
			spawned += 1
			escorts_seen = maxi(escorts_seen, row[3])
	assert_gt(spawned, 10, "the fortress was alive for most of the slice (it is the thing compared)")
	assert_gt(escorts_seen, 0, "and launched route escorts that were compared too")
	for i in mini(a.size(), b.size()):
		assert_eq(a[i], b[i], "sample %d (boss position, rotation, escorts, rounds, escort positions) matches" % i)
