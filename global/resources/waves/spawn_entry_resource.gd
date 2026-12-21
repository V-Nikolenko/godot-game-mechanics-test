## SpawnEntryResource — data for one ship (or formation) in a wave.
## WaveManager reads these when loading a LevelResource.
class_name SpawnEntryResource
extends Resource

@export var ship_scene: PackedScene
@export var base_offset: Vector2 = Vector2.ZERO
@export var spawn_delay: float = 0.0
@export var movement: MovementResource
@export var exit_mode: EnemyPathMover.ExitMode = EnemyPathMover.ExitMode.FREE_ON_SCREEN_EXIT
## Explicit lifetime for FREE_ON_DURATION exit. 0 = use movement.total_duration().
@export var exit_time: float = 0.0
@export var look_in_moving_direction: bool = true
## Fixed rotation (radians) used when look_in_moving_direction is false.
## Sprite convention: 0 = down, PI = up, PI/2 = left, -PI/2 = right.
@export var look_angle: float = 0.0
@export var formation: FormationResource        ## Optional — expands into N ships.
## Loose entries in the same wave that share a non-empty id form one squad (docs/plans/
## cmufs7ek60001nm2x6d0bt2et/3-plan.md §2.4.1). Ignored on a formation entry — a formation is
## always automatically one squad regardless of this field.
@export var squad_id: StringName = &""
## Properties to set on the spawned entity via entity.set(key, value) at spawn time.
## Replaces the on_spawned Callable pattern. Example: {"direction": 1.0}
@export var initial_props: Dictionary = {}

# ── Route spawning (Phase 15 t6, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.7) ─────────────────────────────────────
# All optional; the defaults keep today's behaviour (no `route` = the entry spawns exactly as before).

## How the ship moves: ROUTE = a `RouteFollower` flies `route` (needs `route`), OWN = its own Assault logic from `base_offset`
## (bosses and structures, lint L7's allowlist). Append-only. An entry with no `route` is OWN whatever this says.
enum LayoutMotion { ROUTE, OWN }

## A drawn path in view pixels (`EnemyRoute`); the spawn point is `AssaultFrame.origin(anchor)` + point 0, `base_offset` is ignored.
@export var route: EnemyRoute
@export var anchor: AssaultFrame.RouteSpawnAnchor = AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN
@export var motion: LayoutMotion = LayoutMotion.ROUTE
## Unique within the section (the compiler writes it); `WaveManager.live_spawn()` and cues find the spawn by it.
@export var spawn_name: StringName = &""
## Also spawn a mirrored copy (`route.mirrored()`), named `<name>_m`.
@export var mirror: bool = false
## N ships on the same route, `train_spacing` seconds apart (1 = no train).
@export var train_count: int = 1
@export var train_spacing: float = 0.0
## 0 = derived from the level seed (`WaveManager.spawn_seed()`); otherwise each copy gets `WaveManager.member_seed(rng_seed, slot)`.
@export var rng_seed: int = 0
## Routes a launcher action sends its launched ships on (StringName -> `EnemyRoute`, points relative to the launch point).
@export var launch_routes: Dictionary = {}


## True when the entry spawns a `RouteFollower`.
func is_route_entry() -> bool:
	return route != null and motion == LayoutMotion.ROUTE
