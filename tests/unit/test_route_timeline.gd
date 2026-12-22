## RouteTimeline / EnemyRoute (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.3, Phase 15 t2): the pure path math.
## Intent tests, no tree. A straight two-point route is exact; the loop and mirror rows are the two the naive
## implementations fail (get_closest_offset on a self-crossing curve; mirroring bezier handles like points).
extends GutTest

const DT := 1.0 / 64.0


func _route(points: Array, speed := 200.0, handles := {}) -> EnemyRoute:
	var r := EnemyRoute.new()
	r.speed = speed
	var c := Curve2D.new()
	for i in points.size():
		var h: Array = handles.get(i, [Vector2.ZERO, Vector2.ZERO])
		c.add_point(points[i], h[0], h[1])
	r.curve = c
	return r


func _stop(point: int, hold: float, speed_after := 0.0) -> RouteStop:
	var s := RouteStop.new()
	s.point = point
	s.hold = hold
	s.speed_after = speed_after
	return s


func _straight(speed := 200.0) -> EnemyRoute:
	return _route([Vector2(100, 100), Vector2(500, 100)], speed)


func test_straight_route_total_time_and_midpoint() -> void:
	var tl := RouteTimeline.new(_straight())
	assert_almost_eq(tl.length(), 400.0, 0.01)
	assert_almost_eq(tl.total_time(), 2.0, 0.001)
	var mid := tl.sample(1.0)
	assert_almost_eq(mid.position.x, 300.0, 0.5)
	assert_almost_eq(mid.position.y, 100.0, 0.5)
	assert_almost_eq(mid.speed, 200.0, 0.01)
	assert_false(mid.holding)
	assert_false(mid.done)
	assert_true(tl.sample(2.0).done)


func test_a_stop_holds_for_exactly_its_hold() -> void:
	var r := _route([Vector2(0, 0), Vector2(200, 0), Vector2(200, 200)])
	r.stops = [_stop(1, 1.5)] as Array[RouteStop]
	var tl := RouteTimeline.new(r)
	var times := tl.time_at_stop(0)
	assert_almost_eq(times.x, 1.0, 0.001, "arrival")
	assert_almost_eq(times.y, 2.5, 0.001, "departure")
	assert_almost_eq(tl.total_time(), 3.5, 0.001)
	var n := 0
	var t := times.x
	while t < times.y - 1e-6:
		var s := tl.sample(t)
		assert_true(s.holding)
		assert_eq(s.speed, 0.0)
		assert_lt(s.position.distance_to(Vector2(200, 0)), 0.01, "held on the point")
		n += 1
		t += DT
	assert_gt(n, 90, "the hold was actually sampled")
	var after := tl.sample(times.y + 0.1)
	assert_false(after.holding)
	assert_gt(after.position.y, 5.0, "moving again")


func test_speed_after_changes_the_second_leg() -> void:
	var r := _route([Vector2(0, 0), Vector2(200, 0), Vector2(200, 400)])
	var plain := RouteTimeline.new(r).total_time()
	assert_almost_eq(plain, 1.0 + 2.0, 0.001)
	r.stops = [_stop(1, 0.0, 400.0)] as Array[RouteStop]
	var tl := RouteTimeline.new(r)
	assert_almost_eq(tl.total_time(), 1.0 + 1.0, 0.001)
	assert_almost_eq(tl.sample(1.5).speed, 400.0, 0.01)


func test_speed_after_persists_to_later_legs() -> void:
	var r := _route([Vector2(0, 0), Vector2(100, 0), Vector2(200, 0), Vector2(300, 0)], 100.0)
	r.stops = [_stop(1, 0.0, 200.0)] as Array[RouteStop]
	var tl := RouteTimeline.new(r)
	assert_almost_eq(tl.total_time(), 1.0 + 0.5 + 0.5, 0.001)


func test_ease_legs_keeps_total_time_and_stops_at_a_stop() -> void:
	var r := _route([Vector2(0, 0), Vector2(200, 0), Vector2(200, 200)])
	var plain := RouteTimeline.new(r).total_time()
	r.ease_legs = true
	r.stops = [_stop(1, 0.5)] as Array[RouteStop]
	var tl := RouteTimeline.new(r)
	assert_almost_eq(tl.total_time(), plain + 0.5, 0.001, "ease does not change the leg time")
	assert_almost_eq(tl.sample(0.0).speed, 0.0, 0.01)
	assert_almost_eq(tl.sample(1.0).speed, 0.0, 0.01, "speed 0 at the stop")
	assert_almost_eq(tl.sample(0.5).speed, 300.0, 0.5, "peak of a smoothstep is 1.5 x the mean speed")
	assert_lt(tl.sample(0.25).position.x, 50.0, "eased in: behind the constant-speed position")
	assert_almost_eq(tl.sample(0.5).position.x, 100.0, 0.5)


