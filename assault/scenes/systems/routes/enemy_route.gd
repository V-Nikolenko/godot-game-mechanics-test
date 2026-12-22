@tool
class_name EnemyRoute
extends Resource
## A drawn path with pauses and action markers (Phase 15 t2, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.3).
## Points are **view pixels**: (0, 0) is the top-left of the 1280 x 720 frame the route is anchored to, +y down.
## No WORLD_SCALE anywhere. Never privatised (it is authored data, read by `RouteTimeline`); the follower (t3) holds
## its own clock. Flat apart from the curve and two typed arrays.

## `face`: which way the hull points. Append-only.
enum RouteFace { TRAVEL, FIXED, PLAYER }
## `entry_edge`: template metadata (§2.20), the screen edge point 0 sits on. RIGHT is LEFT mirrored. Never read at runtime.
## Append-only.
enum RouteEdge { TOP, LEFT, BOTTOM, NONE }

## Point 0 is the spawn point.
@export var curve: Curve2D
## px/s along the curve on the first leg (judgement).
@export var speed: float = 240.0
@export var stops: Array[RouteStop] = []
@export var cues: Array[RouteCue] = []
@export var face: RouteFace = RouteFace.TRAVEL
## Radians, for FIXED: the nose's direction measured from **nose down** (0 = down, PI/2 = left, -PI/2 = right; the old
## `EnemyPathMover.look_angle` convention). The follower applies `EnemyMover.sprite_forward_angle_of()`, so any sprite's nose
## points that way, and `mirrored()`'s negation is a true reflection (Phase 15 t3).
@export var face_angle: float = 0.0
## Each leg eases in and out (smoothstep on arc length); the leg time is unchanged.
@export var ease_legs: bool = false
@export var entry_edge: RouteEdge = RouteEdge.NONE
## Template metadata (§2.20): how far (min, max, px) the body may slide along its entry edge and stay lint-clean.
@export var slide_range: Vector2 = Vector2.ZERO


## The mirror image about the vertical line x = `axis_x`. A view route mirrors about 640 (x' = 1280 - x); a launch
## route (relative to its launch point) mirrors about 0. Handles are relative to their point, so a handle (hx, hy)
## becomes (-hx, hy) (mirroring them like points would turn the curve inside out).
func mirrored(axis_x := 640.0) -> EnemyRoute:
	var r := _copy()
	var c := Curve2D.new()
	if curve != null:
		c.bake_interval = curve.bake_interval
		for i in curve.point_count:
			var p := curve.get_point_position(i)
			var hi := curve.get_point_in(i)
			var ho := curve.get_point_out(i)
			c.add_point(Vector2(2.0 * axis_x - p.x, p.y), Vector2(-hi.x, hi.y), Vector2(-ho.x, ho.y))
	r.curve = c
	r.face_angle = -face_angle
	return r


## Every point moved by `offset`; handles are relative, so they are unchanged.
func translated(offset: Vector2) -> EnemyRoute:
	var r := _copy()
	var c := Curve2D.new()
	if curve != null:
		c.bake_interval = curve.bake_interval
		for i in curve.point_count:
			c.add_point(curve.get_point_position(i) + offset, curve.get_point_in(i), curve.get_point_out(i))
	r.curve = c
	return r


## A copy with point `index` moved to `p` (handles kept). An index out of range is an error and returns a plain copy.
func with_point(index: int, p: Vector2) -> EnemyRoute:
	var r := translated(Vector2.ZERO)
	if r.curve == null or index < 0 or index >= r.curve.point_count:
		push_error("EnemyRoute.with_point: index %d out of range" % index)
		return r
	r.curve.set_point_position(index, p)
	return r


## Everything but the curve, copied (stops and cues are duplicated; cue params deeply).
func _copy() -> EnemyRoute:
	var r := EnemyRoute.new()
	r.speed = speed
	r.face = face
	r.face_angle = face_angle
	r.ease_legs = ease_legs
	r.entry_edge = entry_edge
	r.slide_range = slide_range
	var s: Array[RouteStop] = []
	for st in stops:
		s.append(st.duplicate() if st != null else null)
	r.stops = s
	var cs: Array[RouteCue] = []
	for cu in cues:
		if cu == null:
			cs.append(null)
			continue
		var d: RouteCue = cu.duplicate()
		d.params = cu.params.duplicate(true)
		cs.append(d)
	r.cues = cs
	return r
