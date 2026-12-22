# t7 — Levels are scenes you edit in Godot (layout nodes + compiler)

Implements epic plan §2.8 (`docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md`). Lint (t8), timeline dock / plugin (t9) and level 1's
layout (t20a) are out of scope.

## Problem
Today an Assault level is code (`WaveBuilder` calls in a director script). The owner wants to draw levels in the Godot editor:
sections, waves with trigger times, ships on paths drawn with the path tool, stops and action markers on those paths, and level
events (laser columns, the laser wall, skill challenges, bonus drones). This task gives them the node types to build such a scene,
an editor overlay that shows timing (speed ticks, pauses, actions, alive window, a ghost of the ship at a preview time), and the
compiler that turns the scene into the `LevelSection` / `WaveResource` / `SpawnEntryResource` data `WaveManager` already runs.

## Design

### Nodes (all `@tool`, `assault/layout/`)
| Script | class_name | Base | Exports |
|---|---|---|---|
| `assault_layout.gd` | `AssaultLayout` | Node2D | `level_name: String`, `level_seed: int`, `budget: LayoutBudget`, `preview_time: float`, `preview_section: int`, `show_all_paths: bool` (the three preview exports redraw every descendant in the editor) |
| `layout_section.gd` | `LayoutSection` | Node2D | `section_name: StringName` (empty = node name), `end_condition: LevelSection.EndCondition`, `duration` 30.0, `enemies_cleared_timeout` 10.0, `background_phase: BackgroundPhase`, `transition_in_duration` 2.0 (LevelSection's own defaults) |
| `layout_wave.gd` | `LayoutWave` | Node2D | `trigger_time: float` (section-relative) |
| `layout_spawn.gd` | `LayoutSpawn` | Path2D | `enemy: PackedScene`, `delay`, `speed` 240, `face: EnemyRoute.RouteFace`, `face_angle`, `ease_legs`, `anchor: AssaultFrame.RouteSpawnAnchor`, `motion: SpawnEntryResource.LayoutMotion`, `mirror`, `train_count` 1, `train_spacing`, `formation: FormationResource`, `initial_props: Dictionary` |
| `route_stop_marker.gd` | `RouteStopMarker` | Node | `point` 1, `hold`, `speed_after` |
| `route_cue_marker.gd` | `RouteCueMarker` | Node | `time` −1, `stop` −1, `offset`, `action: StringName` (enum hint), `params: Dictionary` |
| `route_launch_path.gd` | `RouteLaunchPath` | Path2D | `speed` 240, `face`, `face_angle`, `ease_legs`; markers as its own children |
| `layout_event.gd` | `LayoutEvent` | Node2D | `trigger_time`, `kind: LayoutEvent.LayoutEventKind { LASER_COLUMNS, SKILL_CHALLENGE, BONUS_DRONE, LASER_WALL }` (nested, append-only, like `SpawnEntryResource.LayoutMotion`), `columns: PackedInt32Array`, `warn` 3.0 / `active` 4.0 (literals: `level_1_director.gd` has no `class_name`, and preloading it from a `@tool` script would load the director's whole dependency tree in the editor and cycle once t20b's director reads layouts; a test row pins them equal to the director's `COLUMN_WARN_SECONDS` / `COLUMN_ACTIVE_SECONDS`), `challenge: SkillChallengeResource`, `scene: PackedScene` (default `laser_wall.tscn`, applied when `kind` is set to LASER_WALL with no scene, and by `events()` when null) |
| `layout_budget.gd` | `LayoutBudget` | Resource | stub (`@tool`, no fields yet; t8 fills it) |
| `layout_compiler.gd` | `LayoutCompiler` | RefCounted | static `compile`, `events`, `route_from_path`, helpers |

Stops and cues are `Node` (not `Node2D`): pure data, drawn by their path. Stops compile in child order (a cue's `stop` is the index
among the path's `RouteStopMarker` children, i.e. into `route.stops`). Events are any `LayoutEvent` descendant of a section (its
`trigger_time` is section-relative wherever it sits).

### Cue enum (`RouteCueMarker._validate_property`)
For `action`: `hint = PROPERTY_HINT_ENUM`, `hint_string` = sorted keys of `RouteActions.describe_scene(get_parent().enemy)` joined by
`,`. Under a `RouteLaunchPath` (whose launched ship type is not known to the node) or with no enemy, the base `RouteActions`
generic actions (`RouteActions.new().describe()`). Never instantiates. `RouteCueMarker.action_names() -> PackedStringArray` exposes
the list for tests and for the t9 dock.

### Compiler
- `_frame_transform(node, section) -> Transform2D`: composes `Node2D.transform` from `node` up to (not including) `section`
  (works off-tree, where `get_global_transform()` errors); equals `section.global_transform.affine_inverse() * node.global_transform`
  on-tree. With no section ancestor: identity (points are the path's local points).
- `route_from_path(path, relative_to := Vector2.ZERO) -> EnemyRoute`: each curve point (in / out handles transformed by the
  basis only) → frame space − `relative_to`; `speed`, `face`, `face_angle`, `ease_legs` from the path; stops / cues from its direct
  `RouteStopMarker` / `RouteCueMarker` children (params deep-duplicated). Null path / null curve → a route with an empty curve.
- `compile(layout, issues: Array = []) -> Array[LevelSection]`: per `LayoutSection` child (child order) a `LevelSection` with the
  section's fields and `section_name` (empty → node name); per `LayoutWave` child a `WaveResource(trigger_time)`; per `LayoutSpawn`
  child of the wave a `SpawnEntryResource`:
  `ship_scene = enemy`, `spawn_delay = delay`, `route = route_from_path(spawn)`, `anchor`, `motion`,
  `spawn_name = "<section>/<wave node>/<spawn node>"`, `mirror`, `train_count`, `train_spacing`, `formation`,
  `initial_props.duplicate(true)`, `launch_routes = { child.name: route_from_path(child, its frame point 0) }` per `RouteLaunchPath`
  child, and `base_offset = (point 0 − (640, 360)) / ArenaCamera.WORLD_SCALE` (design units for old readers and OWN spawns, plan
  §2.7; exact for `VIEW_AT_SPAWN`; a spawn whose curve has no point keeps `base_offset` ZERO and is reported as `no_points`,
  never reading point 0 of an empty curve). A spawn with no `enemy` is skipped and reported as
  `{ "rule": &"no_enemy", "node_path": <path relative to the layout root>, "message": … }` in `issues` (t8's lint turns that into a LintIssue ERROR); never a crash,
  never `push_error` (GUT counts engine errors as failures). Pure data out; no node is kept or modified.
- `events(layout) -> Dictionary`: `{ section_name: [ { "time", "kind", "columns": Array[int], "warn", "active", "challenge",
  "scene", "position" } ] }`, each list stable-sorted by time. `position` = the event's frame position (LASER_WALL: world = this
  position, anchor WORLD). Shape-compatible with `Level1Director.laser_column_schedule()` (`time`, `columns`).

### Editor drawing (`_draw()` returns at once unless `Engine.is_editor_hint()`)
- `LayoutSection`: the 1280 × 720 frame (solid) at its origin and the camera pan range `Rect2(-100, -380, 1480, 1480)` (dashed),
  section name label.
- `LayoutSpawn` (draws in its own local space, converting frame points back through `_frame_transform().affine_inverse()`):
  a tick every 0.5 s of travel, stop circles + "hold 1.2 s", cue diamonds + action name, the alive window "11.0–17.4 s"
  (section time: trigger + delay … + total + train/formation extra), the mirrored copy (faint), each formation slot's route
  (faint), and the ship ghost at `preview_time` for each train member / slot / mirror alive then. Spawns not alive within
  `preview_time ± 2 s` (or outside `preview_section`) are faint unless `show_all_paths`. Ghost texture: the first `Sprite2D.texture`
  / `AnimatedSprite2D.sprite_frames` frame in the enemy scene's node table via `get_state()` (inherited base state walked).
  Ghost rotation is an editor approximation (TRAVEL: heading − PI/2 for nose-down art; FIXED: `face_angle`; PLAYER: 0).
- Formation previews and alive windows use `slot.offset × ArenaCamera.WORLD_SCALE` (the runtime translation of
  `WaveManager._expand_formation()`, plan §2.7: a formation is in design units), through one helper
  `LayoutCompiler.formation_offsets(formation) -> Array` of `[pixel offset, delay]`, so the editor and the runtime cannot drift.
- The drawing builds its `RouteTimeline` from a copy of the route with invalid stops (point outside 1 … n−2) dropped
  (`LayoutCompiler.drawable_route()`), so a misplaced marker does not flood the Output with `RouteTimeline`'s `push_error` on every
  redraw; a path with < 2 points draws only its points. The ghost texture is cached per `enemy` scene.
- Redraws: `LayoutSpawn` / `RouteLaunchPath` on `curve.changed` and from every export setter (setting `enemy` also calls
  `notify_property_list_changed()` on its cue markers so the action list refreshes); markers and waves ask their path / descendants to redraw from their
  setters; `AssaultLayout` preview setters `propagate_call(&"queue_redraw")`.
- Pure helpers used by drawing, testable headless: `LayoutSpawn.alive_window() -> Vector2` (section time, needs the parent wave),
  `LayoutSpawn.ghost_texture(scene) -> Texture2D` (static), `LayoutCompiler.frame_transform()`.

### `@tool` additions (no behaviour change)
`global/resources/formation/{formation_resource,cluster_,diagonal_,line_,v_,w_,wedge_formation}.gd`,
`assault/scenes/systems/routes/{enemy_route,route_stop,route_cue,route_timeline,route_sample}.gd`, `assault/layout/layout_budget.gd`.
(`route_timeline.gd` / `route_sample.gd` are beyond the plan's list: the editor drawing calls them; pure math, harmless.)
`route_actions.gd` stays non-`@tool` (only `.new()` and static calls, per the epic plan).

### Alternatives rejected
- Instantiating enemy scenes for the cue enum / ghost: placeholders in the editor; forbidden by the plan and t4's sweep.
- Stops / cues as positioned `Node2D`s snapping to curve points: richer UI but duplicates the curve index; t9's dock can add it.
- `LayoutEventKind` as a separate global class: a nested enum matches `SpawnEntryResource.LayoutMotion` and needs no extra file.

## Build sequence
1. `@tool` on formation + route data scripts; `layout_budget.gd` stub.
2. Node scripts (`assault/layout/*.gd`) with exports, setters, no drawing.
3. `layout_compiler.gd`: `frame_transform`, `route_from_path`, `compile`, `events`.
4. Tests + fixture `tests/helpers/fixture_layout.tscn` (two sections at x 0 and 1600, a wave, a spawn with two stops, two cues, a
   `RouteLaunchPath`, a LASER_COLUMNS and a LASER_WALL event, an empty wave) and a counting fixture enemy for the no-instantiation row: `tests/helpers/fixture_counting_enemy.{gd,tscn}`, root script
   `extends "res://tests/helpers/fixture_enemy.gd"` (so `script_for_script()` walks to `fixture_enemy_route_actions.gd`) with a
   `static var inits` incremented in `_init()`.
5. Editor drawing.
6. Gate, gate-time pair, docs (`updating-project-docs`), DECISIONS line.

## Test plan — `tests/integration/test_layout_compiler.gd`
1. Fixture scene: section count / names (incl. the empty-name → node-name fallback) / end conditions / durations / timeouts /
   `background_phase` / `transition_in_duration`; route `speed` / `face` / `face_angle` / `ease_legs`; wave trigger times; entry delays; spawn names
   `<section>/<wave>/<spawn>`; route points equal the drawn curve; stops (point, hold, speed_after) and cues (time / stop / offset /
   action / params) compile exactly; params deep-copied (editing the compiled dict leaves the marker's untouched).
2. `RouteLaunchPath` → `launch_routes[&"PortDrones"]`, point 0 == (0, 0), other points relative; its own stop marker compiled.
3. Compiled section through a hand-ticked `WaveManager` (Camera2D at 640, 360): the ship spawns at point 0 with a `RouteFollower`
   and `follower.actions().launch_route(StringName(cue.params["route"]))`, the name taken from the compiled cue's params, returns
   that route (same points).
4. Cue enum: a `RouteCueMarker` under a `LayoutSpawn` with the counting fixture enemy lists `burst, face_player, finale, light,
   long, wait` with `PROPERTY_HINT_ENUM`, and the counting fixture's `_init` count is unchanged; under a `RouteLaunchPath` and under
   a spawn with no enemy the generic three only.
5. Moved nodes: the same curve on a spawn moved by (37, −12) compiles to points + (37, −12); a section moved to x 1600 compiles to
   the same points as at 0; a rotated spawn rotates points and handles. On-tree, `frame_transform` equals
   `section.global_transform.affine_inverse() * spawn.global_transform`.
6. Mirror / train / formation / anchor / motion / initial_props pass through.
7. `events()`: LASER_COLUMNS rows have the column-schedule shape (`time`, `columns` as an Array of ints), sorted by time; a
   LASER_WALL event carries its scene (default `laser_wall.tscn`) and position.
8. `base_offset` = (point 0 − (640, 360)) / 2.
9. Source check: each of the seven formation scripts, `enemy_route.gd`, `route_stop.gd`, `route_cue.gd`, `route_timeline.gd`,
   `route_sample.gd` and **every** `.gd` under `assault/layout/` (swept, at least 10 found) starts with `@tool` (first non-comment
   line); a synthetic source without it is rejected by the same helper.
10. Boundary: an empty wave compiles to a `WaveResource` with no entries; a spawn with no `enemy` is skipped and reported in
    `issues` (rule `no_enemy`), the other spawns still compile; a spawn with an empty / null curve compiles with no engine error
    (`base_offset` ZERO, `no_points` issue) and its `alive_window()` is safe.
12. `LayoutEvent` defaults equal `level_1_director.gd`'s `COLUMN_WARN_SECONDS` / `COLUMN_ACTIVE_SECONDS` (read off the loaded
    script's constant map).
11. Helpers: `alive_window()` of the fixture spawn = trigger + delay … + total (+ train extra; + the largest slot delay with a
    formation); `formation_offsets()` = slot offsets × 2 with the slot delays; `ghost_texture(fighter.tscn)` is a
    non-null `Texture2D` (read via `get_state()`).
- `test_project_load_integrity.gd` loads, instantiates and compiles everything under `assault/layout/` and the fixture.

## Risks
- `PROPERTY_HINT_ENUM` on a `StringName` in Godot 4.6: if the inspector stores an index rather than the string, use the
  string-valued enum hint (GDScript `@export_enum` on String stores strings; the property list form does the same for String /
  StringName). Verified headless only through `get_property_list()`; the editor itself cannot be run here.
- `RouteActions` is not `@tool`: `.new()` and static calls on it from `@tool` code are expected to work (t4 follow-up); not
  verifiable without the editor — recorded as a follow-up.
- Gate time: allotment 0.8 s; rows are pure data, a few hand ticks.

## DECISIONS to log
- `LayoutEventKind` is nested: `LayoutEvent.LayoutEventKind`.
- `LayoutSpawn` exports no `rng_seed` / `squad_id` (seeds are derived from the level seed; squads are a brain concept, route ships
  have none).
- Stops / cues are plain `Node` children; a cue's `stop` indexes the path's stop markers in child order.

## Out of scope
Lint rules (t8), `LayoutBudget` fields (t8), timeline dock / plugin (t9), level 1's layout (t20a), a director reading layouts.
