VERDICT: CHANGES_REQUESTED

# Review, round 1: t9 plan (`3-plan.md`), the editor timeline dock and `LayoutTimelineModel`

I checked the plan against epic plan §2.10 / §2.8 / §2.9 / §2.20 and the code it relies on. I also ran Godot 4.6.3 headless in
`/tmp`: a scratch project with a test plugin, plus a copy of the repo opened with `--headless --editor`. No repo file was touched.

The plan covers everything §2.10 asks for and states its deviations: a three-point fixture template, and "add stop at nearest
point" because the path editor's selected point is not exposed. Its editor-behaviour claims mostly hold. Two defects would ship a
dock that misbehaves where no gate or smoke can see it, so the plan needs one more round.

## What I verified (no change needed)

- **Opening a scene from the command line.** `godot --headless --editor --path . res://scene.tscn --quit-after 300` opens the
  scene, and `scene_changed` fires with its root. At the plugin's `_enter_tree()` and `_ready()` the edited root is still null.
  So hooking the smoke on `scene_changed` (plan l.80) is correct, and §2.10's "the plugin's `_ready()`" wording would not have
  worked.
- **The plugin loads during `--import` (gate step 1).** "Initializing plugins…" runs during the first scan, even with no
  `.godot/` folder. A dock script that references a `class_name` compiled fine there. The plan's risk note (l.145) is right.
- **`.new()` on a script without `@tool`.** In the editor, `.new()` on a non-`@tool` `RefCounted` script returns a real instance,
  and its methods work. So `RouteActions.describe_scene()` → `script.new().describe()` is editor-safe, as t4 and t7 assumed.
- **Reading the script default.** `Script.get_property_default_value()` returns the export default for a non-`@tool` script, both
  in the editor and under `-s`, which is how GUT runs.
- **`Node.duplicate()`.** The duplicate shares the `Curve2D`, so the plan is right to build fresh curves (l.44–46). The
  duplicate's children come back with `owner == null`, so `attach()` must re-own every descendant, and the plan's `attach()` does.
- **Owners after `remove_child()`.** `remove_child()` clears the owners of the whole subtree, so redo must re-own. `attach()`
  covers it.
- **Baseline smoke run.** `--headless --editor` on a copy of the repo, opening `tests/helpers/fixture_layout.tscn`, printed no
  `ERROR:` or "placeholder" line. It changed no file (`diff -rq` with `.godot` excluded) and took about 6 s. The proposed script
  `scripts/check-editor-plugin.sh` is viable, and its `ERROR:` grep will not fire on a benign engine line.
- **Stop order.** `RouteTimeline._build_segments()` (route_timeline.gd l.167–197) groups stops by curve point. Appending a stop
  marker therefore keeps every existing `stop` index pointing at the same stop.
- **Copy names.** `LayoutLint._copies()` (layout_lint.gd l.601–630) names copies `X`, `X_m`, `X_t1`, `X_t1_m`. Test row 2 is
  consistent with it.

## Findings

### B1 (blocking): the undo recipe puts the action in the wrong history and prints `ERROR:` on every add
**Where:** plan l.76–78 (`create_action` + `add_do_method(plugin, "_attach", …)` + … + `add_do_reference(node)` +
`commit_action(false)`).

**What happens.** `EditorUndoRedoManager` picks the history from the first object it is given. The plugin is not in the edited
scene, so the action goes to `GLOBAL_HISTORY`. `add_do_reference(node)` then names a node that is in the scene, and Godot 4.6.3
prints:

```
ERROR: UndoRedo history mismatch: expected 0, got 1.
   at: get_history_for_object (editor/editor_undo_redo_manager.cpp:110)
```

Measured: global `has_undo` true, scene `has_undo` false.

**Consequences.**
- Every add from the dock logs an engine error.
- The edit does not mark the scene as modified, so the owner can close the scene without saving it and lose the work.
- Ctrl+Z in the scene's history does not undo the add.

**Why nothing catches it.** The smoke keeps no undo entry, and GUT cannot run `EditorPlugin` code. Neither will ever see it.