func test_heading_follows_the_tangent_and_is_kept_while_held() -> void:
	var r := _route([Vector2(0, 0), Vector2(200, 0), Vector2(200, 200)])
	r.stops = [_stop(1, 1.0)] as Array[RouteStop]
	var tl := RouteTimeline.new(r)
	assert_almost_eq(tl.sample(0.5).heading, 0.0, 0.01)
	assert_almost_eq(tl.sample(1.5).heading, 0.0, 0.01, "kept while held: the arrival heading")
	assert_almost_eq(tl.sample(2.5).heading, PI * 0.5, 0.01, "+y is down")


func test_loop_route_stop_on_a_point_lying_on_an_earlier_segment() -> void:
	# Point 3 lies exactly on segment 0-1 (a self-crossing path); get_closest_offset would put it at offset 150.
	var r := _route([Vector2(0, 0), Vector2(300, 0), Vector2(300, 300), Vector2(150, 0), Vector2(150, -100)])
	r.stops = [_stop(1, 0.5), _stop(3, 0.5)] as Array[RouteStop]
	var tl := RouteTimeline.new(r)
	var s1 := tl.time_at_stop(0)
	var s3 := tl.time_at_stop(1)
	assert_gt(s3.x, s1.y, "the stop on point 3 comes after the stop on point 1")
	var held := tl.sample((s3.x + s3.y) * 0.5)
	assert_true(held.holding)
	assert_lt(held.position.distance_to(Vector2(150, 0)), 1.0, "held at point 3, not at the earlier crossing")
	assert_almost_eq(tl.time_at_point(3), s3.x, 0.001)
	var expect := (300.0 + 300.0 + sqrt(150.0 * 150.0 + 300.0 * 300.0)) / 200.0 + 0.5
	assert_almost_eq(s3.x, expect, 0.05)


func _curvy() -> EnemyRoute:
	return _route(
		[Vector2(200, 50), Vector2(900, 200), Vector2(400, 500), Vector2(1000, 650)],
		220.0,
		{
			0: [Vector2.ZERO, Vector2(180, 60)],
			1: [Vector2(-120, -40), Vector2(150, 90)],
			2: [Vector2(-200, 30), Vector2(100, -70)],
			3: [Vector2(-90, -20), Vector2.ZERO],
		})


func test_mirrored_samples_are_the_mirror_image_with_nonzero_handles() -> void:
	var r := _curvy()
	r.stops = [_stop(1, 0.4), _stop(2, 0.3)] as Array[RouteStop]
	var tl := RouteTimeline.new(r)
	var mt := RouteTimeline.new(r.mirrored())
	assert_almost_eq(mt.total_time(), tl.total_time(), 0.01)
	for f in [0.1, 0.37, 0.5, 0.83]:
		var t: float = f * tl.total_time()
		var a := tl.sample(t)
		var b := mt.sample(t)
		assert_almost_eq(b.position.x, 1280.0 - a.position.x, 0.5, "x at %s" % f)
		assert_almost_eq(b.position.y, a.position.y, 0.5, "y at %s" % f)


func test_mirrored_about_zero_is_for_launch_routes() -> void:
	var r := _curvy()
	var tl := RouteTimeline.new(r)
	var mt := RouteTimeline.new(r.mirrored(0.0))
	for f in [0.1, 0.37, 0.5, 0.83]:
		var t: float = f * tl.total_time()
		assert_almost_eq(mt.sample(t).position.x, -tl.sample(t).position.x, 0.5)
		assert_almost_eq(mt.sample(t).position.y, tl.sample(t).position.y, 0.5)


