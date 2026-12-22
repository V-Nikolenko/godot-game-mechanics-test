VERDICT: CHANGES_REQUESTED

# Review round 1: t20b task plan (`3-plan.md`, `1-context.md`)

The plan follows epic §2.21.2 / §2.21.3. It switches the director to `LayoutCompiler`, spawns the wall from the event and removes the node, deletes the four pin files, `test_engagement_deadline.gd` and the four helpers, keeps and trims `level1_slice_replay.gd`, and adds the smoke row, the two clear rows and the boss-tail file. Deleting the old builders strands no caller. Three of the new rows cannot fail in the way they claim to. One stated fact ("fresh resources every call") is wrong, and the error puts the suite at risk of tests writing into a shared resource. All four fixes are small. None of them changes the design.

## What I checked and found sound

- **The `test_engagement_deadline.gd` map is complete.** At HEAD the file has 47 `func test_` rows, at exactly the epic's line numbers (117, 144, 166, 290, 323, 353, 399, 421, 441, 599, 634, 653, 674, 729, 754, 793, 805, 819, 842, 853, 884, 897, 906, 925, 941, 959, 975, 1013, 1053, 1059, 1070, 1106, 1124, 1138, 1174, 1189, 1225, 1292, 1309, 1438, 1459, 1477, 1498, 1585, 1607, 1620, 1640). The table assigns each of them exactly once (4 + 13 + 10 + 3 + 5 + 3 + 1 + 8 = 47). The replacements exist in `test_layout_lint.gd`:
  - L8: `:448`, `:511`, `:518`–`:530`
  - L13: `:719`–`:742`

  Deleting the whole file is correct.
- **Blast radius of the director methods** (grep across `tests/`, `assault/`, `global/`):
  - `_build_station_assault` / `_build_section_*` / `_trigger_skill_challenge_*` are called only by the director and by files being deleted.
  - `_spawn_bonus_drone_left_to_right` / `_right_to_left` are kept, and are called by `test_spawn_camera_pan.gd:108` and `test_rail_baselines.gd:151,159,176`.
  - `COLUMN_WARN_SECONDS` / `COLUMN_ACTIVE_SECONDS` are kept (`test_layout_compiler.gd:384`).
  - `test_level_clock.gd:402-410` sets `_section_schedules` by hand and is unaffected.
- **Helpers:**
  - `level1_carrier_timeline.gd`, `level1_drone_concurrency.gd` and `level1_column_replay*.gd` are used only by the files being deleted, and `scripts/measure-level1-columns.sh` is named only in their comments.
  - `level1_slice_replay.gd`'s remaining callers use only `section()` / `placed()`: `test_level1_fortress_section.gd:66`, `test_boss_escort_routes.gd:326` and `test_heavy_gunship.gd:821,826`. Trimming it to those two is right.
  - `specialist_exit_probe.gd` / `ph8/9/10_exit_keys.gd` are still used by `test_hacker_frigate.gd`, `test_laser_tender.gd` and `test_heavy_gunship.gd`. Keeping them is right.
- **`test_level1_layout_conversion.gd` holds after the switch unedited.** Row 4 (`:463`) runs its `_canon` over the L2 push and the twin conversion (`:673`). Row 7 (`:595`) checks only that the times exist. Row 8 (`:630`) has both branches.
- **`test_level1_laser_columns.gd:68-78`** (`{deep_space: 2, …}`) and **`:30`** (`assert(bound.size() == 1)`) really do break under the new schedule. The plan names both edits, and the epic sanctions them ("its schedule … rows stay, reading the layout").
- **Interpretation of `from`.** The earliest start among the copies whose lint lifetime ends after 76.0 s is the earliest spawn still alive at the last trigger. Copies in that set that start after 76 s (the 76.8 s one) cannot lower the minimum. Correct.
- **The boss-tail file reads *built* pools rather than scene nodes.** This deviates from the epic's "read from the scene", and the deviation is justified: mount pools exist only after `_ready()` (`test_engagement_deadline.gd:1515-1520`, `:1607`). It has a non-vacuity guard and a synthetic row at ±1 s.

## Findings that must be fixed

1. **The wall-start row cannot detect the regression its boundary claims to catch** (`laser_ray.gd:221`, `level_director.gd:78-110`, `level_1.tscn:46`).
   - **What the code does.** `start()` stamps `_started_frame = Engine.get_physics_frames()`. A ray that starts at level load (in `_ready`, during an idle frame) stamps the number of the last completed physics frame, N. The `WaveManager`'s first `wave_triggered` comes on the next physics frame, N + 1, so the difference is exactly 1.
   - **Why it matters.** The plan's statement "the wall row's ≤ 1-tick bound fails if the wall were spawned at level load" is false. On today's tree the row would pass. With the plan's design (the drain on the director's first physics tick, the same frame as the 0.0 s wave) the difference is 0.
   - **Requested change.**
     - Assert a difference of `== 0` (same physics frame). That still meets the "within one physics tick" criterion, and the level-load placement cannot pass it.
     - Or keep `≤ 1` for the criterion and add the `== 0` assertion as the discriminating one.
     - Either way, correct the boundary sentence.
   - **Also.** In the rig, `set_script` on a node already in the tree runs no `_ready()`. State that the row calls `set_physics_process(true)` on the director node, so the drain is known to run (compare `test_level_clock.gd:400-406`).

