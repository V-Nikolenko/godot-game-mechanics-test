## Phase 15 t10 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.11): the two-point routes of an ally, a big and a small
## asteroid and both bonus-drone directions fly exactly where the old straight rails flew.
##
## The BASELINE_* constants were measured once, on the rails (`EnemyPathMover` + `StraightMovement`, a plain Camera2D at
## (640, 360), 64 Hz ticks, world position and rotation after 0, 32, 64, 128 and 256 ticks) in a throw-away run before the rails
## were deleted from those lines, and pasted here. This file never names the old mover (t23 deletes it). The rail did not rotate the
## ship on tick 0, so the t = 0 rotation of a route (which faces its heading from the start) is compared with the t = 0.5 s one:
## every line is straight.
##
## Also here: seeded splits (two same-seed asteroids split identically), the ally's gun on the physics clock (the same route fires
## on the same physics ticks at 4x and 16x), and the fragment / standalone-ally cull replaced by the projectile world rect.
extends GutTest

const DIRECTOR_SCRIPT := preload("res://assault/scenes/levels/edelia/1/level_1_director.gd")
const ALLY := "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn"
const BIG := "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn"
const SMALL := "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn"
const DT := 1.0 / 64.0
const POS_TOL := 0.5
const ROT_TOL := 1e-3

## [seconds, world position, rotation]. Ally: `.at(-180, 400)`, straight(165, PI - 0.2).
const BASELINE_ALLY := [
	[0.0, Vector2(280.0, 1160.0), 0.0],
	[0.5, Vector2(312.7804, 998.289), -2.94159245491028],
	[1.0, Vector2(345.5609, 836.578), -2.9415922164917],
	[2.0, Vector2(411.1218, 513.1561), -2.94159364700317],
	[4.0, Vector2(542.2435, -133.6879), -2.94159364700317],
]
## Big asteroid: `.at(-195, -400)`, straight(100).
const BASELINE_BIG := [
	[0.0, Vector2(250.0, -440.0), 0.0],
	[0.5, Vector2(250.0, -340.0), 0.00000004371139],
	[1.0, Vector2(250.0, -240.0), 0.00000004371139],
	[2.0, Vector2(250.0, -40.0), 0.00000004371139],
	[4.0, Vector2(250.0, 360.0), 0.00000004371139],
]
## Small asteroid: `.at(-65, -400)`, straight(90, 0.3).
const BASELINE_SMALL := [
	[0.0, Vector2(510.0, -440.0), 0.0],
	[0.5, Vector2(536.5968, -354.0197), -0.30000004172325],
	[1.0, Vector2(563.1937, -268.0394), -0.29999920725822],
	[2.0, Vector2(616.3873, -96.07886), -0.30000051856041],
	[4.0, Vector2(722.7745, 247.8423), -0.29999789595604],
]
## Bonus drone, left to right: offset (-680, 60) from the camera centre, 560 units/s at angle PI / 2.
const BASELINE_DRONE_LR := [
	[0.0, Vector2(-40.0, 420.0), 0.0],
	[0.5, Vector2(520.0, 420.0), -1.57079637050629],
	[1.0, Vector2(1080.0, 420.0), -1.57079637050629],
	[2.0, Vector2(2200.0, 420.0), -1.57079637050629],
	[4.0, Vector2(4440.0, 420.0), -1.57079637050629],
]
## Bonus drone, right to left: offset (680, 60), angle -PI / 2.
const BASELINE_DRONE_RL := [
	[0.0, Vector2(1320.0, 420.0), 0.0],
	[0.5, Vector2(760.0, 420.0), 1.57079637050629],
	[1.0, Vector2(200.0, 420.0), 1.57079637050629],
	[2.0, Vector2(-920.0, 420.0), 1.57079637050629],
	[4.0, Vector2(-3160.0, 420.0), 1.57079637050629],
]

var _b := WaveBuilder.new()
var _container: Node2D
var _cam: Camera2D
var _wm: WaveManager
var _saved_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_steps: int = 8
var _scaled := false


func before_each() -> void:
	_container = Node2D.new()
	add_child_autofree(_container)
	_cam = Camera2D.new()
	add_child_autofree(_cam)
	_cam.global_position = Vector2(640.0, 360.0)
	_cam.make_current()
	_wm = WaveManager.new()
	_wm.enemy_container = _container
	add_child_autofree(_wm)
	_wm.set_physics_process(false)


func after_each() -> void:
	if _scaled:
		_scaled = false
		Engine.time_scale = _saved_scale
		Engine.physics_ticks_per_second = _saved_ticks
		Engine.max_physics_steps_per_frame = _saved_steps


# ── helpers ─────────────────────────────────────────────────────────────────────────────────────────────────────────

