## INTENT tests for Phase 15 t3 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.4; task plan
## docs/plans/cmxw5vw3a0023pk2xzg0pdaeq/3-plan.md): `AssaultFrame` anchor origins, the shake-free `ArenaCamera.enemy_view_rect()`,
## `RouteFollower` (positions per tick, facing, the end rule, the ready-order setup, the cue / motion-override seam) and the EMP rule
## for a route-driven ship (`answers_emp()` true, the follower holds the route and counts the window, the hull stays shootable).
##
## Hand-ticked at dt = 1/64 (the follower's own physics is switched off and `_physics_process` is called by the test) except the
## real-module EMP row, which runs on real physics at 16x (tests/README.md, Gate time rule 1, light file).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIXTURE_ENEMY: PackedScene = preload("res://tests/helpers/fixture_enemy.tscn")
const CARRIER: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const BULLET_SCENE: PackedScene = preload("res://assault/scenes/projectiles/bullets/bullet.tscn")
const DT := 1.0 / 64.0
const R := 16.0
const _SPEEDUP := 16

const ANCHOR_VIEW := AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN
const ANCHOR_WXVY := AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y
const ANCHOR_WORLD := AssaultFrame.RouteSpawnAnchor.WORLD


## A non-body route actor (an ally / asteroid shape): a sprite-forward property and a physics-clocked job of its own.
class _Plain extends Node2D:
	var sprite_forward_angle: float = PI / 2
	var route_ticks: int = 0
	func route_tick(_delta: float) -> void:
		route_ticks += 1


## Stands in for t4's `RouteActions`: counts cancels and ticks, and takes over motion while `override_on`.
class _StubActions extends RefCounted:
	var cancels: int = 0
	var ticks: int = 0
	var override_on: bool = false
	var override_at := Vector2(5.0, 7.0)
	var override_rot: float = 1.25
	func cancel() -> void:
		cancels += 1
	func tick(_delta: float) -> void:
		ticks += 1
	func motion_override() -> bool:
		return override_on
	func override_position(_delta: float) -> Vector2:
		return override_at
	func override_rotation() -> float:
		return override_rot


## A Carrier brain that counts the two EMP hooks.
class _CountingCarrierBrain extends CarrierBrain:
	var started: int = 0
	var refreshed: int = 0
	func on_emp_started() -> void:
		started += 1
	func on_emp_refreshed() -> void:
		refreshed += 1


var _saved_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_steps: int = 8
var _scaled: bool = false


func after_each() -> void:
	CameraShake._trauma = 0.0
	if _scaled:
		_scaled = false
		Engine.time_scale = _saved_scale
		Engine.physics_ticks_per_second = _saved_ticks
		Engine.max_physics_steps_per_frame = _saved_steps


func _scale_clock() -> void:
	_scaled = true
	_saved_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_steps = Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = _saved_ticks * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_steps * _SPEEDUP
	Engine.time_scale = _saved_scale * _SPEEDUP


# --- fixtures ------------------------------------------------------------------------------------------------------------

## The Assault harness: an `ArenaCamera` at (640, 360) whose own physics is off (offset set by hand), the player at the centre.
func _world() -> RefCounted:
	var h: RefCounted = HARNESS.assault()
	add_child_autofree(h.root)
	h.player.global_position = Vector2(640.0, 360.0)
	_cam(h).set_physics_process(false)
	return h


func _cam(h: RefCounted) -> ArenaCamera:
	return h.root.get_node("ArenaCamera") as ArenaCamera


func _route(points: Array, speed: float = 200.0, face: EnemyRoute.RouteFace = EnemyRoute.RouteFace.TRAVEL) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	for p: Vector2 in points:
		c.add_point(p)
	r.curve = c
	r.speed = speed
	r.face = face
	return r


func _stop(point: int, hold: float, speed_after: float = 0.0) -> RouteStop:
	var s := RouteStop.new()
	s.point = point
	s.hold = hold
	s.speed_after = speed_after
	return s