2. **"Fresh resources every call" is not true for formations** (`layout_compiler.gd:235`; `level_1_layout.tscn:106`, `:2259`, 29 `formation = SubResource(...)` lines, none `resource_local_to_scene`; `test_level_1_sequence.gd:85`).
   - **What the code does.** `compile_spawn()` assigns `e.formation = spawn.formation`. That object is a sub-resource of the cached `PackedScene`, shared by every instance of the layout. `test_level_1_sequence.gd` writes `entry.formation.set(&"stagger_delay", 0.0)` on what `_build_sections()` returns. The old builder made each formation with `.new()`; that test's own comment at `:83-85` relies on it.
   - **Why it matters.** After the switch, that test zeroes the stagger of the shared layout formations. Whether a later compile in the same GUT run (the lint sweep, the conversion rows, the new clear rows) sees the change depends on the order tests run in. CLAUDE.md says: "The object `load()`/`preload()` returns is still shared — never write to it."
   - **Requested change.** `_build_sections()` duplicates each compiled entry's formation, or the plan states another way to give each caller its own copy. Add a row asserting that two `_build_sections()` calls share no formation object. Editing `test_level_1_sequence.gd` is not sanctioned for this.

3. **The clear rows' "none by a camera cull" check cannot fail for a cull during the end-rule fly-out** (`route_follower.gd:135-154`, `:325-352`).
   - **What the code does.** `route_finished` is emitted when the route ends, before the end rule's fly-out. The follower then frees the ship in `_check_exit()` → `_free_actor()`.
   - **Why it matters.** "Emitted `route_finished` first" is therefore also true of a ship that something else freed while it was flying out.
   - **Requested change.** At each ship's `tree_exiting`, assert that the follower's `_free_actor()` freed it. A cheap observable: the follower has `_finished` set and its physics processing is off, which `_free_actor()` does before `queue_free()`. Alternatively, connect a probe that `_free_actor()` can be told apart by.
   - **Deaths.** "Was not killed" is a separate assertion and may be wrong as stated. An `EnemyRocket` impact hurts enemies (CLAUDE.md, Phase 5 rockets), and cloud_descent's heavy gunships fire rear missiles on cue. Decide whether a death in the replay fails the row or is counted and printed. It is not a camera cull either way. Record the decision.

4. **The clear rows replay fewer ships than §2.21.3 asks for.**
   - **What the plan does.** It replays only `S` = copies whose lint lifetime ends after 76.0 s.
   - **What the epic asks.** "Only the spawns whose lint lifetime overlaps that window", where the window is [`from`, last trigger + timeout] = [62, 86].
   - **Why it matters.** Copies that start inside [62, 76] but are gone by 76 by lint also overlap the window, and the plan drops them. They add the density and rounds a real run has, and they are part of what the empirical check of L8 is meant to cover.
   - **Requested change.** Replay every copy with start ∈ [`from`, deadline) (start before `from` cannot be replayed by construction). Keep `from` as defined. State that the row's deadline is measured in summed physics delta from the `WaveManager`'s start, not wall clock × 16.

5. **The report must name every retired row.** The acceptance criteria say "Every retired row is named in the report against its replacement". For the pin files the plan offers only "grouped by kind". Those four files hold 97 rows: fighter 10, drone 11, specialist 54, heavy 22.
   - Grouping is fine, but each `func test_…` must appear under its group with the replacement.
   - The "spill-over" group's replacement is misstated as "L8 and L12". L8 checks only the copies of the ENEMIES_CLEARED section itself (`layout_lint.gd:353-369`). L12 is a WARNING, and only on route end, not exit plus tail (`:500-513`).
   - Say it plainly: the spill-over rows have no error-level replacement. In level 1 a planet_approach ship would still have about 76 s before cloud_descent's deadline.

## Minor (fix or note in the report; not blocking)

- **Gate-time accounting.** The per-file figures (6.2 s, 3.6 s) are summed testcase time from the junit XML (`tests/README.md:395`), which excludes `before_all()`.
  - `test_engagement_deadline.gd:1355` builds the memoised `PH10.heavy_gunship_exit()` (about 4 s, README t4 row). It runs before `test_heavy_gunship.gd:72` (alphabetical order), so that cost moves into `test_heavy_gunship.gd` instead of disappearing.
  - `test_level1_specialist_spawns.gd`'s `before_all()` probes, about 13.6 s (README `:690`), do disappear.
  - Each `_build_sections()` / `_build_schedules()` / `laser_column_schedule()` call now costs about 0.09 s warm.
  - The net is probably comfortably below −3.0 s, but put these terms in the estimate so the measurement is read correctly.
