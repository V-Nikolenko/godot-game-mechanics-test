@tool
class_name RouteTimeline
extends RefCounted
## The pure math of an `EnemyRoute` (Phase 15 t2, plan §2.3): constant-speed sampling with stops. Built once per route
## (`RouteTimeline.new(route)` bakes the curve once); no tree, no clock, no rng.
##
## **The offset of each curve point along the baked length is the cumulative sum of its segments' lengths** (each
## segment measured as its own two-point curve), scaled so the sum equals the whole curve's baked length. Never
## `get_closest_offset(point)`: on a looping or self-crossing curve a later point lying on an earlier segment would
## get the earlier offset.

const _HEADING_EPS := 0.5
## Segments shorter than this (a zero hold, a zero-length leg) are not stored.
const _MIN_SPAN := 1e-9

var _route: EnemyRoute
var _curve: Curve2D
var _length := 0.0
var _point_offset := PackedFloat64Array()
var _point_time := PackedFloat64Array()
var _stop_times: Array[Vector2] = []
## Parallel segment arrays: kind (0 leg, 1 hold), start / end time, start offset, span (leg length or 0), leg index.
var _seg_hold := PackedByteArray()
var _seg_t0 := PackedFloat64Array()
var _seg_t1 := PackedFloat64Array()
var _seg_off := PackedFloat64Array()
var _seg_span := PackedFloat64Array()
var _seg_leg := PackedInt32Array()
var _total := 0.0


func _init(route: EnemyRoute) -> void:
	_route = route
	_curve = route.curve if route != null else null
	var n := _curve.point_count if _curve != null else 0
	_stop_times.resize(route.stops.size() if route != null else 0)
	for i in _stop_times.size():
		_stop_times[i] = Vector2(-1.0, -1.0)
	_point_time.resize(n)
	_point_offset.resize(n)
	if n < 2:
		if n == 1:
			_point_time[0] = 0.0
		return
	_length = _curve.get_baked_length()
	_bake_point_offsets(n)
	_build_segments(n)


func total_time() -> float:
	return _total


## Baked arc length of the whole curve, px.
func length() -> float:
	return _length


## The nominal speed (span / duration) of the last leg, px/s: the speed a `RouteFollower` keeps when it leaves past the route's
## end (Phase 15 t3). A trailing hold is skipped (zero-length legs are never stored, so this is the last non-zero leg); with
## `ease_legs` it is the leg's nominal speed, not the eased 0 at its end. 0 with no leg (fewer than two points).
func exit_speed() -> float:
	for i in range(_seg_hold.size() - 1, -1, -1):
		if _seg_hold[i] == 0:
			return _seg_span[i] / (_seg_t1[i] - _seg_t0[i])
	return 0.0


## (arrival, departure) of `route.stops[i]`; (-1, -1) for an invalid stop or index.
func time_at_stop(i: int) -> Vector2:
	if i < 0 or i >= _stop_times.size():
		return Vector2(-1.0, -1.0)
	return _stop_times[i]


## First arrival at curve point `i`; -1 for an index out of range.
func time_at_point(i: int) -> float:
	if i < 0 or i >= _point_time.size():
		return -1.0
	return _point_time[i]


## When `cue` fires, seconds since spawn: its `time`, or its stop's arrival + `offset`; -1 for an invalid stop index.
func cue_time(cue: RouteCue) -> float:
	if cue.stop < 0:
		return cue.time
	var st := time_at_stop(cue.stop)
	if st.x < 0.0:
		return -1.0
	return st.x + cue.offset


func sample(t: float) -> RouteSample:
	var s := RouteSample.new()
	var n := _curve.point_count if _curve != null else 0
	s.done = t >= _total
	if n == 0:
		return s
	if n == 1 or _seg_t0.is_empty():
		s.position = _curve.get_point_position(0)
		s.done = true
		return s
	var tc := clampf(t, 0.0, _total)
	var i := _find_segment(tc)
	var off: float
	if _seg_hold[i] == 1:
		off = _seg_off[i]
		s.holding = tc < _seg_t1[i]
		s.leg = _seg_leg[i]
		s.speed = 0.0
		s.position = _position_at(off)
		s.heading = _heading_at(off, maxf(_seg_off[i] - 1.0, 0.0), _seg_off[i])
		return s
	var t0: float = _seg_t0[i]
	var dur: float = _seg_t1[i] - t0
	var span: float = _seg_span[i]
	var u := clampf((tc - t0) / dur, 0.0, 1.0)
	var along := u
	var speed := span / dur
	if _route.ease_legs:
		along = u * u * (3.0 - 2.0 * u)
		speed = span * 6.0 * u * (1.0 - u) / dur
	var start: float = _seg_off[i]
	off = start + span * along
	s.position = _position_at(off)
	s.heading = _heading_at(off, start, start + span)
	s.speed = 0.0 if tc >= _total else speed
	s.leg = _seg_leg[i]
	return s


