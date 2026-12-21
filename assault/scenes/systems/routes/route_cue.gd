@tool
class_name RouteCue
extends Resource
## An action marker on an `EnemyRoute` (Phase 15 t2, plan §2.3). Data only in t2: t4 gives cues their behaviour.
## `RouteTimeline.cue_time()` resolves when it fires.

## Seconds since spawn; used when `stop` < 0.
@export var time: float = -1.0
## Index into `route.stops`; the cue fires at that stop's arrival + `offset`.
@export var stop: int = -1
@export var offset: float = 0.0
@export var action: StringName = &""
## Flat values only (numbers, strings, StringNames, bools).
@export var params: Dictionary = {}