func _cue(time: float) -> RouteCue:
	var c := RouteCue.new()
	c.time = time
	c.action = &"noop"
	return c


func _circle(radius: float) -> CollisionShape2D:
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var shape := CircleShape2D.new()
	shape.radius = radius
	cs.shape = shape
	return cs


func _follower(route: EnemyRoute, anchor: AssaultFrame.RouteSpawnAnchor = ANCHOR_VIEW) -> RouteFollower:
	var f := RouteFollower.new()
	f.route = route
	f.anchor = anchor
	return f


## A plain route actor with a body circle, follower added before the actor enters the tree; hand-ticked.
func _plain(parent: Node, route: EnemyRoute, anchor: AssaultFrame.RouteSpawnAnchor = ANCHOR_VIEW,
		sprite_forward: float = PI / 2) -> RouteFollower:
	var a := _Plain.new()
	a.sprite_forward_angle = sprite_forward
	a.add_child(_circle(R))
	var f := _follower(route, anchor)
	a.add_child(f)
	parent.add_child(a)
	f.set_physics_process(false)
	return f


## The fixture enemy (brain + mover) with a body and hurtbox circle, on a route. `follower_first`: the follower is added before
## the enemy enters the tree (its `_ready()` runs before the enemy's), else after the enemy is ready.
func _fixture(h: RefCounted, route: EnemyRoute, follower_first: bool = true, extra: Node = null) -> BaseEnemy:
	var e := FIXTURE_ENEMY.instantiate() as BaseEnemy
	e.add_child(_circle(R))
	e.get_node("HurtBox").add_child(_circle(R))
	if extra != null:
		e.add_child(extra)
	var f := _follower(route)
	if follower_first:
		e.add_child(f)
		h.root.add_child(e)
	else:
		h.root.add_child(e)
		e.add_child(f)
	f.set_physics_process(false)
	return e


func _f(actor: Node) -> RouteFollower:
	for c in actor.get_children():
		if c is RouteFollower:
			return c
	return null


func _tick(f: RouteFollower, n: int = 1) -> void:
	for i in n:
		f._physics_process(DT)


## Ticks until `t` reaches the route's end by the follower's clock rule (total - t <= 1e-6).
func _end_ticks(f: RouteFollower) -> int:
	return int(ceil((f.timeline().total_time() - 1e-6) / DT))


func _hull(pos: Vector2) -> Rect2:
	return Rect2(pos - Vector2(R, R), Vector2(R, R) * 2.0)


func _overlay_visible(e: Node) -> bool:
	for c in e.get_children():
		if c is EmpStatic:
			return (c as EmpStatic).visible
	return false


# --- positions and anchors -----------------------------------------------------------------------------------------------

func test_the_ship_sits_on_the_sampled_point_every_tick() -> void:
	var h := _world()
	_cam(h).offset = Vector2(20.0, -30.0)
	var r := _route([Vector2(200, 100), Vector2(600, 100), Vector2(600, 400)])
	r.stops = [_stop(1, 0.5)] as Array[RouteStop]
	var e := _fixture(h, r, false)  # the follower joins an enemy that is already ready
	var f := _f(e)
	var tl := RouteTimeline.new(r)
	assert_eq(f.origin(), Vector2(20.0, -30.0), "VIEW_AT_SPAWN: the follow offset at spawn")
	assert_lt(e.global_position.distance_to(Vector2(20, -30) + Vector2(200, 100)), 0.01, "placed on point 0 at setup")
	var n := _end_ticks(f)
	assert_gte(n, 250, "precondition: a 4 s route")
	var worst := 0.0
	var ran := 0
	for i in n:
		f._physics_process(DT)
		ran += 1
		worst = maxf(worst, e.global_position.distance_to(f.origin() + tl.sample((i + 1) * DT).position))
	assert_eq(ran, n, "every tick of the route ran")
	assert_lt(worst, 0.01, "on the sampled point every tick")
	assert_almost_eq(f.route_time(), n * DT, 1e-9, "the clock is the summed physics delta")


