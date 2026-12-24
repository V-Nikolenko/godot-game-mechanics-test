## A capital ship's exhaust trail: an `EngineWake` puff every `spacing` px each live engine travels. Extracted from the Dreadnought's brain with no behaviour
## change (Phase 18 t9, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.9; the design's reasons are Phase 12's §2.9), so a second ship can burn the same trail.
##
## The owner calls `tick()` once per tick of its own while the engines burn (no other clock) and `reset()` on every tick they do not. It decides when that is,
## and what the factors are.
##
## `points` is id -> Callable returning that engine's live exhaust `Node2D`, or null once the engine is a wreck; they are read in insertion order. Make them
## from methods, not lambdas: a lambda would hold whatever it captured.
##
## A puff is skipped, and counted, with no `HazardContainer` or with `max_live` of this trail's own alive. It never hurts or steers `owner_group`.
class_name WakeTrail
extends RefCounted

const WAKE_SCENE: PackedScene = preload("res://assault/scenes/hazards/engine_wake/engine_wake.tscn")

var _tree_host: Node2D
var _points: Dictionary
var _spacing: float
var _max_live: int
var _owner_group: StringName
var _radius_factor: float = 1.0
var _life_factor: float = 1.0
## Id -> the point's world position at the last tick, and the distance it has travelled since its last puff (px).
var _last: Dictionary = {}
var _travelled: Dictionary = {}
## This trail's own puffs (spawned, not yet freed): `max_live` counts these only.
var _own: Array = []  # untyped: a freed puff must stay readable
var _spawned: int = 0
var _skipped: int = 0


func _init(tree_host: Node2D, points: Dictionary, spacing: float, max_live: int, owner_group: StringName) -> void:
	_tree_host = tree_host
	_points = points
	_spacing = spacing
	_max_live = max_live
	_owner_group = owner_group


## Multiplies the footprint and the life of every puff laid from now on.
func set_factors(radius_factor: float, life_factor: float) -> void:
	_radius_factor = radius_factor
	_life_factor = life_factor


func tick() -> void:
	for id in _points:
		var point: Node2D = (_points[id] as Callable).call() as Node2D
		if point == null:
			_last.erase(id)
			_travelled.erase(id)
			continue
		var at := point.global_position
		var travelled: float = float(_travelled.get(id, 0.0))
		if _last.has(id):
			travelled += at.distance_to(_last[id])
		_last[id] = at
		while travelled >= _spacing:
			travelled -= _spacing
			_lay(at)
		_travelled[id] = travelled


## Drops the tracking: the next tick starts a fresh spacing. The puffs already laid burn on, and still count.
func reset() -> void:
	_last.clear()
	_travelled.clear()


## Puffs laid so far.
func spawned() -> int:
	return _spawned


## Spacing slots skipped (no hazard container, or the live cap).
func skipped() -> int:
	return _skipped


## Own puffs not yet freed (one waiting for its deferred attach counts).
func live() -> int:
	var alive: Array = []
	for w: Variant in _own:
		if is_instance_valid(w) and not w.is_queued_for_deletion():
			alive.append(w)
	_own = alive
	return alive.size()


## One puff at [param at], deferred into the hazard container (`spawn_into`).
func _lay(at: Vector2) -> void:
	var container := Hazards.container(_tree_host.get_tree())
	if container == null or live() >= _max_live:
		_skipped += 1
		return
	var puff := WAKE_SCENE.instantiate() as EngineWake
	puff.set_owner_group(_owner_group)
	puff.set_scale_factors(_radius_factor, _life_factor)
	puff.spawn_into(container, at)
	_own.append(puff)
	_spawned += 1