func _spawn(path: String, route: EnemyRoute, extra: Dictionary = {}) -> Node2D:
	var d := {"ship": {"scene": load(path)}, "route": route}
	d.merge(extra, true)
	var ship := _wm.spawn_now(d) as Node2D
	_hold(ship)
	return ship


## Hand-tick the follower: its own physics callback is switched off.
func _hold(ship: Node) -> RouteFollower:
	var f := ship.get_node("RouteFollower") as RouteFollower
	f.set_physics_process(false)
	return f


## Ticks `ship`'s follower to each baseline time and checks position and rotation.
func _check(ship: Node2D, baseline: Array, label: String) -> void:
	var f := ship.get_node("RouteFollower") as RouteFollower
	var tick := 0
	var rot_ref: float = baseline[1][2]
	for row: Array in baseline:
		var want_tick := int(round(float(row[0]) / DT))
		while tick < want_tick:
			f._physics_process(DT)
			tick += 1
		var pos: Vector2 = ship.global_position
		assert_lt(pos.distance_to(row[1]), POS_TOL, "%s position at %.1f s: %s vs %s" % [label, row[0], pos, row[1]])
		var want_rot: float = rot_ref if float(row[0]) == 0.0 else row[2]
		assert_lt(absf(angle_difference(ship.rotation, want_rot)), ROT_TOL,
			"%s rotation at %.1f s: %f vs %f" % [label, row[0], ship.rotation, want_rot])


# ── 1. frozen baselines ─────────────────────────────────────────────────────────────────────────────────────────────

func test_ally_route_matches_the_rail() -> void:
	_check(_spawn(ALLY, _b.straight_route(165.0, PI - 0.2, -180.0, 400.0)), BASELINE_ALLY, "ally")


func test_big_asteroid_route_matches_the_rail() -> void:
	_check(_spawn(BIG, _b.straight_route(100.0, 0.0, -195.0, -400.0)), BASELINE_BIG, "big asteroid")


func test_small_asteroid_route_matches_the_rail() -> void:
	_check(_spawn(SMALL, _b.straight_route(90.0, 0.3, -65.0, -400.0)), BASELINE_SMALL, "small asteroid")


func _director() -> Node:
	var node := Node.new()
	add_child_autofree(node)
	node.set_script(DIRECTOR_SCRIPT)
	node.set("wave_manager", _wm)
	return node


func test_bonus_drone_left_to_right_route_matches_the_rail() -> void:
	_director().call("_spawn_bonus_drone_left_to_right")
	assert_eq(_container.get_child_count(), 1)
	var ship := _container.get_child(0) as Node2D
	_hold(ship)
	_check(ship, BASELINE_DRONE_LR, "drone L-R")


func test_bonus_drone_right_to_left_route_matches_the_rail() -> void:
	_director().call("_spawn_bonus_drone_right_to_left")
	var ship := _container.get_child(0) as Node2D
	_hold(ship)
	_check(ship, BASELINE_DRONE_RL, "drone R-L")


func test_the_baseline_checker_can_fail() -> void:
	var ship := _spawn(BIG, _b.straight_route(101.0, 0.0, -195.0, -400.0))
	var f := ship.get_node("RouteFollower") as RouteFollower
	for _i in 256:
		f._physics_process(DT)
	assert_gt(ship.global_position.distance_to(Vector2(250.0, 360.0)), POS_TOL, "a 1 unit/s faster line is out of tolerance at 4 s")


# ── 2. the bonus drone lives exactly 4.0 s ──────────────────────────────────────────────────────────────────────────

func test_bonus_drone_route_is_exactly_four_seconds_and_freed_at_its_end_even_in_view() -> void:
	_director().call("_spawn_bonus_drone_left_to_right")
	var ship := _container.get_child(0) as Node2D
	var f := _hold(ship)
	assert_false(f.overrun, "the bonus drone's follower has the overrun off")
	assert_almost_eq(f.timeline().total_time(), 4.0, 1e-6, "total_time is today's FREE_ON_DURATION")
	## Pan the view over the drone's last position: with the overrun on it would keep flying.
	_cam.offset = Vector2(4400.0 - 640.0, 0.0)
	for _i in 255:
		f._physics_process(DT)
	assert_false(ship.is_queued_for_deletion(), "alive on tick 255")
	f._physics_process(DT)
	assert_true(ship.is_queued_for_deletion(), "freed on tick 256 (4.0 s), in view or not")


# ── 3. seeded splits ────────────────────────────────────────────────────────────────────────────────────────────────