func test_view_at_spawn_anchor_ignores_later_pans() -> void:
	var h := _world()
	var cam := _cam(h)
	cam.offset = Vector2(50.0, -100.0)
	var r := _route([Vector2(100, 100), Vector2(500, 100)])
	var f := _plain(h.root, r)
	cam.offset = Vector2(-80.0, 200.0)
	_tick(f, 10)
	assert_eq(f.origin(), Vector2(50.0, -100.0))
	assert_lt(f.get_parent().global_position.distance_to(Vector2(50, -100) + f.timeline().sample(10 * DT).position), 0.01,
		"the route stays fixed in the world after the camera pans")


func test_world_x_view_y_and_world_anchors() -> void:
	var h := _world()
	_cam(h).offset = Vector2(50.0, -100.0)
	var r := _route([Vector2(100, 100), Vector2(500, 100)])
	assert_eq(_plain(h.root, r, ANCHOR_WXVY).origin(), Vector2(0.0, -100.0), "WORLD_X_VIEW_Y")
	assert_eq(_plain(h.root, r, ANCHOR_WORLD).origin(), Vector2.ZERO, "WORLD")
	var g := _plain(h.root, r, ANCHOR_WORLD)
	assert_lt(g.get_parent().global_position.distance_to(Vector2(100, 100)), 0.01, "WORLD: point 0 is a world point")


func test_camera_shake_at_spawn_does_not_move_the_anchor() -> void:
	var h := _world()
	var cam := _cam(h)
	cam.offset = Vector2(50.0, -100.0) + Vector2(0.0, 6.0)
	cam._applied_shake = Vector2(0.0, 6.0)
	var f := _plain(h.root, _route([Vector2(100, 100), Vector2(500, 100)]))
	assert_eq(f.origin(), Vector2(50.0, -100.0), "the follow offset, not the shaken one")
	assert_eq(cam.follow_offset(), Vector2(50.0, -100.0))


func test_enemy_view_rect_is_shake_free() -> void:
	var h := _world()
	var cam := _cam(h)
	h.player.global_position = Vector2(900.0, 600.0)
	CameraShake.add(1.0)
	cam._physics_process(1.0 / 60.0)
	assert_gt(cam.offset.distance_to(cam.follow_offset()), 1e-3, "precondition: the camera shook")
	var size: Vector2 = cam.get_viewport().get_visible_rect().size / cam.zoom
	var want := Rect2(cam.global_position + cam._follow_offset - size * 0.5, size)
	var got := cam.enemy_view_rect()
	assert_almost_eq(got.position.x, want.position.x, 1e-3)
	assert_almost_eq(got.position.y, want.position.y, 1e-3)
	assert_eq(got.size, want.size)
	var ew := EnemyWorld.view_rect(get_tree())
	assert_almost_eq(ew.position.y, want.position.y, 1e-3, "EnemyWorld.view_rect() is the same shake-free rect")


func test_enemy_view_rect_without_shake_is_todays_formula_bit_for_bit() -> void:
	var h := _world()
	var cam := _cam(h)
	cam.offset = Vector2(37.3, -12.71)
	var size: Vector2 = cam.get_viewport().get_visible_rect().size / cam.zoom
	assert_eq(cam.enemy_view_rect(), Rect2(cam.global_position + cam.offset - size * 0.5, size), "bit-identical with no shake")
	assert_eq(cam.follow_offset(), cam.offset)


