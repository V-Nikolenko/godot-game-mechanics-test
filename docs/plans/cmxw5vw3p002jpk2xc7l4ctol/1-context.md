# Context — t7: layout scenes and the compiler (Phase 15)

The approved design is the epic plan `docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md` §2.8 (layout scenes, compiler, editor
drawing) on top of §2.3 (route data), §2.5 (cues / `RouteActions`), §2.7 (route spawning). This task builds that section; it does
not redesign it.

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/systems/routes/enemy_route.gd` | `EnemyRoute` (curve, speed, stops, cues, face, face_angle, ease_legs, mirrored/translated) | the compiler's output per path; gains `@tool` |
| `assault/scenes/systems/routes/route_stop.gd`, `route_cue.gd` | stop / cue data | built from marker nodes; gain `@tool` |
| `assault/scenes/systems/routes/route_timeline.gd`, `route_sample.gd` | timeline math (`total_time`, `sample`, `cue_time`) | the editor drawing samples it (ticks, ghost, alive window) |
| `assault/scenes/systems/routes/route_actions.gd` | `RouteActions.describe_scene()` (editor-safe, `get_state()` only), `launch_route()` | cue enum; the launch-route acceptance row |
| `assault/scenes/systems/routes/route_follower.gd` | `launch_routes`, `actions()` | spawned ship carries compiled launch routes |
| `assault/scenes/systems/routes/assault_frame.gd` | `RouteSpawnAnchor`, `VIEW_SIZE` | LayoutSpawn `anchor` export; frame size for drawing |
| `global/resources/waves/spawn_entry_resource.gd` | entry incl. t6 route fields, `LayoutMotion` | compiler output |
| `global/resources/waves/wave_resource.gd` | `trigger_time`, `entries` | compiler output |
| `global/resources/levels/level_section.gd` | `LevelSection` + `EndCondition`, `background_phase: BackgroundPhase` | compiler output; LayoutSection mirrors its fields |
| `global/resources/formation/*.gd` | `FormationResource.compute_slots()` + six subclasses | gain `@tool` (editor calls `compute_slots()` for drawing / lint) |
| `assault/scenes/systems/wave_manager/wave_manager.gd` | `load_section()`, `advance()`, route entries, `spawn_position()` (design offset × 2 from view centre) | the compiled sections must spawn route ships through it |
| `assault/scenes/levels/edelia/1/level_1_director.gd` | `laser_column_schedule()` shape, `COLUMN_WARN_SECONDS` 3.0 / `COLUMN_ACTIVE_SECONDS` 4.0 | `events()` output shape and LayoutEvent defaults |
| `assault/scenes/hazards/laser_ray/laser_wall.tscn` | the opening laser wall | LASER_WALL default scene |
| `tests/integration/test_project_load_integrity.gd` | loads/instantiates/compiles every file outside `addons/` | covers `assault/layout/` automatically |
| `tests/integration/test_route_cues.gd` | t4's source sweep: no `.instantiate(` in `assault/layout/**` except on an AssaultLayout | constrains the new code |
| `tests/helpers/fixture_enemy.tscn` + `fixture_enemy_route_actions.gd` | fixture enemy with actions `burst`/`finale`/`long` + generic | cue-enum row |
| `tests/integration/test_route_spawning.gd` | hand-ticked WaveManager harness (plain Camera2D at 640,360, dt 1/64) | pattern for the WaveManager row |
| `tests/integration/test_entity_sprite_transparency.gd` | reads sprites through `PackedScene.get_state()` | method for the ghost texture |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `RouteActions.describe_scene(scene)` | the action dictionary with no enemy instantiated |
| `RouteTimeline.new(route)` | total time, samples, stop/cue times for drawing and alive windows |
| `EnemyRoute.mirrored()` / `translated()` | mirror and formation previews |
| `FormationResource.compute_slots()` | formation slot offsets (design units) and delays |
| `WaveManager` route spawning (t6) | runs compiled `SpawnEntryResource`s unchanged |

## Conventions that constrain this
- Route points are view pixels of a 1280 × 720 frame; no `WORLD_SCALE` in new code except the one legacy `base_offset` the plan
  asks the compiler to fill (design units, `(p0 − (640,360)) / 2`, for any old reader / OWN spawns).
- Editor-safe: never instantiate an enemy scene; read scenes via `get_state()`; resources the editor calls methods on are `@tool`.
- `@tool` scripts guard drawing with `Engine.is_editor_hint()` and must load headless.
- Never hand-type a `uid://`; new `.tscn` files are written UID-less.
- `Node2D.get_global_transform()` errors off-tree, so the compiler composes local transforms up to the section itself.
- Enums append-only; signals declared with arity; verbose-only logging.