**Fix.** Pass the edited root as the custom context:
`create_action(name, UndoRedo.MERGE_DISABLE, edited_root)`. I reproduced this version: the action lands in the scene's history,
`undo()` detaches the node, `redo()` re-attaches it with every descendant owned, and committing a new action after an undo frees
the discarded node. Alternatively, make the first operation target an in-scene node, for example
`add_do_method(parent, "add_child", node)`. See also S1, which makes the smoke exercise this path.

### B2 (blocking): waves fire in child order, but the dock creates and reorders them without regard to it
**Where:** plan l.30 (`add_wave` "appended to the section"), l.75 (the trigger `SpinBox`), test row 4.

**How the runtime orders waves.**
- `WaveManager.advance()` (wave_manager.gd l.90–99) fires waves strictly in list order: the Phase 3 "wave-order quirk".
- `load_section()` (l.138–151) does not sort them.
- `LayoutCompiler._compile_section()` keeps the section's child order.

**The defect.** A wave added at 4.0 s after an existing 10.0 s wave fires at 10.0 s at runtime. The same happens when the
`SpinBox` moves a wave's trigger past its neighbour's. In both cases:
- the dock's sorted `waves()` list shows 4.0 s;
- `alive_at()` shows the ship at 4.0 s;
- `LayoutLint` uses the nominal trigger, so it shows 4.0 s too.

The new tool would show the author a timeline the game does not play. Row 4 ("the compiled section has the wave at that time")
passes either way.

**Fix.**
- `add_wave()` inserts the new wave at its sorted child position (`move_child`, ties after the existing ones).
- Trigger edits go through a model method, for example `set_trigger(wave, t)`, that also re-sorts. The dock wraps it in one undo
  action: `add_do_property` plus `add_do_method(section, "move_child", …)` and their undos.
- Add rows asserting that the compiled `LevelSection.waves` are in trigger order after an early `add_wave()` and after a trigger
  edit past a neighbour.

Sorting inside the compiler instead would change t7's contract and the quirk t20a must preserve, so do not take that route.
Record in DECISIONS that the lint does not yet flag out-of-order child waves; that is a follow-up for t8's owner.

### S1 (should-fix): the smoke never runs the dock's own code paths
**Where:** plan l.80–84.

**The gap.** The smoke calls the model directly. The dock's handlers, the undo wrapper, `_attach` / `_detach` and the list
refresh are never executed anywhere: GUT cannot load them, and the gate's `--import` only builds the dock with no scene open. That
is exactly where B1 hides.

**Fix.** Under `ASSAULT_LAYOUT_SMOKE=1`:
1. Drive each dock action through the real handler: add wave, add spawn, mirror, add stop, add cue, trigger edit.
2. Undo all of them through the scene's `get_history_undo_redo(id)`, redo them all, then undo them all again.
3. Assert the layout's node count is back to its start value and print it on the `OK` line.

The fixture checksum still proves nothing is saved.

### S2 (should-fix): the dock refreshes only the lint list on `version_changed`
**Where:** plan l.66.

**The bug.** After Ctrl+Z of "add wave" or "add spawn", the wave list, the alive label and the slider length still hold
references to the detached node. Clicking that row selects an out-of-tree node: `EditorInterface.edit_node()` errors, or the
inspector edits a node that is not in the scene.

**Fix.** Rebuild every view (sections, waves, length, alive, lint) on `version_changed`. Coalesce the refresh: one deferred
refresh per frame, because a path drag commits many versions. Re-check `is_instance_valid()` and `is_inside_tree()` on click.

### S3 (should-fix): reuse instead of a fourth copy expansion and a second root-property reader
**Where:** plan l.21–29.

**Copy expansion.** Copies are already expanded in three places: `WaveManager`, `LayoutLint._copies()` (l.601) and
`LayoutSpawn._copies()` (layout_spawn.gd l.133). `alive_at()` would add a fourth. Extract one expansion, for example
`LayoutCompiler.copies(entry, base_time) -> [{name, route, start, main, slot_twin}]`, and use it from the lint, the drawing and
the model. That way the "exactly as `WaveManager`" claim lives in one place.

**Root property.** The model's "root property via `get_state()`, base scenes walked" duplicates `LayoutLint._root_prop()` and
`_states()` (l.783–804). Reuse them; make them public if needed.

