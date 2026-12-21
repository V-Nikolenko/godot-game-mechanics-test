VERDICT: CHANGES_REQUESTED

# Review round 1 — t7 plan (layout scenes and the compiler)

The plan follows epic §2.8 closely: every node and export in the §2.8 table is there, the `RouteLaunchPath` → `launch_routes` →
`RouteActions.launch_route()` chain matches the code, the cue enum goes through `RouteActions.describe_scene()` (which only reads
`get_state()`), and the off-tree transform composition is correct for Godot 4.6. It reuses `EnemyRoute.mirrored()` / `translated()`,
`RouteTimeline` and `FormationResource.compute_slots()`. Most claims hold up against the code. One export, though, cannot compile as
written. The compiler also has an unguarded engine-error path that breaks the plan's own "never `push_error`" promise. And the `@tool`
regression check leaves out the scripts the feature depends on most. Those three (F1 to F3) need fixing before implementation. F4 and
F5 are smaller design corrections. N1 to N7 are nits.

## Required changes

**F1. `LayoutEvent.warn` / `active` "read from `Level1Director.COLUMN_*_SECONDS`" does not compile, and the obvious fix is worse.**
Checked `assault/scenes/levels/edelia/1/level_1_director.gd:60` (`extends Node`). The file has no `class_name`; the only `class_name`
hit is the comment at :282. So `Level1Director.COLUMN_WARN_SECONDS` is an undeclared identifier (plan line 25). Tests reach it by
`preload(".../level_1_director.gd")` (`tests/integration/test_level1_laser_columns.gd:9`). Doing the same from the `@tool`
`layout_event.gd` would make the editor load the director script and all of its preloads whenever a layout is open: `level_debrief.tscn`,
`laser_ray.tscn`, `hud.tscn`, `bonus_drone.tscn`, the phase `.tres` files and the debrief dialog (:64–65, :89, :209, :325…, :1098). It
would also point the dependency the wrong way. In t20b the director reads layouts, so that becomes a preload cycle
(director → layout scene → `layout_event.gd` → director). **Fix:** write `warn = 3.0` / `active = 4.0` as literals in `layout_event.gd`,
and add a test row that preloads the director script and asserts the two `LayoutEvent` defaults equal `COLUMN_WARN_SECONDS` /
`COLUMN_ACTIVE_SECONDS`. The coupling stays checked, with no runtime dependency.

**F2. A spawn with no curve, or an empty one, produces an engine error in `compile()`.** Plan line 45 says a null path or curve gives "a
route with an empty curve". Line 52 then computes `base_offset = (point 0 − (640, 360)) / WORLD_SCALE`. On an empty `Curve2D`,
`get_point_position(0)` fails its index check and logs an engine error, which GUT counts as a failure. That breaks the plan's own rule
(line 55: "never a crash, never `push_error`"). This case is not hypothetical: a `Path2D` freshly added in the editor has `curve == null`
until the path tool creates one, and t9's dock compiles live scenes. `WaveManager` already tolerates the result
(`wave_manager.gd:385–389` falls back to the offset spawn when `point_count == 0`), so the hole is only in the compiler. **Fix:**
- Leave `base_offset` at ZERO when the curve has no points. Optionally report `{ rule: &"no_route" }` in `issues`; t8's L1 owns the real
  error.
- Have `_draw()` and `alive_window()` return early in the same case.
- Add a boundary row to test 10: a spawn with a null curve and one with an empty `Curve2D` both compile with no engine error, the other
  spawns still compile, and `base_offset == Vector2.ZERO`.

**F3. The `@tool` source check (test 9, plan lines 112–113) leaves out the scripts the feature depends on most.** It covers the formation
scripts, `enemy_route.gd`, `route_stop.gd`, `route_cue.gd` and `layout_budget.gd`. It does not cover the node scripts in `assault/layout/`
(`assault_layout.gd`, `layout_spawn.gd`, `route_cue_marker.gd`, …), whose `_draw()` and `_validate_property()` only run in the editor
when the script is `@tool`. Nor does it cover `route_timeline.gd` / `route_sample.gd`, which the plan adds `@tool` to (line 77). If
`@tool` is dropped from `layout_spawn.gd` or `route_cue_marker.gd`, the editor drawing and the cue enum fail without any warning in the
editor, and every row stays green:
- `test_project_load_integrity.gd` only checks `can_instantiate()` (:185, :202), which is true without `@tool` at runtime.
- `_validate_property` and the static helpers run headless anyway.

