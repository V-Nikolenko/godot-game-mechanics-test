## ReinforcementBay — one launch point of a boss's reinforcements (IDEAS §10; Phase 11 §2.2, docs/plans/cmug256so0031m52wbxomst72/3-plan.md;
## built in t2). A `Node2D` child named `Bay` of the `EnemyModule` that launches; an optional `Marker2D` child `Mouth` is where escorts come out
## (default: the bay's own origin).
##
## Pure data and geometry: what to launch, when, and through which doors. `BossReinforcements` reads every bay of its host and runs them; the
## bay holds no clock. A bay whose part is destroyed is dead for good, unless its trigger is ON_OWN_DESTROYED
## (IDEAS §26: destroying a module changes what the player fights next).
##
## Tests: tests/integration/test_boss_reinforcements.gd.
class_name ReinforcementBay
extends Node2D

## Append-only.
##   PERIODIC        a launch every `period`, the first `first_delay` after the bay becomes active.
##   ON_SECTOR_LOSS  each destroyed part among `watch_ids` queues one launch.
##   ON_PHASE        entering the boss phase `on_phase` queues one launch.
##   ON_OWN_DESTROYED  the bay's own part being destroyed (once the bay is active) runs one door cycle on the wreck and launches once from the
##                   `Mouth`, then the bay is dead for good. One chance: a launch the cap or the Assault limit refuses is not retried. (Phase 12
##                   §2.2: an opt-in exception to "a bay stops with its part"; every other trigger still dies with its part.)
enum Trigger { PERIODIC, ON_SECTOR_LOSS, ON_PHASE, ON_OWN_DESTROYED }

## Unique within the host (`BossReinforcements` keys every query on it).
@export var bay_id: StringName = &""
@export var trigger: Trigger = Trigger.PERIODIC
## What one launch puts out (Open Space; Assault too when `assault_payload_scene` is null).
@export var payload_scene: PackedScene
## Assault's payload; null = `payload_scene`.
@export var assault_payload_scene: PackedScene
## Escorts per launch (before the live cap).
@export var count: int = 2
## Assault's count per launch (-1 = `count`).
@export var assault_count: int = -1
## PERIODIC: seconds between two launches' door openings.
@export var period: float = 12.0
## Assault's period (-1 = `period`).
@export var assault_period: float = -1.0
## PERIODIC: seconds from the bay becoming active to its first door opening.
@export var first_delay: float = 3.0
## Empty = active from the start; otherwise no trigger counts until the boss has reached this phase.
@export var active_from_phase: StringName = &""
## ON_SECTOR_LOSS (and any trigger with `loss_count` above 0): the part ids whose destruction each queues one launch.
@export var watch_ids: Array[StringName] = []
## ON_PHASE: the boss phase whose entry queues one launch.
@export var on_phase: StringName = &""
## The telegraph: the doors are OPENING this long before each launch.
@export var door_seconds: float = 0.8
## The doors stay OPEN this long after a launch (0 = they close at once).
@export var open_hold_seconds: float = 0.0
## True: the part is hittable only while its doors are open (the Carrier hangar rule).
@export var opens_part: bool = false
## Assault: launches per boss life (-1 = no limit).
@export var assault_launch_limit: int = -1
## Config fields written on each escort's own private config copy before it enters the tree (the `WaveManager` spawn-override idiom): property
## name -> value. How a boss makes its escorts attack sooner than the same ship does on a level rail, without touching the shared `.tres`. A key the
## config does not have is ignored.
@export var config_overrides: Dictionary = {}
## Assault: the routes this bay's escorts fly (Phase 15 t18, plan §2.19), **relative to the `Mouth`** (point 0 at (0, 0)), drawn as `RouteLaunchPath`
## children named `AssaultRoute0`, `AssaultRoute1` ... of this node and compiled once in `_ready()` by `LayoutCompiler.route_from_path()` (no `.tres`).
## Escort `i` of a launch takes route `i mod n`; a bay whose mouth lies left of the host's centre flies them mirrored about 0 (`route_for()`).
## **Empty (the default) keeps the escort exactly as before: `start_engaged`, boosted outward.** Open Space never reads it.
@export var assault_routes: Array[EnemyRoute] = []