- **Smoke row.** Skip only members of the OWN-allowlisted turret group, identified through the group itself (its members or its spawn), not "any non-route `BaseEnemy`". Otherwise the skip can hide a real failure. Note that the group's wave fires on the last tick of the 3.0 s window, so the skipped count may legitimately be 0. Check route-driven status after the spawn tick's follower set-up (one physics frame later), not on `child_entered`.
- **Wall draw order.** `get_parent().add_child()` appends the wall after `PlayerFighter` and `LogRecord`. The old node sat before them (`level_1.tscn:46-49`), so the wall now draws over the player. The columns already do this (`level_1_director.gd:241-257`), so it is acceptable, but say so or `move_child` it to the old index.
- **Layout instantiated twice.** `_ready()` instantiates the 300-node layout twice (sections, then schedules). One instance passed to both would be simpler. This is a matter of taste.
- **CLAUDE.md.** Besides the gate paragraphs, the Phase 10 t11 / t12 bullets name `level1_slice_replay.gd`'s `light_lasers` and `level1_carrier_timeline.gd`, and many bullets name `test_engagement_deadline.gd` / `test_level1_*_spawns.gd` as live gates. They must not be left pointing at deleted files, even if the t26 docs task finishes the rewrite. The same applies to the comment block in `level_1_budget.tres` (it names the deleted pin files; it is harmless because the cross-check in `test_layout_lint.gd:816-845` already skips a missing file).

---

VERDICT: APPROVED

# Review round 2: revised `3-plan.md`

I re-read the revised plan against the code. All five round-1 findings are fixed, and the fixes hold against the code.

1. **Wall-start row (fixed).** The row now asserts equality as well as `≤ 1`, and calls `set_physics_process(true)` on the `set_script` node.
   - Equality is the right discriminator. `laser_ray.gd:221` stamps `Engine.get_physics_frames()` in `start()`. A ray started at level load (idle frame) stamps N; the first wave fires at N + 1 (`wave_manager.gd:92-97`). A ray started from the director's drain on the first tick has the same frame as the wave.
   - The plan's boundary sentence is now correct.
2. **Shared formations (fixed).** `_build_sections()` replaces each entry's `formation` with `formation.duplicate()`. That covers the only shared object `compile_spawn()` returns (`layout_compiler.gd:235`). `ship_scene` and `background_phase` are shared read-only, as before; routes, waves, entries and `initial_props` are built new (`:203-243`). The skill challenge is duplicated too. The new no-shared-formation row has a non-vacuity floor of 20.
3. **Camera-cull check (fixed).** The end-rule predicate can now fail.
   - `route_follower.gd` sets `set_physics_process(false)` on itself only in `_free_actor()` (`:351`; the other call, `:158`, is on the actor). It sets `_finished` only in `finish_route()` (`:138`).
   - So "`_finished` and follower physics off at the ship's `tree_exiting`" is true only for a ship the follower freed itself. A foreign free during the fly-out (`:188-192`) leaves follower physics on and fails the row.
   - Counting deaths rather than failing on them is a reasonable, recorded decision.
4. **Replay set (fixed).** It is now every spawn starting in [`from`, deadline) = [62, 86], which is what "overlaps the window" can mean for a replay that starts at `from`. Formations that start before `from` are dropped whole, and their count is printed. Time is summed physics delta from `load_section()`.
5. **Report naming (fixed).** The report names all 47 + 97 retired rows, each under its group. The spill-over rows are honestly stated as having no error-level replacement (`layout_lint.gd:353-369`, `:500-513`).

**Minors, all addressed:**
- Gate-time terms: the `before_all()` probes, the heavy-probe shift and the compile cost.
- Smoke-row skip through `TurretGroup.members()` (`turret_group.gd:127`).
- The wall moved back to its old index, directly after `LevelDirectorConfig` (`level_1.tscn:41-49`).
- One layout instance in `_ready()`.
- The CLAUDE.md bullets and the budget comment.

**Remaining notes (non-blocking):**
- **Placement of the formation row.** `test_two_section_builds_share_no_formation` is about `_build_sections()`, not the laser schedule, the wall or `registers_hazard`. Those are what epic §2.21.2 sanctions editing in `test_level1_laser_columns.gd`. Put the row in the new `test_level1_layout_play.gd`, so the existing file gains only the wall row the epic names.
- **Weak non-vacuity in the clear rows.** "At least one ship leaves by the end rule" is weak. The real coverage is that every exit is either a recorded `died` or the follower's `_free_actor()`. Classify each departure by whether `died` was emitted before `tree_exiting`, and print both counts, so a run where most ships died is visible in the summary line.