**Fix:** extend the sweep to every `.gd` under `assault/layout/` (as a directory walk, with an "at least 9 files found" vacuity floor,
per *For every task* → "a row asserting every X also asserts X happened at least N times") plus the two timeline scripts. Keep the
synthetic-rejection case.

**F4. The formation-slot drawing must use the runtime's ×2, and should not re-implement the expansion.** Plan line 66 draws "each
formation slot's route (faint)". At runtime, `WaveManager._expand_formation()` moves a slot's route by
`slot.offset * ArenaCamera.WORLD_SCALE` (`wave_manager.gd:239–243`), because slot offsets are design units. The context's convention line
("no `WORLD_SCALE` in new code except `base_offset`", `1-context.md`) would lead an implementer to draw slots at half their real spacing,
and the `alive_window()` / ghost positions would disagree with the game in the same way. **Fix:** say explicitly that drawing and
`alive_window()` translate slots by `slot.offset * ArenaCamera.WORLD_SCALE` and add `slot.delay`, exactly as `_expand_formation()` and
`_expand_copies()` (:250–280) do. Better, factor the slot translation into one static helper both sides call. Also add an
`alive_window()` row with a formation, since test 11 covers only the train extra.

**F5. The editor drawing must not hand invalid stops to `RouteTimeline`.** `RouteTimeline._build_segments()` calls `push_error` for a
stop outside 1 … n−2 (`assault/scenes/systems/routes/route_timeline.gd:179`). The drawing builds a timeline on every redraw (preview
scrub, curve edit, marker edit), so a stop marker left on point 1 of a two-point curve, which is easy to do while drawing, floods the
editor Output with errors. `alive_window()` hits the same path if t8 or t9 call it on bad data. **Fix:** drop out-of-range stop markers
(or skip the timeline-based overlays) before building the timeline for drawing and `alive_window()`. L1 reports them. The compiler
itself should still pass stops through unchanged, so the lint sees them.

## Nits (fix while implementing; no re-review needed)

- **N1. Test 3 (plan lines 100–101)** calls `launch_route(&"PortDrones")` with a literal. The epic (§2.8 Tests) says "a cue naming it
  resolves through `RouteActions.launch_route()`". Take the name from the compiled cue's `params["route"]` (a `String` in the fixture) and
  pass that. `launch_route(route_name: StringName)` at `route_actions.gd` converts it, and the row then also proves the String →
  StringName key match against `child.name` keys.
- **N2. Name the counting fixture** in step 4, for example `tests/helpers/fixture_counting_enemy.gd` / `.tscn`, with no `class_name` and
  `extends "res://tests/helpers/fixture_enemy.gd"`, so `script_for_script()` resolves to `fixture_enemy_route_actions.gd` (the same
  pattern as `fixture_enemy_sub.gd`). Use a `static var` counter incremented in `_init()`. Otherwise "lists burst, finale, long" in test 4
  will not hold.
- **N3. Test 1 does not check every pass-through.** Add `background_phase`, `transition_in_duration`, the `section_name` → node-name
  fallback, and the route's `speed`, `face`, `face_angle` and `ease_legs`. `LevelSection` (`global/resources/levels/level_section.gd`) and
  `EnemyRoute` (`enemy_route.gd:16–25`) carry all of these, and nothing else pins them.
- **N4. Test 4 lacks a third case:** a `RouteCueMarker` under a `LayoutSpawn` with `enemy == null` gives the generic three (plan line 36
  promises this).
- **N5. Redraw wiring.** The native `Path2D` already queues a redraw on curve change in the editor, so the `curve.changed` hookup on line
  70 is redundant, though harmless; it cannot be done from a setter on the native `curve` property anyway. What is missing: the
  `LayoutSpawn` setters (`enemy`, `delay`, `speed`, `train_*`, `mirror`, `formation`) must `queue_redraw()`. The `enemy` setter should
  also call `notify_property_list_changed()` on its `RouteCueMarker` children, so the cue enum refreshes without reselecting the node.
  Cache `ghost_texture()` per scene rather than walking `get_state()` on every draw.
