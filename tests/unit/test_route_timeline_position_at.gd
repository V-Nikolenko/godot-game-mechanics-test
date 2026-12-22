## `RouteTimeline.position_at(t)` (Phase 15 t20a): `sample(t).position` alone, without the heading or a `RouteSample`, for
## `LayoutLint`'s per-tick sweeps (L6 fire_in_frame, L9 laser_crossing). The lint's output must not change by using it (gate-time
## rule 4: a bit-identical speed-up), so this pins it **bit for bit** (`==`, never almost-equal) to `sample()` on every route
## shape the timeline handles (straight, Bezier handles, holds with `speed_after`, eased legs, a self-crossing loop, a trailing hold,
## one point, none) and on every route template, before, inside and past each route's time.
extends GutTest

const DT := 1.0 / 64.0
const TEMPLATES := "res://assault/layout/templates/"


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


## Every sampled time (every `step` s from -0.5 to past the end, each also off that grid) at which `position_at()` differs from
## `sample().position`, as "t: a != b" lines; `count` gets the number of times compared.
func _mismatches(route: EnemyRoute, count: Array, step: float) -> PackedStringArray:
	var out := PackedStringArray()
	var tl := RouteTimeline.new(route)
	var total := tl.total_time()
	var times: Array[float] = [-1.0, 0.0, total, total + 0.37, total + 5.0]
	var t := -0.5
	while t <= total + 0.5:
		times.append(t)
		times.append(t + step * 0.37)  # off the grid too
		t += step
	for x in times:
		count[0] = int(count[0]) + 1
		var a := tl.position_at(x)
		var b := tl.sample(x).position
		if a != b:
			out.append("%.6f: %s != %s" % [x, a, b])
	return out


func _assert_identical(route: EnemyRoute, what: String, min_times := 10, step := DT) -> void:
	var count := [0]
	var bad := _mismatches(route, count, step)
	assert_gte(int(count[0]), min_times, "%s: compared at least %d times" % [what, min_times])
	assert_eq(bad.size(), 0, "%s: position_at() == sample().position at every time%s"
			% [what, "" if bad.is_empty() else " (first: %s)" % bad[0]])


func test_a_straight_route() -> void:
	_assert_identical(_route([Vector2(100, 100), Vector2(500, 100)]), "straight", 100)


func test_bezier_handles_and_holds_with_a_new_speed() -> void:
	var r := _route([Vector2(-40, -60), Vector2(300, 220), Vector2(900, 260), Vector2(1400, -80)], 260.0,
			{1: [Vector2(-120, -40), Vector2(120, 40)], 2: [Vector2(-80, 60), Vector2(80, -60)]})
	r.stops = [_stop(1, 0.8, 420.0), _stop(2, 1.3)] as Array[RouteStop]
	_assert_identical(r, "bezier with holds", 200)


func test_eased_legs() -> void:
	var r := _route([Vector2(0, -50), Vector2(400, 300), Vector2(800, 300), Vector2(1300, 900)], 300.0)
	r.ease_legs = true
	r.stops = [_stop(1, 0.5), _stop(2, 0.0, 150.0)] as Array[RouteStop]
	_assert_identical(r, "eased legs", 200)


func test_a_self_crossing_loop_and_a_zero_hold() -> void:
	var r := _route([Vector2(100, 100), Vector2(500, 100), Vector2(300, -100), Vector2(300, 300)], 180.0,
			{1: [Vector2(0, -80), Vector2(0, 80)]})
	r.stops = [_stop(1, 0.0), _stop(2, 0.6)] as Array[RouteStop]
	_assert_identical(r, "loop", 200)


func test_one_point_and_no_point() -> void:
	_assert_identical(_route([Vector2(640, -100)]), "one point")
	_assert_identical(_route([]), "no point")


func test_every_route_template() -> void:
	var names: Array[String] = []
	for f in DirAccess.get_files_at(TEMPLATES):
		if f.ends_with(".tres"):
			names.append(f)
	assert_gte(names.size(), 20, "the route templates are found (%d)" % names.size())
	for f in names:
		var r := load(TEMPLATES + f) as EnemyRoute
		# A coarser grid than the shapes above (46 routes of up to ~20 s): the rows stay cheap and still land on every leg and hold.
		_assert_identical(r, f, 20, 0.1)
		_assert_identical(r.mirrored(), f + " mirrored", 20, 0.1)
