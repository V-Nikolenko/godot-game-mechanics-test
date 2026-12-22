# Context — t20a: level 1 drawn as a strict layout beside the old level

Epic plan: `docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md` §2.21.1 (with §2.8 layout scenes / compiler, §2.9 lint, §2.11 rails,
§2.17 twin / tender, §2.18 carrier, §2.20 templates, §4.1 gate time). Prerequisites: t8 (lint, `level_1_budget.tres`), t10 (rails
as routes), t19 (templates, `LayoutTimelineModel.place()`).

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/levels/edelia/1/level_1_director.gd` | `_build_sections()` (5 sections: deep_space, asteroid_belt, station_assault, planet_approach, cloud_descent; ~300 `SpawnEntryResource`s through `WaveBuilder`), static `laser_column_schedule()`, `_build_schedules()` (bonus drones, skill challenges, columns as bound callables), `_trigger_skill_challenge_*()` build the `SkillChallengeResource`s | The converter's only input. **Not changed in t20a.** No `class_name`: loaded by path. `_build_sections()` / `_build_schedules()` are pure and work on an off-tree instance |
| `assault/scenes/levels/edelia/1/level_1.tscn` | the level scene; `LaserWallWave` instance at `position = Vector2(0, -380)` (line 46) | Source of the LASER_WALL event's position. **Not changed in t20a** |
| `assault/scenes/levels/edelia/1/level_1_budget.tres` | t8's `LayoutBudget` (L10 ceilings 20/20/16 fighters, 35/15/12.5 drones, 12.5/7.5/10 specialists, 1/1/3 heavies) | The layout's `budget` |
| `assault/layout/*.gd` | `AssaultLayout` → `LayoutSection` → `LayoutWave` → `LayoutSpawn` (`LayoutPath extends Path2D`) + `RouteStopMarker` / `RouteCueMarker` / `RouteLaunchPath`; `LayoutEvent` (`LayoutEventKind { LASER_COLUMNS, SKILL_CHALLENGE, BONUS_DRONE, LASER_WALL }`) | What the converter builds |
| `assault/layout/layout_compiler.gd` | `compile()`, `compile_spawn()`, `events()` (rows `{time, kind, columns, warn, active, challenge, scene, position}`), `copies()` | The equivalence test compiles the layout with it |
| `assault/layout/layout_lint.gd` | `check()` L1–L13; `separation()`, `spawn_views()`, `hull_rect()`; L9 sweeps every copy × every laser strip at 1/60 s | Acceptance: zero errors. L9 is ~0.7 s of a ~1.05 s lint of level 1 (spike) — the gate-time pressure |
| `assault/layout/layout_timeline_model.gd` | static `place(template, p)` (§2.20 rule), `edge_of(p)`, `add_spawn(wave, template, enemy, at)` (builds a `LayoutSpawn` + markers, names it after the scene), static `attach()` / `_free_name()` | The converter places every templated spawn through `add_spawn()`, the dock's own path |
| `assault/layout/templates/*.tres` | 23 `EnemyRoute` templates (`entry_edge`, `slide_range`, stops, cues) | The family table maps each level-1 scene and edge to one |
| `assault/scenes/systems/wave_builder.gd` | `straight_route()` (t10's exact two-point rail routes), scene path constants | Ally / asteroid entries already carry routes: copied verbatim |
| `global/resources/waves/spawn_entry_resource.gd` | entry fields (`base_offset`, `spawn_delay`, `formation`, `squad_id`, `initial_props`, `route`, …) | The frozen table's source fields |
| `assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.tscn` + `twin_laser_drone_config.tres` (`rig_length` 420) | the old pair spawn: two drones at midpoint ∓ 210 px along x | §2.17: compiled into two named `twin_laser_drone.tscn` spawns |
| `…/twin_laser_drone_route_actions.gd`, `…/laser_tender_route_actions.gd`, `…/support_ship_route_actions.gd` | `beam_on(partner)` / `beam_off`, `launch_pair(route_a, route_b, beam_on, beam_off)`, `ward(target, seconds)` | The cues the cue-less templates leave to the spawn (DECISIONS t19) |
| `tests/integration/test_layout_lint.gd` | `test_every_layout_lints_with_zero_errors` sweeps every `*_layout.tscn` under `res://assault` | Picks up `level_1_layout.tscn` automatically: the zero-error gate. Not edited |
| `tests/integration/test_project_load_integrity.gd` | loads / instantiates / compiles every `.tscn` / `.tres` / `.gd` outside `addons/` | The new scene must load with no engine error; the converter (`tools/`) must be gone before the gate's final run |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `LayoutTimelineModel.add_spawn()` / `place()` / `edge_of()` / `attach()` | template placement, spawn + marker building, ownership for `PackedScene.pack()` |
| `LayoutLint.check()` / `errors()` / `format()` / `separation()` / `spawn_views()` / `hull_rect()` | the lint run and the L2 push computation (same numbers the lint uses) |
| `LayoutCompiler.compile()` / `compile_spawn()` / `events()` / `copies()` | equivalence test input, per-copy point 0 for L2 |
| `EnemyRoute.translated()` / `with_point()` / `mirrored()` | the twin pair's two bodies and hand-fix slides |
| `tests/helpers/fixture_lint_clean_layout.tscn` | shape of a UID-less layout scene file |

## Spike (feasibility, before planning; script at `/tmp/t20a/convert_level1_layout.gd`, not in the repo)
A throw-away converter built the whole layout off-tree with the rule below and linted it:
- **11 lint errors on 8 spawns**, **1 L2 push** (the Laser Tender, (40, −40) → (40, −56), exactly the plan's expectation; the Carrier
  needs none), **380 L9 warnings**, 39 L12 warnings. Fallbacks to a TOP template (or the tender's only LEFT one): 30 entries
  (bottom drones / rams / snipers, side snipers, the tender).
- Errors: L6 on three side-entering 5-ship diagonals (deep_space 8.0 / 14.0, planet_approach 80.0: the side-pass body clamped to its
  slide range fires at view y 90, the formation's ±140 px slot spread puts the outer slots above the frame), L6 on planet_approach
  80.4 s's 3-ship diagonal (outer slot at x 20), L6 on the twin pair's drone A (x −70), L10 planet_approach specialists 8 > 7.5 at
  92.0 s (the 75.5 s sniper pair's 17.9 s life overlaps the 92.0 s pair), L8 on cloud_descent 76.0 s drones 4 and 5 (gone at 86.12 /
  86.32 s vs the 86.0 s deadline).
- Lint of level 1: 1.05–1.35 s per `check()`; with the events removed (no L9) 0.32 s.

## Conventions that constrain this
- View pixels, p = (640 + 2x, 360 + 2y) for `.at(x, y)` (design units × `ArenaCamera.WORLD_SCALE`, the one conversion, done once).
- Never hand-type a `uid://`: the saved scene is stripped of every `uid="…"` (like `fixture_lint_clean_layout.tscn`).
- The director, `level_1.tscn` and every existing test stay untouched (§2.21.1 last line); the converter is deleted at the end.
- DECISIONS t7: `LayoutSpawn` exports no `squad_id` / `rng_seed` (route ships have no squad).
- DECISIONS t9: waves are compiled in child order; level 1's deep_space wave list is out of trigger order (3.5 s before 2.0 / 3.0 s),
  `WaveManager` fires in list order — the converter keeps the list order with the authored trigger times, so runtime is unchanged.
- Gate time: t20a allotment 0.6 s (× 1.5 = 0.9 s). Rule 4: a bit-identical production speed-up proven by a differential run is legal.
