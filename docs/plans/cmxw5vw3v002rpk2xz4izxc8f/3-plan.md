# t9 — The editor timeline dock: scrub / play the level clock, see every ship, add waves and ships, see rule warnings

## Problem

The owner now draws Assault levels as `AssaultLayout` scenes (t7) checked by `LayoutLint` (t8), but in the editor there is no
level clock: to see where every ship is at 14.5 s of a section they must type `preview_time` into the inspector, waves can only
be added by hand-building nodes, and lint results are only visible in a GUT run. This task adds a bottom-panel dock (scrub /
play the clock, wave list, add wave / spawn-from-template / mirror / stop / cue, a clickable lint list) and puts every bit of its
logic in a GUT-testable `LayoutTimelineModel` (epic plan §2.10, approved).

## Design

### Files

- `assault/layout/layout_timeline_model.gd` — `@tool class_name LayoutTimelineModel extends RefCounted`. Holds `layout:
  AssaultLayout` (`_init(layout)`). Never instantiates an enemy scene; actions only through `RouteActions.describe_scene()`.
  - `sections() -> Array[LayoutSection]` (= `layout.sections()`).
  - `waves(section) -> Array[LayoutWave]`: sorted by `trigger_time`, ties in child order (stable).
  - `length(section) -> float`: DURATION → `duration`; otherwise the latest of every wave trigger and every spawn's
    `alive_window().y` (the last copy's route end). Never < 0.
  - `alive_at(section, t) -> Array[Dictionary]`: one `{ name, spawn, position, rotation, heading }` per copy alive at section
    time `t` (route time `t - start` in `[0, total]`), copies expanded exactly as `WaveManager` / `LayoutLint._copies()` do
    (formation slot route translated by `formation_offsets()` and delayed; train member k at `k × spacing`, name `_t<k>`;
    mirror `route.mirrored()`, name `_m`; a formation slot after the first keeps the compiled name, as at runtime). `position`
    is view px in the section frame (`RouteTimeline.sample()`), `heading` the travel heading; `rotation` is the follower's
    `_face()` rule with no player: TRAVEL / PLAYER `heading - forward`, FIXED `PI/2 + face_angle - forward`, where `forward` is
    the scene's `sprite_forward_angle` (root property via `get_state()`, base scenes walked, else the root script's default via
    `Script.get_property_default_value()`, else `EnemyMover.DEFAULT_SPRITE_FORWARD_ANGLE`). OWN spawns and spawns that do not
    compile are skipped. Sorted by name.
  - `add_wave(section, t) -> LayoutWave`: a new `LayoutWave` named `W<n>` (first free n), `trigger_time = t`, appended to the
    section, owned by the scene root (`layout.owner` or the layout itself) so it saves.
  - `add_spawn(wave, template: EnemyRoute, enemy: PackedScene = null, at := Vector2.INF) -> LayoutSpawn`: a `LayoutSpawn`
    named after the enemy scene's file (`Fighter`, `Fighter2`, …; `Spawn` with none) whose curve is the template's points
    **in the section frame** (the spawn's transform is the inverse of the wave's frame transform, so a moved wave still compiles
    to the template's view points), speed / face / face_angle / ease_legs copied, each `RouteStop` → `RouteStopMarker`, each
    `RouteCue` → `RouteCueMarker` (params deep-copied). With a finite `at` the §2.20 placement rule runs first
    (`place(template, at)`), else point 0 stays on the template's canonical edge line.
  - `static place(template, p) -> EnemyRoute`: §2.20 placement. Edge from p (LEFT if p.x < 0, RIGHT if p.x > 1280, TOP if
    p.y < 0, BOTTOM if p.y > 720, else none → `with_point(0, p)` only); RIGHT mirrors the template first (`mirrored()`), a TOP /
    BOTTOM p with x > 640 mirrors too (§2.20: drawn for the left half); slide the body along the edge axis by Δ = (p − point 0)
    clamped to `slide_range` (for a mirrored template the range is negated and swapped on the x axis); then `with_point(0, p)`. A p whose edge is not the template's
    (after RIGHT → LEFT) only replaces point 0.
    Constants `CANONICAL_TOP_Y` −440, `CANONICAL_LEFT_X` −360, `CANONICAL_BOTTOM_Y` 1160 (§2.20) and `static on_canonical_line(route) -> bool`.
  - `mirror(spawn) -> LayoutSpawn`: a sibling copy (`spawn.duplicate()`, named `<name>M`, `<name>M2`, …) whose own curve and
    every `RouteLaunchPath` child's curve are mirrored about x 640 **in the section frame** (point = frame⁻¹ · mirror · frame,
    handles (hx, hy) → (−hx, hy) through the basis), `face_angle` negated, fresh `Curve2D` resources (duplicate shares them),
    markers copied. Its formation's slot offsets are not mirrored (a formation resource is shared, not rewritten); the runtime
    `mirror` flag already mirrors slots, so the dock says so in its tooltip.
  - `add_stop(spawn, point: int, hold := 1.0) -> RouteStopMarker`: null when `point` is not in 1 … n − 2 or already has a stop;
    else a marker **appended after the last existing stop marker**, so every existing stop index (a cue's `stop`) is unchanged
    (stop order in the array does not change `RouteTimeline`'s timing, which groups stops by point).
  - `point_near(spawn, t) -> int`: the interior curve point nearest the copy-0 ship's position at section time `t` (the dock's
    "add stop at selected point" uses it: Godot's path editor does not expose its selected point to plugins), −1 with none.
  - `add_cue(spawn, t, action := &"") -> RouteCueMarker`: route time `rt = t − start` of the main copy; null when outside
    `[0, total)`. Inside a stop's hold the cue is stop-relative (`stop` = that stop's index, `offset = rt − arrival`), else
    `time = rt`. `action` empty → `wait` when the ship has it, else the first of `RouteCueMarker.action_names()`. An action not
    in `describe_scene()` → null.
  - `static attach(parent, node, owner)` / `static detach(node)`: add (owner set on the node and every descendant) / remove; the
    plugin's undo / redo methods call them.
  - `lint() -> Array[LintIssue]` (= `LayoutLint.check(layout)`), `node_for(issue) -> Node` (`layout.get_node_or_null(node_path)`).
  - `static templates(dir := "res://assault/layout/templates/") -> PackedStringArray`: every `.tres` there whose resource is an
    `EnemyRoute` (sorted; empty / missing dir → empty). Remaps (`.tres.remap`) handled as `ResourceLoader` lists them.
- `addons/assault_layout/plugin.cfg`, `plugin.gd` (`@tool extends EditorPlugin`, no `class_name`), `timeline_dock.tscn` +
  `timeline_dock.gd` (`@tool extends VBoxContainer`, no `class_name`). Enabled in `project.godot` `[editor_plugins]`.
  - `plugin.gd`: `_enter_tree()` instantiates the dock and `add_control_to_bottom_panel(dock, "Assault Timeline")`, connects
    `scene_changed` → `dock.set_layout(root as AssaultLayout)` and the `EditorUndoRedoManager.version_changed` → a deferred lint
    refresh; `_exit_tree()` removes and frees it. Undo helpers: `_attach` / `_detach` forwarding to the model's statics.
  - The dock: a section `OptionButton` (→ `layout.preview_section`); an `HSlider` 0 … `length()` bound to `layout.preview_time`
    (step 0.05) with a time label; play / pause and a speed `OptionButton` (0.25× / 1× / 4×), advanced in `_process` only while
    playing (stops at the end); a wave `ItemList` (`waves()`: "1.00 s  W1  (3 ships)"), click selects the node in the editor and
    moves the slider to its trigger; a `SpinBox` that sets the selected wave's `trigger_time` with an undo action
    (`add_do_property` / `add_undo_property`); buttons "Add wave at current time", "Add spawn from template" (template
    `OptionButton` from `templates()` + an `EditorResourcePicker` for the enemy scene; target wave = the selected wave, else
    the latest wave whose trigger ≤ current time, else a new wave), "Mirror selected spawn", "Add stop at nearest point",
    "Add cue at current time"; an "alive now" label (count + names from `alive_at()`); a lint `ItemList` (one row per issue,
    red / yellow) where a click selects `node_for(issue)`. Each add is wrapped: the model call performs the edit, then
    `create_action` + `add_do_method(plugin, "_attach", …)` + `add_undo_method(plugin, "_detach", node)` +
    `add_do_reference(node)` + `commit_action(false)`. With no `AssaultLayout` root, every control is disabled and a label
    says "Open an AssaultLayout scene".
  - **Smoke** (`ASSAULT_LAYOUT_SMOKE=1`): once the edited root is an `AssaultLayout`, the plugin builds a model, reads
    `sections()` / `waves()` / `length()` / `alive_at()`, calls `get_property_list()` on every `RouteCueMarker` (runs the
    `_validate_property()` enum), `formation_offsets()` of every spawn's formation, `add_spawn()` from
    `res://tests/fixtures/layout/fixture_template.tres` into the first wave, one `LayoutLint.check()`, then detaches and frees
    the added spawn (no undo entry), and prints one line `ASSAULT_LAYOUT_SMOKE OK sections=… waves=… alive=… cues=… slots=…
    issues=…`. Nothing in the scene file changes.
- `tests/fixtures/layout/fixture_template.tres` — `EnemyRoute`, `entry_edge` TOP, **three** points (400, −440) → (400, 220) →
  (−200, −200)-ish exit, a stop on point 1 (hold 1.2 s) and a `burst` cue on stop 0 (the fixture enemy's action), `slide_range`
  (−300, 300). (The epic plan says "a two-point route with a stop"; a stop must sit on an interior point (L1, `RouteTimeline`),
  so the fixture has three. Logged in DECISIONS.)
- `tests/fixtures/layout/editor_smoke_layout.tscn` — one section (DURATION 20 s), wave W1 at 1.0 s with `Fighter` (real
  `fighter.tscn`, a stop and a `RouteCueMarker` `aimed_burst` at it) and `Vee` (fixture enemy, `formation` = a `VFormation`
  sub-resource); lint-clean (asserted in GUT).
- `scripts/check-editor-plugin.sh` — records a checksum of `tests/fixtures/layout/`, runs
  `ASSAULT_LAYOUT_SMOKE=1 timeout 300 godot --headless --editor --path . res://tests/fixtures/layout/editor_smoke_layout.tscn
  --quit-after 300`, prints the output, fails on `SCRIPT ERROR`, `ERROR:` or `placeholder` (case-insensitive), on a missing
  `ASSAULT_LAYOUT_SMOKE OK` line, or on a changed fixture checksum. Manual (not in the gate).

### Alternatives rejected

- **Logic in the dock script** — untestable in GUT (EditorPlugin classes do not exist there); the plan requires the model.
- **Instantiating the enemy scene for actions / sprite angles** — placeholder `SCRIPT ERROR` in the editor (§2.8).
- **Inserting a stop marker in point order and renumbering cues** — needless: stop array order does not affect timing, so
  appending keeps every cue's `stop` index valid.
- **Inserting a new curve point for "add stop"** — changes the shape of a curved leg; the nearest existing point is exact.

## Build sequence

1. Fixtures: `tests/fixtures/layout/fixture_template.tres`, `fixture_layout.tscn`.
2. `tests/integration/test_layout_timeline_model.gd` (rows below) — red.
3. `LayoutTimelineModel` — green.
4. Plugin + dock + `project.godot` entry; `scripts/check-editor-plugin.sh`; run it, fix until clean.
5. Docs (`updating-project-docs`: assault.md → *Level layouts* / a *Timeline dock* para, PROJECT.md, CLAUDE.md line), DECISIONS
   line, gate-time pair in `tests/README.md`, `bash /agent/verify.sh`, `scripts/check-test-leaks.sh`.

## Test plan — `tests/integration/test_layout_timeline_model.gd`

1. `alive_at` matches a real `RouteFollower` (fixture enemy, `origin_override` (0, 0), hand-ticked at 1/64 over a route with a
   stop, FIXED and TRAVEL facings): position within 0.01 px and rotation within 1e-6 at every tick; ≥ 200 ticks compared.
2. `alive_at` copies: a mirrored, 3-train spawn gives names `X`, `X_m`, `X_t1`, `X_t1_m`, … at the right start times; the
   mirrored copy's x = 1280 − x; nothing alive before the start or after `total`; an OWN spawn is never listed; a formation
   spawn lists one entry per slot at `formation_offsets()`.
3. `alive_at` with a moved section and a moved wave: positions are in the section frame (same as unmoved + offset).
4. `waves()` sorted by trigger, stable on ties; `add_wave()` names `W<n>` uniquely, sets `trigger_time`, owner = layout, and the
   compiled section has the wave at that time; `length()` for DURATION and for ENEMIES_CLEARED (= last route end).
5. `add_spawn()` from the fixture template: point 0 on the TOP canonical line (y −440 ± 0.5), curve / stops / cues copied, a moved
   wave still compiles to the template's points, the layout lints with zero errors; with `at` = (900, −440) the route is
   mirrored (x > 640) and point 0 = `at`; with `at` beyond the slide range the body stops at the clamp and point 0 = `at`
   exactly (boundary); a LEFT `at` (−360, 300) given a TOP template moves only point 0 (no slide: the body slides
   only along its own edge).
6. `mirror()`: a new sibling whose compiled route equals `route.mirrored()` (points within 1e-3), launch path mirrored, face_angle
   negated, original untouched (curve resource not shared), lints clean.
7. `add_stop()`: appended, existing cue `stop` indices still resolve to the same times; rejected (null, no child added) for
   point 0, the last point and a point already holding a stop; layout lints clean after a valid add.
8. `add_cue()` at a time inside a hold → stop-relative; on a leg → `time`; default action `wait`; outside the alive window →
   null; unknown action → null; layout lints clean.
9. `templates()` lists the fixture dir's template and ignores a non-route `.tres`; the real `assault/layout/templates/` dir
   missing → empty, no error.
10. The model, the plugin and the dock never instantiate: a source check that `layout_timeline_model.gd` and
    `addons/assault_layout/*.gd` contain no `instantiate(`; `addons/assault_layout/plugin.cfg` is listed in `project.godot`
    `[editor_plugins]`; `layout_timeline_model.gd` starts with `@tool`.
11. The fixture layout lints clean and its `Fighter` cue's `action_names()` contains `aimed_burst` (no enemy instantiated).

Gate time: allotment 0.4 s (× 1.5 = 0.6 s). All rows are pure / hand-ticked.

## Risks

- `--import` in the gate initialises the plugin headless: `_enter_tree()` must not touch an edited scene or print errors.
- `commit_action(false)` + `add_do_reference`: if the undo history drops the action, the node is freed — intended.
- The dock is never seen (no display): only the smoke and GUT cover it. The report gives the owner a checklist.

## Out of scope

- Real templates (t19); the converter (t20a); drawing changes in the canvas (t7 owns them).
- Editing cue params in the dock (the inspector does it).

## Revisions after review round 1 (these override the text above where they differ)

- **B1 — undo history.** Every dock action is `create_action(name, UndoRedo.MERGE_DISABLE, edited_root)` (the edited scene root as
  the custom context, so the action lands in the scene's history, marks it unsaved and is undone by the scene's Ctrl+Z). Adds:
  the model call performs the edit, then `add_do_method(plugin, "_attach", parent, node, owner, index)`,
  `add_undo_method(plugin, "_detach", node)`, `add_do_reference(node)`, `commit_action(false)`.
- **B2 — wave child order.** `WaveManager` fires waves in list order and the compiler keeps child order (t7's contract and the
  quirk t20a keeps), so the model keeps `LayoutWave` children sorted by trigger: `add_wave()` inserts at
  `sorted_index(section, wave, t)` (after every wave with trigger ≤ t; LayoutEvents and other children keep their places), and
  `set_trigger(wave, t)` sets the trigger and `move_child`s it there. The dock's spin box wraps it in one undo action
  (`add_do_property` + `add_do_method(section, "move_child", wave, new_index)`, undo: old property + old index). The lint does not
  flag out-of-order child waves; DECISIONS records it as a follow-up. New test rows: after an `add_wave()` earlier than an existing
  wave, and after `set_trigger()` past a neighbour, `LayoutCompiler.compile()`'s `LevelSection.waves` trigger times are
  non-decreasing and the wave sits at the expected index; ties go after the existing wave.
- **S1 — the smoke drives the dock.** Under `ASSAULT_LAYOUT_SMOKE=1`, once the layout is open, the plugin runs the dock's own
  handlers (selection set programmatically): add wave, add spawn from the fixture template (picked through the dock's template
  list, enemy from the template's spawn default), mirror, add stop, add cue, trigger edit, plus a lint refresh; then undoes all of
  them through the scene history (`EditorUndoRedoManager.get_history_undo_redo(get_object_history_id(root))`), redoes all, undoes
  all; asserts the layout's descendant count equals its start value, and prints `ASSAULT_LAYOUT_SMOKE OK actions=6 undo=6 redo=6
  nodes=<n>/<n> …` plus the model reads (sections / waves / alive / cue enum / formation slots / lint issue count). It also
  calls `model.add_spawn()` directly from the fixture template once and one `LayoutLint.check()`, detaches and frees that spawn
  (no undo entry), as §2.10 states. `scripts/check-editor-plugin.sh` fails without the OK line. The fixture checksum is still
  checked (nothing saved).
- **S2 — refresh everything.** `version_changed` and `scene_changed` set a dirty flag; the dock rebuilds every view (sections,
  waves, slider length, alive label, lint) once in its next `_process` and drops the model's cache. A click re-checks
  `is_instance_valid(n) and n.is_inside_tree()` before selecting.
- **S3 — reuse.** `LayoutCompiler.copies(entry, base_time) -> Array` (`{ name, route, start, main, slot_twin }`, the one copy
  expansion, documented "exactly as `WaveManager`") built on `LayoutCompiler.expand_copies(route, formation, train_count,
  train_spacing, mirror, base_time, name)`; `LayoutLint._copies()` and `LayoutSpawn._copies()` call it (behaviour unchanged:
  `test_layout_lint.gd` and `test_layout_compiler.gd` stay green unedited), and so does `alive_at()`. The model reads
  `sprite_forward_angle` through `LayoutLint.root_property()` (today's `_root_prop()` made public; `_root_prop` callers renamed).
  The model caches each section's copies (compiled route + `RouteTimeline`) until `invalidate()`; its own mutators invalidate,
  the dock invalidates on refresh.
- **S4 — rows that can fail.**
  - Row 1 also runs on a scene whose `.tscn` sets `sprite_forward_angle` (`razor_drone.tscn`, −π/2) — the follower run on an
    actor carrying that value, rotation compared — plus the inherited fixture (`fixture_enemy_inherited.tscn`) and a pure
    script-default case (a fixture whose script default differs and whose scene does not set it: `fixture_plain_enemy` if it
    qualifies, else assert the read helper on a script built in code).
  - Row 5: fixture template `slide_range` (−100, 300) (asymmetric); TOP p beyond each end left and mirrored; a LEFT template
    built in code with p on the right (RIGHT: mirror, slide along y with the range unchanged) and beyond its range; a p inside
    the view moves point 0 only.
  - Row 6: `mirror()` on a spawn whose node and wave are both moved and whose curve has a handle with non-zero x; compiled points
    and handles equal `route.mirrored()`'s.
  - Row 7: each existing cue still resolves to the same **stop point**; a cue on a stop downstream of the new one shifts by
    exactly the new hold, an upstream one is unchanged.
  - New rows: `point_near()` (interior only, nearest to copy 0 at t, −1 with < 3 points); `attach()` / `detach()` (a detach /
    attach cycle re-owns every descendant; compile output identical before and after); `node_for()` resolves an issue's path.
- **S5 — row 10.** The source check allows exactly one `instantiate(` in `addons/assault_layout/`: the plugin's
  `TIMELINE_DOCK.instantiate()` line; none in the model.
- **S6 — row 9.** `tests/fixtures/layout/not_a_route.tres` (a plain `Resource` subclass: `LayoutBudget`) is the non-route file;
  the "missing dir" case uses `res://tests/fixtures/layout/no_such_dir/`.
- **M1** `PLAYER` facing in `alive_at()` is an approximation (the follower turns at `face_turn_rate` toward the player); rows cover
  TRAVEL / FIXED only. **M3** `mirror()` deep-copies `initial_props` and every cue marker's `params`. **M4** the risk note: a node
  added by an undone action is freed when that redo branch is discarded by a new action. **M5** `add_control_to_bottom_panel()`
  (works in 4.6.3 with no warning; `add_dock` would be the 4.6 alternative). **M6** `_enter_tree()` calls
  `dock.set_layout(EditorInterface.get_edited_scene_root())` for a scene already open; the smoke output is pasted in the final
  report (build step 4). **M7** the owner checklist notes that `preview_time` / `preview_section` are saved into the `.tscn`.

## As built (deviation)

- No `timeline_dock.tscn`: `test_route_cues.gd::test_the_editor_side_never_instantiates_an_enemy_scene` (t4) forbids `.instantiate(`
  anywhere in `addons/assault_layout/`, so the plugin builds the dock with `TIMELINE_DOCK.new()` from `timeline_dock.gd` (its widgets
  were already built in code). Row 10 asserts no `instantiate(` and the `.new()` line instead of S5's one allowed line.