**Cost.** `alive_at()` runs every frame while the dock plays. It recompiles and re-bakes every spawn's `RouteTimeline` (one
`Curve2D` per segment). Cache the compiled copies per undo version (see S2) so a full level 1 does not stall the editor.

### S4 (should-fix): test rows that cannot fail on the risky branches
- **Row 1: sprite-forward branches are untested.** The fixture enemy's `sprite_forward_angle` equals
  `DEFAULT_SPRITE_FORWARD_ANGLE`, so a model that always uses π/2 passes. Add a scene that sets it in its `.tscn`
  (`razor_drone.tscn` / `sniper.tscn` set −π/2). Check rotation = heading + π/2, or run a follower on an actor with that value.
  Also cover the inherited-scene path (`tests/helpers/fixture_enemy_inherited.tscn` exists) and the script-default fallback.
- **Row 5: the mirrored slide is not exercised.** The fixture `slide_range` (−300, 300) is symmetric, so a missing negate-and-swap
  of the range for a mirrored TOP template is invisible. Use an asymmetric range, for example (−100, 300). The row also has no
  LEFT template, so RIGHT (mirror, then slide along y with an unchanged range) is untested. Build a LEFT template in code, and add
  a p inside the view (point 0 only).
- **Row 6: mirroring is only tested with identity transforms.** With them, a naive local-space mirror passes. Run `mirror()` on a
  spawn whose node and wave are both moved, and give a handle a non-zero x so the handle path is checked.
- **Row 7: the "same times" claim is wrong.** "Existing cue `stop` indices still resolve to the same times" (l.132) is false when
  the new stop sits upstream of an existing one: that stop's arrival moves later by the new hold. Assert that each cue resolves to
  the same stop point. Assert that a downstream cue shifts by exactly `hold`, and that an upstream one is unchanged.
- **Uncovered helpers.** `point_near()` (interior only, −1 with fewer than 3 points, nearest to copy 0 at t), `attach()` /
  `detach()` (descendants re-owned after a detach / attach cycle, compiled output identical) and `node_for()` have no row.

### S5 (should-fix): test row 10 contradicts the design
**Where:** plan l.139 versus l.64–65.

Row 10 requires that `addons/assault_layout/*.gd` contain no `instantiate(`, but `plugin.gd` must instantiate
`timeline_dock.tscn`. Either:
- allow exactly that one call (a `preload("…/timeline_dock.tscn").instantiate()` line), or
- assert that no `instantiate(` call appears on any `PackedScene` other than the dock's own.

### S6 (should-fix): test row 9's fixtures
**Where:** plan l.136.

- "Ignores a non-route `.tres`" needs a non-route `.tres` in `tests/fixtures/layout/`, and the file list (l.85–92) does not
  include one. Name it.
- "The real `assault/layout/templates/` dir missing → empty" breaks the day t19 creates that directory. Test a path that never
  exists, for example `res://tests/fixtures/layout/no_such_dir/`.

### M1 (minor): `PLAYER` facing is approximate
**Where:** plan l.26.

The follower turns `PLAYER` facing at `face_turn_rate` even with no player: `turning = true` in route_follower.gd l.280. Only
the first frame snaps. So `heading − forward` is an approximation on corners. Say so in the plan; row 1 already restricts itself
to TRAVEL and FIXED.

### M2 (minor): fixture name clash
**Where:** plan l.90.

`tests/fixtures/layout/fixture_layout.tscn` has the same file name as the existing `tests/helpers/fixture_layout.tscn`, which
`test_layout_compiler.gd` uses. Rename the new one, for example `editor_smoke_layout.tscn`.

### M3 (minor): `mirror()` shares more than the curve
**Where:** plan l.44.

`duplicate()` also shares the `initial_props` Dictionary and each cue marker's `params` Dictionary. Deep-copy them as well.

### M4 (minor): the undo risk is described wrongly
**Where:** plan l.148.

The added node is freed only when its redo side is discarded: undo, then a new action. It is not freed when old history is trimmed
while the node is still in the tree. The plan's description of that risk is wrong, although the behaviour itself is fine.

