@tool
class_name RouteSample
extends RefCounted
## One point in time on a route (Phase 15 t2, plan §2.3), returned by `RouteTimeline.sample()`.

## View pixels, (0, 0) = top-left of the frame the route is anchored to.
var position := Vector2.ZERO
## Radians of travel; the last non-zero heading while held.
var heading := 0.0
## px/s along the curve; 0 while held.
var speed := 0.0
## Leg being flown, or about to be flown during a hold (leg i runs from point i to i + 1).
var leg := 0
var holding := false
## t >= total_time().
var done := false