func test_a_plain_camera2d_origin_uses_its_offset() -> void:
	if EnemyWorld.arena(get_tree()) != null:
		await get_tree().process_frame  # an earlier test's arena camera is still leaving the tree
	assert_null(EnemyWorld.arena(get_tree()), "precondition: no arena camera")
	var root := Node2D.new()
	add_child_autofree(root)
	var cam := Camera2D.new()
	cam.position = Vector2(640.0, 360.0)
	cam.offset = Vector2(30.0, 40.0)
	root.add_child(cam)
	cam.make_current()
	assert_eq(AssaultFrame.origin(get_tree(), ANCHOR_VIEW), Vector2(30.0, 40.0))
	assert_eq(AssaultFrame.origin(get_tree(), ANCHOR_WXVY), Vector2(0.0, 40.0))
	var f := _plain(root, _route([Vector2(100, 100), Vector2(500, 100)]))
	assert_eq(f.origin(), Vector2(30.0, 40.0))
	assert_lt(f.get_parent().global_position.distance_to(Vector2(130, 140)), 0.01)


# --- facing --------------------------------------------------------------------------------------------------------------

func test_travel_facing_uses_the_sprite_forward_angle() -> void:
	var h := _world()
	var r := _route([Vector2(100, 100), Vector2(500, 100)])
	var down := _plain(h.root, r)
	var up := _plain(h.root, r, ANCHOR_VIEW, -PI / 2)
	_tick(down, 3)
	_tick(up, 3)
	assert_lt(absf(angle_difference(down.get_parent().rotation, -PI / 2)), 1e-4, "nose-down sprite flying right")
	assert_lt(absf(angle_difference(up.get_parent().rotation, PI / 2)), 1e-4, "nose-up sprite flying right")


func test_fixed_facing_is_measured_from_nose_down() -> void:
	var h := _world()
	var r := _route([Vector2(100, 100), Vector2(500, 300)], 200.0, EnemyRoute.RouteFace.FIXED)
	r.face_angle = 0.3
	var down := _plain(h.root, r)
	var up := _plain(h.root, r, ANCHOR_VIEW, -PI / 2)
	_tick(down, 2)
	_tick(up, 2)
	assert_lt(absf(angle_difference(down.get_parent().rotation, 0.3)), 1e-4, "nose-down: rotation = face_angle")
	assert_lt(absf(angle_difference(up.get_parent().rotation, PI + 0.3)), 1e-4, "nose-up: the nose still points at face_angle")


func test_a_mirrored_fixed_route_faces_the_reflected_way() -> void:
	var h := _world()
	var r := _route([Vector2(100, 100), Vector2(500, 300)], 200.0, EnemyRoute.RouteFace.FIXED)
	r.face_angle = 0.3
	var a := _plain(h.root, r, ANCHOR_VIEW, 0.0)  # nose-right sprite
	var b := _plain(h.root, r.mirrored(), ANCHOR_VIEW, 0.0)
	var h1: float = (a.get_parent() as Node2D).rotation + 0.0
	var h2: float = (b.get_parent() as Node2D).rotation + 0.0
	assert_lt(absf(angle_difference(h2, PI - h1)), 1e-4, "the mirrored nose is the reflection pi - h")
	assert_gt(absf(angle_difference(h2, -h1)), 0.1, "and not the plain negation")


func test_player_facing_turns_at_the_rate_the_short_way() -> void:
	var h := _world()
	var r := _route([Vector2(300, 300), Vector2(400, 300)], 10.0, EnemyRoute.RouteFace.PLAYER)
	h.player.global_position = Vector2(300.0, 600.0)  # straight below: the nose-down ship snaps to rotation 0
	var f := _plain(h.root, r, ANCHOR_WORLD)
	var ship := f.get_parent() as Node2D
	assert_lt(absf(angle_difference(ship.rotation, 0.0)), 1e-4, "snaps toward the player at spawn")
	# Jump the player to a nose bearing of -150 degrees from the current one.
	h.player.global_position = ship.global_position + 300.0 * Vector2.from_angle(PI / 2 - 5.0 * PI / 6.0)
	var before := ship.rotation
	_tick(f)
	assert_almost_eq(angle_difference(before, ship.rotation), -3.0 / 64.0, 1e-6, "one tick turns exactly 3/64 rad, the short way")
	_tick(f, 128)
	var nose := ship.rotation + PI / 2
	assert_lt(absf(angle_difference(nose, (h.player.global_position - ship.global_position).angle())), 1e-3,
		"after 2 s it points at the player")
	# Across the seam: the nose is near -60 degrees (rotation about -5PI/6); a player at a nose bearing of 2.8 rad gives a target rotation of
	# 2.8 - PI/2 = +1.23, a raw difference of +3.85 rad, but the short way is -2.44 rad (through the back).
	assert_lt(ship.rotation, 2.8 - PI / 2 - PI, "precondition: the raw difference to the target is more than PI")
	h.player.global_position = ship.global_position + 300.0 * Vector2.from_angle(2.8)
	before = ship.rotation
	_tick(f)
	assert_almost_eq(angle_difference(before, ship.rotation), -3.0 / 64.0, 1e-6, "wraps the short way, never the long way")