## `sample(t).position` alone, by the same arithmetic, with no heading and no `RouteSample` (Phase 15 t20a): `LayoutLint`'s
## per-tick sweeps (L6, L9) read only the position, and the heading's `sample_baked_with_rotation()` was most of their cost.
## Keep it in step with `sample()`: `tests/unit/test_route_timeline_position_at.gd` asserts the two are equal bit for bit.
func position_at(t: float) -> Vector2:
	var n := _curve.point_count if _curve != null else 0
	if n == 0:
		return Vector2.ZERO
	if n == 1 or _seg_t0.is_empty():
		return _curve.get_point_position(0)
	var tc := clampf(t, 0.0, _total)
	var i := _find_segment(tc)
	if _seg_hold[i] == 1:
		return _position_at(_seg_off[i])
	var t0: float = _seg_t0[i]
	var dur: float = _seg_t1[i] - t0
	var span: float = _seg_span[i]
	var u := clampf((tc - t0) / dur, 0.0, 1.0)
	var along := u
	if _route.ease_legs:
		along = u * u * (3.0 - 2.0 * u)
	var start: float = _seg_off[i]
	var off: float = start + span * along
	return _position_at(off)


func _find_segment(t: float) -> int:
	var count := _seg_t0.size()
	# Linear scan: routes have a handful of legs and stops, and a follower samples once per tick.
	for i in count:
		if t < _seg_t1[i]:
			return i
	return count - 1


func _position_at(offset: float) -> Vector2:
	return _curve.sample_baked(clampf(offset, 0.0, _length), true)


## Heading of travel at `offset`, sampled strictly inside [lo, hi] so a corner takes the leg's own tangent.
func _heading_at(offset: float, lo: float, hi: float) -> float:
	var eps := minf(_HEADING_EPS, (hi - lo) * 0.25)
	var o := clampf(offset, lo + eps, hi - eps) if hi - lo > _MIN_SPAN else offset
	return _curve.sample_baked_with_rotation(clampf(o, 0.0, _length), true).get_rotation()


func _bake_point_offsets(n: int) -> void:
	var seg := PackedFloat64Array()
	var sum := 0.0
	for i in n - 1:
		var c := Curve2D.new()
		c.bake_interval = _curve.bake_interval
		c.add_point(_curve.get_point_position(i), Vector2.ZERO, _curve.get_point_out(i))
		c.add_point(_curve.get_point_position(i + 1), _curve.get_point_in(i + 1), Vector2.ZERO)
		var l := c.get_baked_length()
		seg.append(l)
		sum += l
	var scale := _length / sum if sum > _MIN_SPAN else 1.0
	var acc := 0.0
	_point_offset[0] = 0.0
	for i in n - 1:
		acc += seg[i] * scale
		_point_offset[i + 1] = acc
	_point_offset[n - 1] = _length


func _build_segments(n: int) -> void:
	# Valid stops by point, in array order. An invalid stop is reported once and ignored.
	var by_point := {}
	for si in _route.stops.size():
		var st := _route.stops[si]
		if st == null:
			continue
		if st.point < 1 or st.point > n - 2:
			push_error("RouteTimeline: stop %d on point %d is not between 1 and %d; ignored" % [si, st.point, n - 2])
			continue
		if not by_point.has(st.point):
			by_point[st.point] = []
		by_point[st.point].append(si)
	var speed := maxf(_route.speed, 0.001)
	var t := 0.0
	for p in n - 1:
		_point_time[p] = t
		if by_point.has(p):
			for si in by_point[p]:
				var st := _route.stops[si]
				var hold := maxf(st.hold, 0.0)
				_stop_times[si] = Vector2(t, t + hold)
				if hold > _MIN_SPAN:
					_add_segment(true, t, t + hold, _point_offset[p], 0.0, p)
					t += hold
				if st.speed_after > 0.0:
					speed = st.speed_after
		var span := _point_offset[p + 1] - _point_offset[p]
		var dur := span / speed
		if dur > _MIN_SPAN:
			_add_segment(false, t, t + dur, _point_offset[p], span, p)
			t += dur
	_point_time[n - 1] = t
	_total = t


func _add_segment(hold: bool, t0: float, t1: float, off: float, span: float, leg: int) -> void:
	_seg_hold.append(1 if hold else 0)
	_seg_t0.append(t0)
	_seg_t1.append(t1)
	_seg_off.append(off)
	_seg_span.append(span)
	_seg_leg.append(leg)
