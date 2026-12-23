@tool
class_name LayoutPath
extends Path2D
## What a drawn route path has in common (Phase 15 t7, plan §2.8): the route's speed and facing, its `RouteStopMarker` /
## `RouteCueMarker` children, and the editor overlay that shows its timing (a tick every `TICK_SECONDS` of travel, so spacing
## shows speed; stop circles with their hold; cue diamonds with the action name). `LayoutSpawn` (a ship's route) and
## `RouteLaunchPath` (a route a launcher sends its ships on) extend it. `curve` is drawn with Godot's own path tool; `Path2D`
## redraws itself when it changes, which also runs `_draw()` here. Nothing is drawn at runtime.

const TICK_SECONDS := 0.5
const COLOR_PATH := Color(0.55, 0.85, 1.0, 0.9)
const COLOR_STOP := Color(1.0, 0.8, 0.2, 0.95)
const COLOR_CUE := Color(1.0, 0.35, 0.35, 0.95)
const FAINT := 0.25

## px/s along the curve on the first leg (judgement, the `EnemyRoute` default).
@export var speed: float = 240.0:
	set(value):
		speed = value
		_changed()
@export var face: EnemyRoute.RouteFace = EnemyRoute.RouteFace.TRAVEL:
	set(value):
		face = value
		_changed()
## Radians, for FIXED (nose-down convention, see `EnemyRoute.face_angle`).
@export var face_angle: float = 0.0:
	set(value):
		face_angle = value
		_changed()
@export var ease_legs: bool = false:
	set(value):
		ease_legs = value
		_changed()


## The `RouteStopMarker` children, in order (their index is a cue's `stop`).
func stop_markers() -> Array[RouteStopMarker]:
	var out: Array[RouteStopMarker] = []
	for c in get_children():
		if c is RouteStopMarker:
			out.append(c)
	return out


func cue_markers() -> Array[RouteCueMarker]:
	var out: Array[RouteCueMarker] = []
	for c in get_children():
		if c is RouteCueMarker:
			out.append(c)
	return out


func point_count() -> int:
	return curve.point_count if curve != null else 0


func _changed() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	_draw_overlay()


## Subclasses draw more on top; the base draws this path's timing, dimmed with a parent the preview difficulty lacks.
func _draw_overlay() -> void:
	var parent := get_parent()
	var alpha := 1.0
	if parent != null and &"difficulty_mask" in parent:
		alpha = AssaultLayout.preview_alpha(parent, parent.get(&"difficulty_mask"))
	_draw_timing(alpha)


## The route the overlay draws: `route_from_path()` with **every** cue marker, masked or not, in `cue_markers()` order, so a cue the
## preview difficulty lacks is drawn dimmed instead of dropped.
func timing_route() -> EnemyRoute:
	var route := LayoutCompiler.route_from_path(self)
	var cues: Array[RouteCue] = []
	for marker in cue_markers():
		cues.append(marker.to_cue())
	route.cues = cues
	return route


## Ticks, stops and cues of this path's own route, in local coordinates.
func _draw_timing(alpha: float) -> void:
	if point_count() < 2:
		return
	var to_local_xf := LayoutCompiler.frame_transform(self).affine_inverse()
	var route := LayoutCompiler.drawable_route(timing_route())
	var markers := cue_markers()
	var timeline := RouteTimeline.new(route)
	var total := timeline.total_time()
	var font := ThemeDB.fallback_font
	var t := 0.0
	while t <= total + 1e-6:
		draw_circle(to_local_xf * timeline.sample(t).position, 2.5, _a(COLOR_PATH, alpha))
		t += TICK_SECONDS
	for st in route.stops:
		var p := curve.get_point_position(st.point)
		draw_arc(p, 9.0, 0.0, TAU, 20, _a(COLOR_STOP, alpha), 2.0)
		draw_string(font, p + Vector2(12.0, -6.0), "hold %.1f s" % st.hold, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
				_a(COLOR_STOP, alpha))
	for i in route.cues.size():
		var cue := route.cues[i]
		var cue_alpha := alpha * AssaultLayout.preview_alpha(self, markers[i].difficulty_mask)
		var at := timeline.cue_time(cue)
		if at < 0.0 or at > total:
			continue
		var p := to_local_xf * timeline.sample(at).position
		var d := 7.0
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0)]),
				_a(COLOR_CUE, cue_alpha))
		draw_string(font, p + Vector2(10.0, 14.0), String(cue.action), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _a(COLOR_CUE, cue_alpha))


## A polyline of `route` (frame coordinates) sampled every `TICK_SECONDS / 2`, drawn in local coordinates.
func _draw_route_line(route: EnemyRoute, color: Color, width := 1.5) -> void:
	if route == null or route.curve == null or route.curve.point_count < 2:
		return
	var to_local_xf := LayoutCompiler.frame_transform(self).affine_inverse()
	var timeline := RouteTimeline.new(LayoutCompiler.drawable_route(route))
	var total := timeline.total_time()
	var pts := PackedVector2Array()
	var t := 0.0
	while t < total:
		pts.append(to_local_xf * timeline.sample(t).position)
		t += TICK_SECONDS * 0.5
	pts.append(to_local_xf * timeline.sample(total).position)
	if pts.size() >= 2:
		draw_polyline(pts, color, width)


static func _a(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * alpha)
