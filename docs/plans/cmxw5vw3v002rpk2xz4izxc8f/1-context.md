# Context — t9: the editor timeline dock and `LayoutTimelineModel`

Epic plan: `docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md` §2.10 (this task), §2.8 (layout scenes), §2.9 (lint), §2.20 (templates).

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/layout/assault_layout.gd` | `@tool` root; `sections()`, `preview_time`, `preview_section`, `show_all_paths` (setters redraw) | the dock's slider / section picker write `preview_time` / `preview_section` |
| `assault/layout/layout_section.gd` | `@tool`; `resolved_name()`, `waves()` (child order), `end_condition`, `duration`, `PAN` | `length()` |
| `assault/layout/layout_wave.gd` | `@tool`; `trigger_time`, `spawns()` | `waves()` sorted, `add_wave()` |
| `assault/layout/layout_path.gd` / `layout_spawn.gd` | `@tool` `Path2D`s; `speed`, `face`, `face_angle`, `ease_legs`, `stop_markers()`, `cue_markers()`, `launch_paths()`, `alive_window()`; spawn `enemy`, `delay`, `anchor`, `motion`, `mirror`, `train_*`, `formation`, `initial_props`; editor ghost drawing | `add_spawn()`, `mirror()`, `alive_at()` |
| `assault/layout/route_stop_marker.gd` / `route_cue_marker.gd` | `@tool` marker nodes; `to_stop()` / `to_cue()`; the cue's `action` enum from `RouteActions.describe_scene()` (`action_names()`) | `add_stop()`, `add_cue()` |
| `assault/layout/layout_compiler.gd` | `@tool`, static: `route_from_path()`, `frame_transform()`, `section_of()`, `formation_offsets()`, `drawable_route()`, `compile_spawn()` | the model compiles every spawn through it (one rule for frames, copies) |
| `assault/layout/layout_lint.gd` / `lint_issue.gd` | `@tool`, static `check(layout) -> Array[LintIssue]`; `LintIssue.node_path` relative to the layout root, `_to_string()` one line | the dock's lint list; "model edits lint clean" rows |
| `assault/scenes/systems/routes/enemy_route.gd` | `@tool`; `entry_edge` (`RouteEdge`), `slide_range`, `mirrored()`, `translated()`, `with_point()` | templates; §2.20 placement |
| `assault/scenes/systems/routes/route_timeline.gd` | `@tool` pure math; `sample(t)`, `total_time()`, `cue_time()`, `time_at_stop()`, `time_at_point()` | `alive_at()` (positions, headings) |
| `assault/scenes/systems/routes/route_follower.gd` | runtime: position = origin + `sample(t).position`; rotation by `_face()` (`heading - sprite_forward`, FIXED `PI/2 + face_angle - forward`) | `alive_at()` must match it; the GUT row runs a real follower |
| `assault/scenes/systems/routes/route_actions.gd` | static `script_for_scene()` / `describe_scene()` (never instantiates the enemy scene) | the only source of a ship's actions in the model / dock |
| `global/enemy_ai/enemy_mover.gd:365` | `sprite_forward_angle_of(node)` (`DEFAULT_SPRITE_FORWARD_ANGLE`) | the model reads the scene's `sprite_forward_angle` through `get_state()` / the root script default instead |
| `tests/helpers/fixture_enemy.tscn` + `fixture_enemy_route_actions.gd` | fixture enemy with `burst` / `finale` / `long` actions | fixture template's cue |
| `assault/scenes/enemies/fighter/fighter.tscn` + `fighter_route_actions.gd` | real enemy with `aimed_burst` / `forward_burst` | the editor smoke fixture layout |
| `tests/integration/test_layout_lint.gd`, `test_layout_compiler.gd` | layout-building helpers (`_layout`, `_section`, `_wave`, `_spawn`, `_cue`, `_stop`) | style for the new test file |
| `project.godot` `[editor_plugins]` | only GUT enabled today | the new plugin is added there |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `LayoutCompiler.compile_spawn()` + `formation_offsets()` + `drawable_route()` | the copies (slot / train / mirror) exactly as `WaveManager` / `LayoutLint._copies()` expand them |
| `LayoutSpawn.alive_window()` | a spawn's section-time window (used by `length()`) |
| `RouteTimeline` | every position / heading the model reports |
| `LayoutLint.check()` / `LintIssue` | the dock's lint list, and the model rows' "lints clean" assertions |
| `RouteCueMarker.action_names()` | the cue dropdown (already editor-safe) |
| `EnemyRoute.mirrored()` / `with_point()` / `translated()` | `mirror()` and the template placement rule |

## Conventions that constrain this

- View pixels in a section frame (0, 0 = top-left of the 1280 × 720 frame); no `WORLD_SCALE` in new code (formation offsets go
  through `LayoutCompiler.formation_offsets()`, which owns that one multiply).
- Editor-safe: never instantiate an enemy scene from the model / dock; `@tool` on every script the editor calls a method on.
- `EditorPlugin` classes do not exist in GUT: plugin scripts live under `addons/` (outside `test_project_load_integrity.gd`'s
  sweep), have no `class_name` and hold no logic.
- The gate's `--import` step runs the editor headless (plugins initialise), so the plugin must load there with no error.
- Never hand-type a `uid://`.
- Tests: hand-ticked follower rows at `DT = 1/64`; "every X" rows also assert a count.