# --- the end rule --------------------------------------------------------------------------------------------------------

func test_a_route_ending_off_view_frees_at_total_time_exactly() -> void:
	var h := _world()
	var f := _plain(h.root, _route([Vector2(640, 300), Vector2(640, 900)]))
	var ship := f.get_parent()
	var finished := [0]
	f.route_finished.connect(func() -> void: finished[0] += 1)
	var n := _end_ticks(f)
	_tick(f, n - 1)
	assert_false(ship.is_queued_for_deletion(), "out of view at tick n-1, but the route is not done")
	assert_eq(finished[0], 0)
	_tick(f)
	assert_true(ship.is_queued_for_deletion(), "freed on the tick the route ends")
	assert_eq(finished[0], 1, "route_finished once")


func test_a_route_ending_in_view_keeps_moving_until_the_hull_leaves_it() -> void:
	var h := _world()
	var r := _route([Vector2(640, 300), Vector2(640, 900)])
	r.cues = [_cue(3.5)] as Array[RouteCue]  # 0.5 s after the end: must never fire while exiting
	var f := _plain(h.root, r)
	var ship := f.get_parent() as Node2D
	var fired := [0]
	f.cue_fired.connect(func(_i: int) -> void: fired[0] += 1)
	_cam(h).offset = Vector2(0.0, 300.0)  # the player panned down after the spawn: the end point is now in view
	_tick(f, _end_ticks(f))
	assert_false(ship.is_queued_for_deletion(), "end in view: not freed")
	assert_true(f.is_exiting(), "exit mode")
	var exit_ticks := 0
	var last_y := ship.global_position.y
	while not ship.is_queued_for_deletion() and exit_ticks < 400:
		_tick(f)
		exit_ticks += 1
		assert_almost_eq(ship.global_position.y - last_y, 200.0 * DT, 1e-3, "keeps the last leg's speed and heading")
		last_y = ship.global_position.y
		var in_view := EnemyWorld.view_rect(get_tree()).intersects(_hull(ship.global_position))
		assert_eq(ship.is_queued_for_deletion(), not in_view, "freed on the tick the hull leaves the view, not before")
	assert_gt(exit_ticks, 32, "ran past the late cue's time")
	assert_true(ship.is_queued_for_deletion())
	assert_eq(fired[0], 0, "no cue fires in exit mode")


func test_exit_frees_at_the_projectile_rect_when_the_view_follows() -> void:
	var h := _world()
	var cam := _cam(h)
	var f := _plain(h.root, _route([Vector2(640, 300), Vector2(640, 900)]))
	var ship := f.get_parent() as Node2D
	cam.offset = Vector2(0.0, 300.0)
	_tick(f, _end_ticks(f))
	assert_true(f.is_exiting())
	var limit := EnemyWorld.projectile_world_rect(get_tree()).end.y
	var steps := 0
	while not ship.is_queued_for_deletion() and steps < 400:
		cam.offset = Vector2(0.0, ship.global_position.y - 360.0)  # the camera keeps the ship centred
		_tick(f)
		steps += 1
		assert_eq(ship.is_queued_for_deletion(), ship.global_position.y >= limit,
			"freed exactly when the centre leaves the projectile rect")
	assert_true(ship.is_queued_for_deletion())
	assert_gt(steps, 50)


