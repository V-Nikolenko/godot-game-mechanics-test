@tool
class_name RouteStopMarker
extends Node
## A pause on the parent path (`LayoutSpawn` or `RouteLaunchPath`), Phase 15 t7, plan §2.8. Compiles to a `RouteStop`; the
## path's stop markers become `route.stops` in child order, so a cue's `stop` is the index among them.

## Curve point index, 1 ... n-2 (the first and last points cannot be stops; t8's lint reports it).
@export var point: int = 1:
	set(value):
		point = value
		_redraw_parent()
## Seconds held on the point.
@export var hold: float = 0.0:
	set(value):
		hold = maxf(value, 0.0)
		_redraw_parent()
## Speed (px/s) of the legs after this stop; 0 = keep the current speed.
@export var speed_after: float = 0.0:
	set(value):
		speed_after = maxf(value, 0.0)
		_redraw_parent()


func to_stop() -> RouteStop:
	var s := RouteStop.new()
	s.point = point
	s.hold = hold
	s.speed_after = speed_after
	return s


func _redraw_parent() -> void:
	if Engine.is_editor_hint() and get_parent() is CanvasItem:
		(get_parent() as CanvasItem).queue_redraw()
