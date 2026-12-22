@tool
class_name RouteStop
extends Resource
## A pause on an `EnemyRoute` (Phase 15 t2, plan §2.3). Plain data; `RouteTimeline` gives it meaning.

## Curve point index, 1 ... n-2. The first and last points cannot be stops (the timeline rejects them).
@export var point: int = 1
## Seconds the ship holds on the point (>= 0).
@export var hold: float = 0.0
## Speed (px/s) of the legs after this stop; 0 = keep the current speed. A later stop's value replaces it.
@export var speed_after: float = 0.0