func test_the_end_rule_ignores_camera_shake() -> void:
	var h := _world()
	var cam := _cam(h)
	var end_y := 720.0 + R + 2.0  # hull top 2 px below the view
	var f := _plain(h.root, _route([Vector2(640, 500), Vector2(640, end_y)]))
	var ship := f.get_parent() as Node2D
	var n := _end_ticks(f)
	_tick(f, n - 1)
	cam.offset = Vector2(0.0, 6.0)
	cam._applied_shake = Vector2(0.0, 6.0)  # a shake that would bring the hull into a shaken view
	var shaken := Rect2(cam.global_position + cam.offset - Vector2(640, 360), Vector2(1280, 720))
	assert_true(shaken.intersects(_hull(Vector2(640, end_y))), "precondition: the shaken view would see the hull")
	_tick(f)
	assert_true(ship.is_queued_for_deletion(), "the shake-free view does not: freed at total time")


func test_a_one_point_route_off_view_frees_on_the_first_tick() -> void:
	var h := _world()
	var f := _plain(h.root, _route([Vector2(640, 900)]))
	var ship := f.get_parent() as Node2D
	assert_eq(f.timeline().total_time(), 0.0)
	assert_false(ship.is_queued_for_deletion(), "setup never frees")
	_tick(f)
	assert_true(ship.is_queued_for_deletion())


func test_exit_speed_is_the_last_legs_nominal_speed() -> void:
	var r := _route([Vector2(0, 0), Vector2(100, 0), Vector2(300, 0)], 200.0)
	r.stops = [_stop(1, 0.0, 400.0)] as Array[RouteStop]
	assert_almost_eq(RouteTimeline.new(r).exit_speed(), 400.0, 1e-3, "speed_after on the last leg")
	var eased := _route([Vector2(0, 0), Vector2(300, 0)], 200.0)
	eased.ease_legs = true
	assert_almost_eq(RouteTimeline.new(eased).exit_speed(), 200.0, 1e-3, "nominal, not the eased 0 at the end")
	var held := _route([Vector2(0, 0), Vector2(100, 0), Vector2(100, 0)], 250.0)
	held.stops = [_stop(1, 0.5)] as Array[RouteStop]
	var tl := RouteTimeline.new(held)
	assert_almost_eq(tl.total_time(), 0.4 + 0.5, 1e-4, "precondition: a trailing hold")
	assert_almost_eq(tl.exit_speed(), 250.0, 1e-3, "a trailing hold is skipped")
	assert_eq(RouteTimeline.new(_route([Vector2(5, 5)])).exit_speed(), 0.0, "one point: no leg")


# --- setup -----------------------------------------------------------------------------------------------------------------

func test_a_follower_added_before_add_child_ends_armed_and_suspended() -> void:
	var h := _world()
	var cp := ContactProfile.new()
	cp.mode = ContactProfile.Mode.RAMMING
	var e := _fixture(h, _route([Vector2(100, 100), Vector2(500, 100)]), true, cp)
	var brain := e.get_node("Brain")
	assert_true(cp.is_armed(), "contact armed (setup ran after BaseEnemy._ready())")
	assert_true(e.is_ai_suspended())
	assert_true(e.is_route_driven())
	assert_eq(brain.suspended_count, 1, "on_suspended() once")
	assert_false(e.is_physics_processing(), "the actor's own tick is off")
	assert_lt(absf(angle_difference(e.rotation, -PI / 2)), 1e-4, "the route's TRAVEL rotation")
	_tick(_f(e), 20)
	assert_eq(brain.tick_count, 0, "the brain never ticks")