### M5 (minor): 4.6 API note
`add_control_to_bottom_panel()` works in 4.6.3 and printed no warning in my run. 4.6 also has `add_dock(EditorDock)`. Either is
acceptable; note the choice.

### M6 (minor): mid-session enable and the report
- When the plugin is enabled while a scene is already open, `_enter_tree()` should call
  `dock.set_layout(EditorInterface.get_edited_scene_root())`, because `scene_changed` will not fire again.
- §2.10 asks for the smoke output to be pasted into the final report. Say so in build step 4.

### M7 (minor, recorded only)
`preview_time` and `preview_section` are exported (t7's design), so scrubbing then saving writes them into the level `.tscn` and
adds noise to its diffs. This is not t9's to change, but say it in the owner checklist.

## Round 2

VERDICT: APPROVED

I checked each round-1 finding against "## Revisions after review round 1" in `3-plan.md`, re-read the code each revision
touches, and re-ran the `/tmp` editor experiment for the revised undo recipe. No repo file was touched.

### Findings resolved

- **B1 (undo history).** Resolved. `create_action(name, UndoRedo.MERGE_DISABLE, edited_root)` is the recipe I verified in round 1.
  The action lands in the scene's history, undo detaches the node, redo re-attaches it with every descendant owned, and committing
  after an undo frees the discarded node. Re-run in round 2: leaving those actions in the scene's history and quitting with
  `--quit-after` did not save the scene (its md5 is unchanged). So the smoke's undo / redo sweep cannot dirty the fixture checksum.
- **B2 (wave child order).** Resolved. `sorted_index()`, `set_trigger()` and the one-action spin box (property plus `move_child`)
  keep child order equal to trigger order. Each undo op is independent, so the order they run in does not matter. The new rows
  assert the compiled `LevelSection.waves` order, which is what `WaveManager.advance()` (wave_manager.gd l.90–99) honours.
- **S1 (the smoke drives the dock).** Resolved. The smoke now runs the dock's own handlers through the scene history and asserts
  the node count returns to its start value. `get_history_undo_redo(id).undo()` / `.redo()` is callable from a plugin (I used it
  in round 1). `EditorUndoRedoManager` itself has no `undo()` method.
- **S2 (refresh everything).** Resolved. A dirty flag, one rebuild per `_process`, the cache dropped, and a validity check on click.
- **S3 (reuse).** Resolved, with note N1 below. The `_root_prop` rename is safe: all 7 references are in `layout_lint.gd`, and no
  test names it.
- **S4 (rows that can fail).** Resolved. The sprite-forward rows now cover a scene property, an inherited scene and the
  script-default path. The slide range is asymmetric. RIGHT and in-view placement are covered. Mirroring runs on a moved node and
  wave with a non-zero handle x. The stop-point rows are correct. `point_near`, `attach` / `detach` and `node_for` have rows.
- **S5, S6, M1–M7.** Resolved as written.

### Notes for the implementer (not blocking)

- **N1: `main` means two things today.**
  - **The difference.** `LayoutLint._copy(... si == 0 and k == 0 ...)` (layout_lint.gd l.627) marks slot 0 / train 0 as main
    whatever its offset. `LayoutSpawn._copies()` (layout_spawn.gd l.159) also requires `slots[si][0] == Vector2.ZERO`, because
    there "main" means "the curve already drawn, skip it".
  - **Where it bites.** `LineFormation` puts slot 0 at `(-total_span / 2, 0)`, a non-zero offset (line_formation.gd l.19). A
    shared `copies()` with lint's `main` would stop the editor drawing slot 0's translated line for a line formation. No gate
    would notice.
  - **What to do.** Return the slot offset, or keep lint's `main`, and let `LayoutSpawn._copies()` keep its extra
    `offset == ZERO` test. That keeps the revision's "behaviour unchanged" claim true.
- **N2: define `sorted_index()` for a section that is already out of order.** Make it the child index after the last `LayoutWave`
  child, other than `wave` itself, whose trigger is ≤ t; with none, the index of the first wave child. Such a section is possible
  if t20a keeps level 1's quirk with nominal triggers. Record in DECISIONS that the dock shows nominal triggers there.