## The options below (Phase 18 t1, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.1) are what a Carrier hangar needs of its bay. Each default is the
## launcher without the option, bit for bit.
@export_group("Hangar options")
## Most live escorts of this bay at once, beside the launcher's total cap (-1 = only the total cap).
@export var live_cap: int = -1
## PERIODIC only. The clock never queues a launch: the bay opens once the clock has reached its due time, its doors are shut, nothing is queued, its Assault
## limit is not reached and there is room, so a full bay keeps its doors shut until an escort is gone instead of skipping a beat. Every opening that
## is not a cue moves the due time to `period` from then. A `surge()` or a loss launch does not wait: with no room it is skipped.
@export var wait_for_room: bool = false
## True: a door cycle under way when the launcher goes inactive runs to its end, launch included, instead of closing and going back to the queue.
@export var finish_cycle: bool = false
## True: escorts leave from the part's centre through the mouth, not from the host's centre (a hangar on a flank launches sideways).
@export var outward_from_part: bool = false
## Above 0: each destroyed part among `watch_ids` also queues one launch of this many, whatever the trigger. So one bay can be PERIODIC and answer a
## loss: the launcher reads one `Bay` per part.
@export var loss_count: int = 0


## Child path nodes compiled into `assault_routes` in `_ready()`.
const ROUTE_PREFIX := "AssaultRoute"


func _ready() -> void:
	if not assault_routes.is_empty():
		return
	## Drawn in the boss scene with the path tool (never on a placeholder script in the editor: `Path2D` and the marker nodes are `@tool`).
	var compiled: Array[EnemyRoute] = []
	for child in get_children():
		if child is Path2D and String(child.name).begins_with(ROUTE_PREFIX):
			compiled.append(LayoutCompiler.route_from_path(child as Path2D))
	assault_routes = compiled


## True when this bay has drawn Assault routes.
func has_assault_routes() -> bool:
	return not assault_routes.is_empty()


## The route escort [param escort_index] of a launch flies (`index mod n`), mirrored about 0 when the mouth lies left of the host's centre. Null with
## no routes. A fresh mirrored copy per call, never a write to `assault_routes`.
func route_for(escort_index: int) -> EnemyRoute:
	if assault_routes.is_empty():
		return null
	var route := assault_routes[posmod(escort_index, assault_routes.size())]
	var host := _host()
	if host != null and mouth_position().x < host.global_position.x - 1e-3:
		return route.mirrored(0.0)
	return route


## The part this bay launches from (its parent), or null.
func part() -> EnemyModule:
	return get_parent() as EnemyModule


## Where escorts come out (global).
func mouth_position() -> Vector2:
	var mouth := get_node_or_null(^"Mouth") as Node2D
	return mouth.global_position if mouth != null else global_position


## Outward: from the host's centre (`outward_from_part`: the part's) through the mouth, normalised (the host's facing when the mouth sits on
## that centre).
func launch_direction() -> Vector2:
	var host := _host()
	var from: Node2D = part() if outward_from_part else host
	var centre := from.global_position if from != null else global_position
	var out := mouth_position() - centre
	if out.length_squared() > 1e-6:
		return out.normalized()
	return Vector2.RIGHT.rotated(host.global_rotation if host != null else global_rotation)


## The boss: the parent of the part's `Modules` node.
func _host() -> Node2D:
	var p := get_parent()
	var holder := p.get_parent() if p != null else null
	return holder.get_parent() as Node2D if holder != null else null


## Escorts per launch in the given mode (before the live cap).
func count_for(assault: bool) -> int:
	return assault_count if assault and assault_count >= 0 else count


## Seconds between two PERIODIC launches in the given mode.
func period_for(assault: bool) -> float:
	return assault_period if assault and assault_period >= 0.0 else period