## Spawns a big asteroid with `seed` (the spawn dict stamps it, as the level seed does), ticks it a few times and splits it.
func _split(seed: int) -> Array:
	var before := _container.get_child_count()
	var big := _spawn(BIG, _b.straight_route(100.0, 0.0, 0.0, -100.0), {"rng_seed": seed}) as BigAsteroid
	assert_eq(big.rng_seed, seed, "the spawn stamps the seed on the asteroid")
	var f := big.get_node("RouteFollower") as RouteFollower
	for _i in 8:
		f._physics_process(DT)
	big._on_destroyed()
	await get_tree().process_frame  # the shards are added deferred
	var shards: Array = []
	for c in _container.get_children():
		if c is SmallAsteroid:
			shards.append((c as SmallAsteroid).drift_velocity)
			c.queue_free()
	big.queue_free()
	await get_tree().process_frame
	assert_eq(_container.get_child_count(), before, "row cleaned up")
	return shards


func test_two_same_seed_asteroids_split_identically() -> void:
	var a: Array = await _split(4242)
	var b: Array = await _split(4242)
	assert_gte(a.size(), 2, "a split makes at least split_min fragments")
	assert_eq(a, b, "same seed, same fragment count and velocities")


func test_a_different_seed_splits_differently() -> void:
	var a: Array = await _split(4242)
	var c: Array = await _split(9001)
	assert_ne(a, c, "another seed draws other spreads")


func test_a_zero_seed_keeps_the_global_calls() -> void:
	var big := load(BIG).instantiate() as BigAsteroid
	assert_eq(big.rng_seed, 0, "default")
	add_child_autofree(big)
	assert_null(big._rng, "no private generator with seed 0 (Open Space and the race unchanged)")


# ── 4. the ally's gun is on the physics clock ───────────────────────────────────────────────────────────────────────

class _Rec extends AttackPatternResource:
	var ticks: Array = []
	var first := 0
	func fire(_ship: Node2D, _pool: BulletPool) -> void:
		ticks.append(Engine.get_physics_frames() - first)


## Real physics at `speedup` x (ticks per second and time scale scaled together, so each tick is still 1/60 s of game time).
func _shots_at(speedup: int, ticks: int) -> Array:
	_saved_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_steps = Engine.max_physics_steps_per_frame
	_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * speedup
	Engine.max_physics_steps_per_frame = _saved_steps * speedup
	Engine.time_scale = _saved_scale * speedup
	await get_tree().physics_frame
	var ally := _spawn(ALLY, _b.straight_route(165.0, PI - 0.2, -180.0, 400.0)) as AllyFighter
	(ally.get_node("RouteFollower") as RouteFollower).set_physics_process(true)
	var rec := _Rec.new()
	rec.fire_interval = ally._controller.pattern.fire_interval
	rec.first = Engine.get_physics_frames()
	ally._controller.pattern = rec
	while Engine.get_physics_frames() - rec.first < ticks:
		await get_tree().physics_frame
	var shots := rec.ticks.duplicate()
	ally.queue_free()
	Engine.time_scale = _saved_scale
	Engine.physics_ticks_per_second = _saved_ticks
	Engine.max_physics_steps_per_frame = _saved_steps
	_scaled = false
	return shots


func test_the_same_ally_route_fires_on_the_same_physics_ticks_at_4x_and_16x() -> void:
	var at4: Array = await _shots_at(4, 120)
	var at16: Array = await _shots_at(16, 120)
	assert_gte(at4.size(), 2, "the ally fired at least twice in 120 ticks")
	assert_eq(at16, at4, "identical shot ticks")
	assert_lte(at4[0], 47, "first shot near fire_interval 0.75 s = 45 ticks")


func test_an_idle_frame_does_not_tick_the_ally_gun() -> void:
	var ally := _spawn(ALLY, _b.straight_route(165.0, PI - 0.2, -180.0, 400.0)) as AllyFighter
	var rec := _Rec.new()
	rec.fire_interval = 0.01
	ally._controller.pattern = rec
	assert_true(ally._controller.driven_by_brain, "the controller is driven by the owner")
	ally._controller._process(5.0)
	assert_eq(rec.ticks.size(), 0, "_process is a no-op")
	ally.route_tick(0.02)
	assert_eq(rec.ticks.size(), 1, "route_tick is the clock")


# ── 5. the cull is gone ─────────────────────────────────────────────────────────────────────────────────────────────

func test_a_fragment_is_freed_when_it_leaves_the_projectile_world_not_when_it_leaves_the_camera() -> void:
	var arena := ArenaCamera.new()  # joins the arena group: the provider of the projectile world rect
	add_child_autofree(arena)
	arena.global_position = Vector2(640.0, 360.0)
	var frag := load(SMALL).instantiate() as SmallAsteroid
	frag.global_position = Vector2(640.0, 1000.0)  # 640 px below the camera centre: the old cull's 80 px margin was passed at y 800
	frag.drift_velocity = Vector2.ZERO
	_container.add_child(frag)
	frag._check_off_screen()
	assert_false(frag.is_queued_for_deletion(), "inside the world rect (y 1164)")
	frag.global_position = Vector2(640.0, 1200.0)
	frag._check_off_screen()
	assert_true(frag.is_queued_for_deletion(), "outside the world rect")
