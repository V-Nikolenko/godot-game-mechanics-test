# Context — t20b: level 1 plays from the drawn layout; its old AI gates retired

Epic plan: `docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md` §2.21.2 / §2.21.3 (the design; not re-derived here). Prerequisite t20a
(`docs/plans/cmxw5vw4t003zpk2xbly13hr3/`) wrote `level_1_layout.tscn` next to the untouched director.

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/levels/edelia/1/level_1_director.gd` | `Level1Director`: `_build_sections()` (5 WaveBuilder section bodies, ~750 lines), static `laser_column_schedule()`, `_build_schedules()` (bonus drones, skill challenges, column callables), `_physics_process` drains per-section events (`x <= 1e-6`, skips a paused tree), `_spawn_bonus_drone*`, `_spawn_laser_columns(columns, warn, active)` | Switches to the layout; section bodies deleted |
| `assault/scenes/levels/edelia/1/level_1.tscn` | Level root: camera, containers, `WaveManager`, `LevelDirector`, `LevelDirectorConfig` (the Level1Director), `LaserWallWave` (instance of `laser_wall.tscn` at (0, −380), rays auto-start in `_ready`) | `LaserWallWave` node removed (sanctioned) |
| `assault/scenes/levels/edelia/1/level_1_layout.tscn` | The layout (t20a): 5 sections, 302 entries, `LayoutEvent`s: 12 `LASER_COLUMNS`, 4 `BONUS_DRONE` (position = view (640,360) + the old camera offset), 2 `SKILL_CHALLENGE` (`challenge` resource), 1 `LASER_WALL` (deep_space 0.0 s, (0, −380)) | The director's only source after t20b |
| `assault/layout/layout_compiler.gd` | `compile(layout, issues)` → `Array[LevelSection]`; `events(layout)` → `{section: [{time, kind, columns, warn, active, challenge, scene, position}]}` sorted by time | What the director calls |
| `assault/layout/layout_lint.gd` | `check()`; `_copies(wave, where, entry, classes)` gives per copy `start`, `life` (route + worst exit overrun over the pan box), `tail` | The camera-pan clear rows read lint lifetimes from it |
| `assault/scenes/hazards/laser_ray/laser_ray.gd` | `start()` stamps `_started_frame = Engine.get_physics_frames()`; `auto_start` true starts in `_ready` | New row: wall rays start within one tick of deep_space's first tick |
| `assault/scenes/systems/routes/route_follower.gd` | End rule: `route_finished`, `_free_actor()` (turns its physics off, `queue_free`s the actor) | "every ship left through the end rule" |
| `assault/scenes/systems/arena_camera.gd` | Follows group `player` with a deadzone (40, 30), clamps pan to ±100 / ±380, lerp 12/s | Parking the stub at top / bottom |
| `assault/scenes/systems/level_director/level_director.gd` | ENEMIES_CLEARED wait counts container children (ships **and** in-flight enemy rounds, which live in the container since t24) + `pending_count()` | What "empty before the timeout" means |

## Tests that read the director (blast radius)

| Test | Reads | After the switch |
|---|---|---|
| `test_level1_fighter_spawns.gd`, `_drone_spawns.gd`, `_specialist_spawns.gd`, `_heavy_spawns.gd` | WaveBuilder content pins, AI-lifetime density | **Deleted** (§2.21.2 step 2) |
| `test_engagement_deadline.gd` (47 rows) | Builder content + AI budgets | **Deleted**, row-by-row map (§2.21.2 step 3) |
| `test_level1_laser_columns.gd` | `_build_schedules()` bound args (`assert(bound.size() == 1)`), `laser_column_schedule()`, `_spawn_laser_columns([..], 0, 0)`, wall scene rows | Schedule rows edited to the layout's bind shape; new wall-start row |
| `test_level1_layout_conversion.gd` | `_build_sections()`, `laser_column_schedule()`, `_build_schedules()` times, wall node in `level_1.tscn` | Written to hold after t20b; unedited |
| `test_level_1_sequence.gd`, `test_station_assault_section.gd`, `test_level1_fortress_section.gd` (via `level1_slice_replay.section()`), `test_boss_escort_routes.gd` (same), `test_heavy_gunship.gd::cloud_descent_window` (`section()` / `placed()`) | `_build_sections()` result only | Unedited expected (read the compiled sections) |
| `test_spawn_camera_pan.gd`, `test_rail_baselines.gd` | `_spawn_bonus_drone_left_to_right/right_to_left` | Kept methods |
| `test_layout_compiler.gd` | `COLUMN_WARN_SECONDS` / `COLUMN_ACTIVE_SECONDS` constants | Kept |
| `test_level_clock.gd` | Level1Director physics schedule + pause skip on a `set_script` node | Must stay green |
| `test_layout_lint.gd::test_level_1_budget_is_the_legacy_peaks_times_the_approved_multipliers` | Text of the deleted pin files | Already skips a missing source file |

## Helpers

| Helper | Users after the deletions |
|---|---|
| `level1_slice_replay.gd` | `section()` / `placed()` only (fortress section, boss escort routes, heavy gunship). `run()`, the lit-laser machinery and `wall_placement()` (reads the removed `LaserWallWave`) have no caller left |
| `level1_carrier_timeline.gd`, `level1_drone_concurrency.gd`, `level1_column_replay.gd` + `_worker.gd`, `scripts/measure-level1-columns.sh` | None → deleted |
| `specialist_exit_probe.gd`, `ph8/ph9/ph10_exit_keys.gd` | `test_hacker_frigate.gd`, `test_heavy_gunship.gd`, `test_laser_tender.gd` (brain-level Assault rows) → stay |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `LayoutCompiler.compile()` / `events()` | Sections and events, pure, off-tree |
| `LayoutLint._copies()` | Per-copy lint lifetime (`start`, `life`, `tail`) for the clear rows |
| `tests/helpers/enemy_ai_harness.gd` `assault()` | Real `ArenaCamera` + group-`player` stub |
| `tests/helpers/player_stub.gd` | (check) a player stand-in |
| `test_level_clock.gd` | Patterns for a physics-ticked director on a `set_script` node and scaled clocks |

## Conventions that constrain this

Physics-tick clock (`x <= 1e-6`), no timers; tests per `tests/README.md` (LevelDirector coroutine leaks: let `_wait_tick` finish before freeing;
`check-test-leaks.sh`); GUT ≤ 240 s, this task net ≤ −3.0 s vs before (B1 = 198.33 s); signals with arity; verbose-only logs; no hand-typed UIDs.