func test_a_plain_actor_follows_and_gets_route_tick() -> void:
	var h := _world()
	var r := _route([Vector2(100, 100), Vector2(500, 100)])
	var f := _plain(h.root, r)
	_tick(f, 17)
	var a := f.get_parent() as _Plain
	assert_eq(a.route_ticks, 17, "one route_tick per tick")
	assert_lt(a.global_position.distance_to(f.timeline().sample(17 * DT).position), 0.01)


func test_a_follower_without_a_route_is_inert() -> void:
	var h := _world()
	var a := _Plain.new()
	a.position = Vector2(12.0, 34.0)
	var f := RouteFollower.new()
	a.add_child(f)
	h.root.add_child(a)
	f.set_physics_process(false)
	assert_push_error_count(1)
	_tick(f, 5)
	assert_eq(a.position, Vector2(12.0, 34.0), "never moved")
	assert_eq(a.route_ticks, 0)


# --- cues and the motion-override seam -----------------------------------------------------------------------------------

func test_cues_fire_on_their_exact_tick_in_time_order() -> void:
	var h := _world()
	var r := _route([Vector2(100, 100), Vector2(500, 100)])
	r.cues = [_cue(0.5), _cue(0.25)] as Array[RouteCue]
	var f := _plain(h.root, r)
	var fired: Array = []
	f.cue_fired.connect(func(i: int) -> void: fired.append([i, f.route_time()]))
	_tick(f, 15)
	assert_eq(fired.size(), 0, "nothing before 0.25 s")
	_tick(f)
	assert_eq(fired, [[1, 0.25]], "cue 1 on tick 16")
	_tick(f, 15)
	assert_eq(fired.size(), 1, "cue 0 not on tick 31")
	_tick(f)
	assert_eq(fired, [[1, 0.25], [0, 0.5]], "cue 0 on tick 32 exactly")
	_tick(f, 40)
	assert_eq(fired.size(), 2, "each cue once")


func test_a_motion_override_holds_the_route_sample_but_not_the_clock() -> void:
	var h := _world()
	var r := _route([Vector2(100, 100), Vector2(500, 100)])
	var f := _plain(h.root, r)
	var ship := f.get_parent() as Node2D
	var stub := _StubActions.new()
	f._actions = stub
	for i in 20:
		stub.override_on = i >= 9  # ticks 10..20
		_tick(f)
		if stub.override_on:
			assert_eq(ship.global_position, stub.override_at, "tick %d: the action owns the position" % (i + 1))
			assert_eq(ship.rotation, stub.override_rot)
	assert_eq(f.route_time(), 20 * DT, "the route clock kept running")
	stub.override_on = false
	_tick(f)
	assert_lt(ship.global_position.distance_to(f.timeline().sample(21 * DT).position), 0.01, "sampled at the advanced time")
	assert_eq(stub.ticks, 21, "the actions tick every tick")


# --- EMP -----------------------------------------------------------------------------------------------------------------

func test_emp_on_a_route_ship_holds_the_route_and_counts_the_window() -> void:
	var h := _world()
	var e := _fixture(h, _route([Vector2(100, 100), Vector2(500, 100)], 100.0))
	var f := _f(e)
	var brain := e.get_node("Brain")
	var stub := _StubActions.new()
	f._actions = stub
	_tick(f, 4)
	assert_true(e.answers_emp(), "a route-driven ship answers EMP")
	e.apply_emp(1.0, null)
	assert_true(e.is_emp_disrupted())
	assert_eq(brain.emp_started_count, 0, "the suspended brain is not told")
	assert_true(_overlay_visible(e), "EmpStatic shows")
	var pos := e.global_position
	var rot := e.rotation
	var t0 := f.route_time()
	for i in 63:
		if i == 30:
			e.apply_emp(0.25, null)  # a refresh inside the window
		_tick(f)
		assert_eq(e.global_position, pos, "tick %d: held" % (i + 1))
		assert_eq(e.rotation, rot)
		assert_eq(f.route_time(), t0)
	assert_eq(stub.cancels, 1, "cancel() once at the window's start, not again on a refresh")
	assert_true(e.is_emp_disrupted(), "still disrupted after tick 63")
	_tick(f)
	assert_false(e.is_emp_disrupted(), "over on tick 64")
	assert_eq(f.route_time(), t0 + DT, "the route resumes on the tick the window ends")
	assert_ne(e.global_position, pos)
	_tick(f, 10)
	e.apply_emp(0.5, null)
	_tick(f)
	assert_eq(stub.cancels, 2, "a second window cancels again")
	assert_eq(brain.tick_count, 0)
	assert_eq(brain.emp_started_count, 0)