- **N6. `issues[].node_path`:** say what it is relative to (the layout root, for t8's `LintIssue.node_path`).
- **N7. Unexported fields:** `LayoutSpawn` exports neither `rng_seed` nor `squad_id` (both exist on `SpawnEntryResource`). The epic table
  omits them too, so this is fine. Record it in DECISIONS so t20a does not expect them.

## Checked and fine

- Off-tree composition: `CanvasItem.get_global_transform()` fails off-tree, so composing local `transform` up to the section is right.
  Handles transformed by the basis only is correct for an affine map of a Bézier.
- Cue enum: `PROPERTY_HINT_ENUM` on a `StringName` uses the text-enum editor in 4.x and stores the string. Script `_validate_property`
  is honoured by `get_property_list()` headless. `RouteActions` stays non-`@tool`, per epic §2.5. The risk is recorded.
- `propagate_call(&"queue_redraw")` skips nodes without the method, so the plain-`Node` markers are safe.
- `base_offset` maths against `spawn_position()` (`wave_manager.gd:324–333`) and `AssaultFrame.origin()` is exact for
  `VIEW_AT_SPAWN`.
- `launch_routes` keyed by `child.name` (a `StringName`) matches `RouteActions.launch_route()`. WaveManager mirrors them with
  `mirrored(0.0)`, and the compiler passes them through.
- t4's sweep (`tests/integration/test_route_cues.gd:504–513`) covers `assault/layout/`. Nothing in the plan calls `.instantiate(` there,
  since the ghost and the cue enum go through `get_state()`.
- Test 3's harness matches `test_route_spawning.gd:26–38`: a plain `Camera2D` at (640, 360) puts view (0, 0) at world (0, 0).
- `no_enemy` reported in `issues` instead of a `LintIssue` is a fair split with t8, which owns `LintIssue`.

---

VERDICT: APPROVED

# Review round 2

I re-read the revised `3-plan.md` against each round 1 finding.

- **F1, fixed.** Line 25 now uses the literals 3.0 / 4.0 and records why (the director has no `class_name`, and preloading it would pull
  in its dependencies and create a cycle with t20b). Row 12 (lines 130–131) reads the director script's constant map, which is
  `preload(...)` on a `GDScript`, the same way `test_level1_laser_columns.gd:9` does it.
- **F2, fixed.** Lines 53–54 leave `base_offset` at ZERO, report `no_points`, and never read point 0 of an empty curve. Row 10
  (lines 128–129) covers both an empty curve and a null one, with no engine error and a safe `alive_window()`.
- **F3, fixed.** Row 9 (lines 124–126) sweeps every `.gd` under `assault/layout/` with a floor of 10, which matches the ten scripts in
  the table at lines 18–27. It also covers `route_timeline.gd` / `route_sample.gd` and keeps the synthetic rejection.
- **F4, fixed.** Lines 71–73 add `LayoutCompiler.formation_offsets()` (pixel offsets × `WORLD_SCALE`, plus the slot delays). Drawing
  and `alive_window()` both use it, and row 11 pins it at ×2 with a formation alive-window case. `WaveManager._expand_formation()`
  (`wave_manager.gd:239–243`) keeps its own inline `× WORLD_SCALE`, so "cannot drift" is guarded by row 11's ×2 pin, not by shared
  code. That is acceptable; switching `WaveManager` to the helper would be a fine follow-up but is not required here.
- **F5, fixed.** Lines 74–76: `drawable_route()` drops stops outside 1 … n−2 before a `RouteTimeline` is built for drawing, a path with
  fewer than 2 points draws only its points, and the ghost texture is cached per scene.
- **Nits, all addressed:**
  - Row 3 takes the route name from the compiled cue's params.
  - The counting fixture is named and extends `fixture_enemy.gd` (lines 99–101).
  - Row 1 is widened.
  - Row 4 covers the no-enemy case.
  - The setters redraw, and setting `enemy` calls `notify_property_list_changed()`.
  - `node_path` is relative to the layout root.
  - DECISIONS lists the unexported `rng_seed` / `squad_id`.

Residual nits (fix while implementing; no re-review needed):
- The rows are numbered 10, 12, 11. Renumber them so 12 comes after 11.
- `drawable_route()` has no row of its own. Add a one-line case to row 11: a stop on point 0 or n−1 is dropped and the copy builds a
  `RouteTimeline` with no engine error. The compiled route must still keep that stop, so that t8's L1 sees it.
- Line 77 still connects `curve.changed`, which is redundant with `Path2D`'s native editor redraw. It is harmless, but if you keep it,
  connect once in `_enter_tree()` and don't connect twice when the curve is replaced.
