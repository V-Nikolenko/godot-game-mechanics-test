# Context — t8 Layout lint (Phase 15, epic cmug256uq0059m52wv34kmb52)

The design is the epic plan's §2.9 (`docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md`, lines 516-566), approved by the owner.
This file records what the code offers it; `3-plan.md` beside it is the task-level build plan.

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/layout/assault_layout.gd` | `AssaultLayout` root, `budget: LayoutBudget` slot, `sections()` | the lint's input; a null budget means defaults |
| `assault/layout/layout_section.gd` | `LayoutSection`: `resolved_name()`, `end_condition`, `duration`, `enemies_cleared_timeout`, `waves()`, `PAN` (100, 380) | sections, the pan box |
| `assault/layout/layout_wave.gd` | `trigger_time`, `spawns()` | trigger / last trigger |
| `assault/layout/layout_spawn.gd` | `LayoutSpawn`: enemy, delay, anchor, motion, mirror, train, formation, initial_props, `launch_paths()`; `_copies()` (editor only) | the copies to lint; node paths for issues |
| `assault/layout/layout_event.gd` | `LayoutEvent.LayoutEventKind`, `columns`, `warn`, `active`, `wall_scene()` | L9 lasers, L13 event scenes |
| `assault/layout/layout_compiler.gd` | `compile()`, `events()`, `route_from_path()`, `formation_offsets()`, `drawable_route()`, private `_compile_spawn()` reporting `no_enemy` / `no_points` issues | the lint runs on its compiled data; `drawable_route()` avoids `RouteTimeline`'s `push_error` on a bad stop |
| `assault/layout/layout_budget.gd` | t7 stub, `@tool` | t8 fills it |
| `assault/scenes/systems/routes/route_timeline.gd` | `total_time()`, `sample()`, `exit_speed()`, `time_at_stop()`, `cue_time()` | every timing rule |
| `assault/scenes/systems/routes/route_actions.gd` | `describe_scene(scene)` (never instantiates), `entry()` keys `duration/needs_stop/fires/ends_route/ordnance_tail/params` | L4-L6, L8 tails |
| `assault/scenes/systems/routes/route_follower.gd` | end rule: hull = first root `CollisionShape2D`'s `shape.get_rect()` × scale, rotation ignored; overrun at `max(exit speed, min_exit_speed 120)` until hull leaves the view or centre leaves the projectile rect | the lint's hull and overrun mirror it |
| `assault/scenes/systems/routes/assault_frame.gd` | `RouteSpawnAnchor`, `VIEW_SIZE`; origin VIEW_AT_SPAWN = pan, WORLD_X_VIEW_Y = (0, pan.y), WORLD = 0 (camera at rest centred on (640, 360)) | the pan-box evaluation |
| `assault/scenes/systems/arena_camera.gd` | `H_LIMIT` 100, `V_LIMIT` 380, `_PROJECTILE_MARGIN` 64 (projectile rect x −164…1444, y −444…1164) | constants the lint must agree with |
| `assault/scenes/systems/wave_manager/wave_manager.gd` | `_expand_formation()` (slot offset × 2, slot delay), `_expand_copies()` (names `<name>`, `_t<k>`, `_m`) | the copies and names L8/L10/L11 count |
| `assault/scenes/hazards/laser_ray/laser_ray.gd` | `static lethal_window(warn, active)`, `_BEAM_WIDTH` 56, vertical beam `segment_count × 128` px down from the ray's position | L9 |
| `assault/scenes/hazards/laser_ray/laser_wall.tscn` | 12 instanced rays, x 28…644, warn 3.0, default active | L9 LASER_WALL rays via `get_state()` |
| `assault/scenes/levels/edelia/1/level_1_director.gd` | columns at world (x, −380), vertical | L9 columns are world x |
| `global/resources/waves/spawn_entry_resource.gd` | `LayoutMotion { ROUTE, OWN }` | L7, L8 (b) |
| `assault/scenes/hazards/minefield/minefield.gd`, `.../mines/enemy_mine.gd`, `emp_mine.tscn`, `hazards/emp_zone/`, `enemies/sector_jammer/` | `w_emp`, `pattern` AUTHORED children, `Variant.EMP` | L13 |
| `tests/integration/test_level1_{fighter,specialist,heavy,drone}_spawns.gd` | frozen legacy peaks | `level_1_budget.tres` |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `LayoutCompiler._compile_spawn()` (made public as `compile_spawn()`) | per-spawn `SpawnEntryResource` with node identity kept, so every issue carries its node path |
| `LayoutCompiler.formation_offsets()` / `drawable_route()` / `events()` | copies, timing-safe routes, the event list |
| `RouteActions.describe_scene()` / `script_for_scene()` pattern of reading `get_state()` and walking base states | action tables; the same walk for the hull shape and root script |
| `LayoutSpawn.ghost_texture()` | precedent for `get_state()` reads with a static cache |
| `RouteTimeline` | all sampling, `exit_speed()` |
| `LaserRay.lethal_window()` / `scene_lengths()` | L9 windows without instantiating |
| `EnemyRoute.translated()` / `mirrored()` | formation and mirror copies |

## Frozen legacy peaks (sources for `level_1_budget.tres`)

| Class | Source | deep_space | planet_approach | cloud_descent | × |
|---|---|---|---|---|---|
| fighters | `test_level1_fighter_spawns.gd::_LEGACY_PEAK_FIGHTERS` | 10 | 10 | 8 | 2.0 |
| specialists | `test_level1_specialist_spawns.gd::_LEGACY_PEAK_SPECIALISTS` | 5 | 3 | 4 | 2.5 |
| drones | `test_level1_drone_spawns.gd::_EXPECTED_LEGACY_PEAKS` (asserted equal to `level1_drone_concurrency.gd`'s computed legacy peak there) | 14 | 6 | 5 | 2.5 |
| heavies | `test_level1_heavy_spawns.gd::_LEGACY_PEAK_HEAVIES` (gunships) + `EXPECTED_PH10_CARRIER` (one carrier, planet_approach) | 1 | 1 | 3 | 1.0 |

## Conventions that constrain this

- Never instantiate an enemy scene from layout code (`get_state()` only; the t4 source sweep over `assault/layout/**/*.gd` enforces it).
- Every script under `assault/layout/` starts with `@tool` (t7's source check) and loads headless.
- Flat `.tres`; never hand-type a `uid://`.
- Route points are view pixels; no `WORLD_SCALE` except the formation slot × 2 that `WaveManager` applies.
- Output of the gate < 1 MiB; this file's prints ≤ 200 lines.