func test_emp_on_an_ai_driven_ship_still_takes_the_brain_path() -> void:
	var h := _world()
	var e := FIXTURE_ENEMY.instantiate() as BaseEnemy
	h.root.add_child(e)
	e.set_physics_process(false)
	assert_false(e.is_route_driven())
	assert_true(e.answers_emp())
	e.apply_emp(1.0, null)
	assert_eq(e.get_node("Brain").emp_started_count, 1, "control: the brain hears on_emp_started()")


func test_the_real_emp_blast_leaves_a_route_ship_tangible_and_resumes_on_time() -> void:
	_scale_clock()
	var h := _world()
	h.player.global_position = Vector2(640.0, 650.0)
	var e := _fixture(h, _route([Vector2(640, 200), Vector2(640, 260)], 4.0))
	e.add_to_group(&"enemies")
	e.health.max_health = 1000
	e.health.current_health = 1000
	var f := _f(e)
	f.set_physics_process(true)
	var brain := e.get_node("Brain")
	for i in 5:
		await get_tree().physics_frame
	assert_gt(f.route_time(), 0.0, "precondition: the route runs on real physics")
	var module := EMPBlastModule.new()
	assert_true(module.try_activate(h.player))
	assert_true(e.is_emp_disrupted(), "the module took the apply_emp path")
	assert_eq(e.process_mode, Node.PROCESS_MODE_INHERIT, "never process-disabled")
	var b: Node2D = BULLET_SCENE.instantiate()
	h.root.add_child(b)
	b.global_position = e.global_position + Vector2(0.0, 110.0)
	b.rotation = 0.0
	b.expired.connect(b.queue_free)
	var t0 := f.route_time()
	var pos := e.global_position
	var hit_in_window := false
	var moved_in_window := false
	var resumed_after := -1
	for j in range(1, 340):
		await get_tree().physics_frame
		if f.route_time() > t0:
			resumed_after = j
			break
		if e.global_position != pos:
			moved_in_window = true
		if e.health.current_health < 1000 and e.is_emp_disrupted():
			hit_in_window = true
	assert_true(hit_in_window, "a real bullet hit it during the window")
	assert_false(moved_in_window, "held in place for the window")
	assert_almost_eq(resumed_after, 300, 1, "the route resumes 5 s of physics ticks later (+-1)")
	assert_eq(e.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq(brain.tick_count, 0, "the brain never ticked on real physics")
	assert_true(e.is_ai_suspended())
	assert_true(e.is_route_driven())


func test_a_repeat_emp_on_a_route_driven_carrier_never_calls_its_brain() -> void:
	var h := _world()
	var c := CARRIER.instantiate() as Carrier
	c.get_node("Brain").set_script(_CountingCarrierBrain)
	var f := _follower(_route([Vector2(640, 100), Vector2(640, 200)], 10.0))
	c.add_child(f)
	h.root.add_child(c)
	f.set_physics_process(false)
	var brain := c.get_node("Brain")
	assert_true(c.is_route_driven(), "precondition")
	c.apply_emp(5.0, null)
	c.apply_emp(6.0, null)
	assert_eq(brain.started, 0, "no on_emp_started()")
	assert_eq(brain.refreshed, 0, "no on_emp_refreshed()")
	assert_almost_eq(c.emp_seconds_left(), 6.0, 1e-6, "the window is the longer one")