func test_mirror_negates_face_angle_and_copies_stops_and_cues() -> void:
	var r := _curvy()
	r.face_angle = 0.4
	r.stops = [_stop(1, 0.4)] as Array[RouteStop]
	var cue := RouteCue.new()
	cue.stop = 0
	cue.offset = 0.2
	cue.action = &"fire"
	cue.params = {"n": 3}
	r.cues = [cue] as Array[RouteCue]
	var m := r.mirrored()
	assert_almost_eq(m.face_angle, -0.4, 1e-6)
	assert_eq(m.stops.size(), 1)
	assert_eq(m.cues.size(), 1)
	assert_eq(m.cues[0].action, &"fire")
	assert_ne(m.cues[0], cue, "a copy, not the same resource")
	m.cues[0].params["n"] = 9
	assert_eq(cue.params["n"], 3, "params are copied deeply")
	assert_eq(m.curve.get_point_in(1), Vector2(120, -40), "handles are relative: (-hx, hy)")
	assert_eq(m.curve.get_point_position(0), Vector2(1080, 50))


func test_translated_moves_every_sample() -> void:
	var r := _curvy()
	var tl := RouteTimeline.new(r)
	var tt := RouteTimeline.new(r.translated(Vector2(30, -20)))
	for f in [0.0, 0.2, 0.6, 1.0]:
		var t: float = f * tl.total_time()
		var d := tt.sample(t).position - tl.sample(t).position
		assert_lt(d.distance_to(Vector2(30, -20)), 0.01)
	assert_eq(r.curve.get_point_position(0), Vector2(200, 50), "the source is untouched")


func test_with_point_replaces_one_point() -> void:
	var r := _straight()
	var w := r.with_point(1, Vector2(500, 300))
	assert_eq(w.curve.get_point_position(1), Vector2(500, 300))
	assert_eq(r.curve.get_point_position(1), Vector2(500, 100))
	assert_almost_eq(RouteTimeline.new(w).length(), Vector2(400, 200).length(), 0.01)


func test_t_is_clamped() -> void:
	var tl := RouteTimeline.new(_straight())
	assert_eq(tl.sample(-5.0).position, tl.sample(0.0).position)
	assert_lt(tl.sample(-5.0).position.distance_to(Vector2(100, 100)), 0.01)
	var late := tl.sample(99.0)
	assert_lt(late.position.distance_to(Vector2(500, 100)), 0.01)
	assert_true(late.done)


func test_a_stop_on_the_first_or_last_point_is_rejected() -> void:
	var r := _route([Vector2(0, 0), Vector2(200, 0), Vector2(400, 0)])
	r.stops = [_stop(0, 5.0), _stop(2, 5.0), _stop(1, 1.0)] as Array[RouteStop]
	var tl := RouteTimeline.new(r)
	assert_push_error_count(2)
	assert_almost_eq(tl.total_time(), 2.0 + 1.0, 0.001, "only the valid stop counts")
	assert_eq(tl.time_at_stop(0), Vector2(-1, -1))
	assert_almost_eq(tl.time_at_stop(2).x, 1.0, 0.001)


func test_a_one_point_curve_is_done_at_once() -> void:
	var tl := RouteTimeline.new(_route([Vector2(40, 50)]))
	assert_eq(tl.total_time(), 0.0)
	var s := tl.sample(0.0)
	assert_true(s.done)
	assert_eq(s.position, Vector2(40, 50))


func test_cue_time_resolves_by_time_or_by_stop() -> void:
	var r := _route([Vector2(0, 0), Vector2(200, 0), Vector2(200, 200)])
	r.stops = [_stop(1, 1.0)] as Array[RouteStop]
	var tl := RouteTimeline.new(r)
	var by_time := RouteCue.new()
	by_time.time = 0.75
	assert_almost_eq(tl.cue_time(by_time), 0.75, 1e-6)
	var by_stop := RouteCue.new()
	by_stop.stop = 0
	by_stop.offset = 0.5
	assert_almost_eq(tl.cue_time(by_stop), 1.5, 1e-6, "arrival + offset")
	var bad := RouteCue.new()
	bad.stop = 4
	assert_eq(tl.cue_time(bad), -1.0)


func test_metadata_defaults() -> void:
	var r := EnemyRoute.new()
	assert_eq(r.speed, 240.0)
	assert_eq(r.face, EnemyRoute.RouteFace.TRAVEL)
	assert_eq(r.entry_edge, EnemyRoute.RouteEdge.NONE)
	assert_eq(r.slide_range, Vector2.ZERO)
	assert_false(r.ease_legs)
