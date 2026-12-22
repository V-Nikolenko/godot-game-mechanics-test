# t20b — Level 1 plays from the drawn layout; its old AI gates retired rule by rule

Epic plan `docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md` §2.21.2 / §2.21.3 is the approved design. This file fixes the details it leaves
open; it does not redesign anything. Context: `1-context.md`.

## Problem

Level 1 is still built by ~750 lines of `WaveBuilder` calls in `Level1Director`, and the flown level is the AI-era one. t20a drew the same
level as `level_1_layout.tscn` (every ship on a path, lint-clean). The player should now meet that drawn level: the same sections, wave
times and entry points, with every non-boss ship flying its strict route, the opening laser wall included. Once the director reads the
layout, the gates that pinned the old builder's content and the AI's lifetimes are meaningless and go, each mapped to its replacement.

## Design

### 1. Director (`assault/scenes/levels/edelia/1/level_1_director.gd`)

- `const LAYOUT_PATH := "res://assault/scenes/levels/edelia/1/level_1_layout.tscn"`. A private static `_layout() -> AssaultLayout` loads and
  instantiates it (off-tree; `load()` is lazy, so the director script no longer pulls every enemy scene in when preloaded).
- `_build_sections()` = `LayoutCompiler.compile(layout, issues)`, the layout freed after. Each compile issue is `push_error`ed (level 1 has
  none: the lint sweep gates it). **Every call returns resources no other call shares** (callers mutate them: `test_level_1_sequence.gd`
  zeroes times and each formation's `stagger_delay`): sections, waves, entries and routes are built new by the compiler, but
  `compile_spawn()` hands back the layout's own `formation` sub-resource (shared by every instance of the cached `PackedScene`), so
  `_build_sections()` replaces each entry's formation with `formation.duplicate()` (review round 1, finding 2; CLAUDE.md: never write to a
  loaded resource). A skill challenge resource handed to `_launch_skill_challenge` is duplicated the same way.
- `_ready()` instantiates the layout once and passes it to both `_sections_from(layout)` and `_schedules_from(layout)`; `_build_sections()`
  / `_build_schedules()` stay as the off-tree entry points tests call (each instantiates its own and frees it).
- `static laser_column_schedule()` = `LayoutCompiler.events()` filtered to `LASER_COLUMNS`, in the old shape
  `{ section: [ { "time", "columns": Array[int] } ] }`, a section listed only when it has a row (today's three keys).
- `_build_schedules()` reads the same events (one layout instance per call), per kind:
  - `LASER_COLUMNS` → `_spawn_laser_columns.bind(columns, warn, active)` (the event's own spans; today all 3.0 / 4.0).
  - `SKILL_CHALLENGE` → `_launch_skill_challenge.bind(challenge)` (the layout's resource; the two hard-coded `_trigger_skill_challenge_*`
    builders are deleted).
  - `BONUS_DRONE` → `_spawn_bonus_drone_at.bind(position)`: camera offset = position − (640, 360); it flies toward the far side
    (angle `PI/2` when the offset's x < 0, else `−PI/2`) — exactly today's two spawners, which stay as thin wrappers
    (`_spawn_bonus_drone_left_to_right` / `_right_to_left`, called by `test_spawn_camera_pan.gd` and `test_rail_baselines.gd`).
  - `LASER_WALL` → `_spawn_laser_wall.bind(scene, position)`: instantiates the event's scene into the level root (`get_parent()`, where the
    node sat), named `LaserWallWave`, at world = the event position (anchor WORLD), moved to just after the director's own node (`move_child`), the
    index the scene node had, so it still draws under the player as before. Its rays carry `physics_clock`, `hit_mask_override` and
    `registers_hazard` from `laser_wall.tscn` (t5) and auto-start in their `_ready()`.
  A section key is present only when it has at least one event. The drain in `_physics_process` is unchanged, so a 0.0 s event (the wall)
  fires on the section's first director physics tick — the same tick the `WaveManager` triggers deep_space's 0.0 s wave.
- Deleted: `_build_station_assault()`, `_build_section_1()`, `_build_section_asteroid()`, `_build_section_2()`, `_build_section_3()`, the
  per-phase header essays about pins that no longer exist (replaced by one paragraph on the layout). Kept: `COLUMN_WARN_SECONDS` /
  `COLUMN_ACTIVE_SECONDS` (read by `test_layout_compiler.gd`), `_spawn_laser_columns(columns, warn, active)`, the bonus-drone route code.

### 2. `level_1.tscn`

Remove the `LaserWallWave` node and its `laser_wall.tscn` ext_resource (sanctioned scene edit, by hand in the text file; nothing else
changes; UIDs untouched). The `LogRecord` comment that names the wall is reworded.

### 3. Retirement (sanctioned deletions)

Delete `test_level1_fighter_spawns.gd`, `test_level1_drone_spawns.gd`, `test_level1_specialist_spawns.gd`, `test_level1_heavy_spawns.gd`,
`test_engagement_deadline.gd` (every one of its 47 rows maps to the §2.21.2 table; none is left, so the file goes), helpers
`level1_carrier_timeline.gd`, `level1_drone_concurrency.gd`, `level1_column_replay.gd`, `level1_column_replay_worker.gd` and
`scripts/measure-level1-columns.sh` (no caller left), each with its `.uid`. `level1_slice_replay.gd` keeps callers (`section()` /
`placed()`: the fortress section, boss escort routes, heavy gunship), so it stays, trimmed to those two functions: `run()`, the lit-laser
machinery and `wall_placement()` (which reads the removed node) have no caller left. `specialist_exit_probe.gd` and `ph*_exit_keys.gd`
stay (brain-level rows in `test_hacker_frigate.gd`, `test_heavy_gunship.gd`, `test_laser_tender.gd`). `test_level1_fighter_fire_density.gd`
is already gone (t1). **The report names every retired `func test_…`** (47 in `test_engagement_deadline.gd` under the §2.21.2 table; the
97 of the four pin files — fighter 10, drone 11, specialist 54, heavy 22 — each under its group) against its replacement: content pins →
none (owner choice 5: content is no longer pinned); density gates and their boundaries → L10 (`test_layout_lint.gd::test_l10_*`); no-rail
rows → L7 `strict_only` and the route-only layout; measured exits and ENEMIES_CLEARED bounds → L8; lit-laser clearance → L9 warnings only
(owner choice 10: level lasers hit only the player). **Spill-over rows** ("no ship of a DURATION section outlives the next ENEMIES_CLEARED
section's last trigger") **have no error-level replacement**: L8 checks only the ENEMIES_CLEARED section's own copies and L12 is a
WARNING on route end alone. The report says so plainly (in level 1 a planet_approach ship would still have ~76 s of cloud_descent before its
deadline). `CLAUDE.md` bullets and the `level_1_budget.tres` comment that name deleted files are corrected in this task.

### 4. Edited tests (sanctioned)

- `test_level1_laser_columns.gd`: its schedule rows read the layout's bind shape (`bound.size() == 3`, columns at `bound[0]`), and the
  non-column row counts drones and challenges by method and asserts exactly one `_spawn_laser_wall` event, in deep_space. Header updated.
  Its `registers_hazard` and laser-wall rows are untouched. New row (below).
- `test_layout_lint.gd::test_every_layout_lints_with_zero_errors`: its vacuous-pass guard becomes "the sweep found
  `level_1_layout.tscn`" (the comment there already says it becomes ≥ 1 under `assault/` after t20a).
- `test_level_1_sequence.gd`, `test_station_assault_section.gd`, `test_level1_fortress_section.gd`, `test_spawn_camera_pan.gd`: comments
  naming builder bodies only, if any assertion still passes unedited; an assertion that reads a removed body is edited only there.

## Build sequence

1. Tests first: new wall-start row, smoke row, clear rows, boss-tail file (red/compile-failing against HEAD where they depend on the switch).
2. Director switch + `level_1.tscn` edit. Run the level-1 related files.
3. Retire the files/helpers; trim `level1_slice_replay.gd`; schedule-row edits.
4. Full gate, `check-test-leaks.sh`, gate-time pairs (B on a clean `git archive HEAD` copy, interleaved).
5. Docs: `CLAUDE.md` (one paragraph replacing the level-1 gate paragraphs), `assault.md` (*Levels & director*), `tests/README.md` (*Gate
   time* entry; retired files), `DECISIONS.md` (*Phase 15, built in t20b*), `updating-project-docs`.

## Test plan

- **`test_level1_laser_columns.gd::test_the_opening_walls_rays_start_within_one_tick_of_deep_spaces_first_tick`** — a `Level1Director` on a
  `set_script` node inside a bare level root with a real `WaveManager` + `LevelDirector` (only deep_space added, `_section_schedules =
  _build_schedules()`, `section_started` connected, `set_physics_process(true)` called explicitly because `set_script` on an in-tree node
  runs no `_ready()`, then `director.start()`), on real physics: the physics frame of the `WaveManager`'s first `wave_triggered`
  (deep_space's 0.0 s wave) and every ray's `_started_frame` differ by ≤ 1 (the criterion) **and are equal** (the discriminating assertion:
  a wall started at level load, in an idle frame, stamps the previous physics frame N while the wave fires at N + 1, so ≤ 1 alone would pass
  it; review round 1, finding 1). Exactly one `LaserWallWave` with 12 rays appears, at (0, −380), child of the level root. The enemy
  container is freed with the rig.
- **`test_level1_layout_play.gd::test_two_section_builds_share_no_formation`** (moved here per review round 2's note) — two `_build_sections()` calls: no formation object (nor
  entry, wave or route) appears in both; at least 20 formations compared (non-vacuity).
- **Smoke (new `tests/integration/test_level1_layout_play.gd`)**: instantiate `level_1.tscn`, swap `PlayerFighter` for a hurtbox-less
  group-`player` stub before it enters the tree, 16× clock (time scale, tick rate and step cap scaled together, step 1/60), run 3.0 s of
  deep_space physics time, then one more physics frame (a follower sets its ship up on its first tick). Assert ≥ 5 `BaseEnemy` spawned;
  every `BaseEnemy` in the container `is_ai_suspended()` and `is_route_driven()` (none AI-driven). The only skip is a member of a
  `TurretGroup` in the container, identified through the group itself (`TurretGroup.members()`), which is OWN-allowlisted by lint L7 and has
  no route by design; the group's wave fires on the last tick of the window, so the skipped count may legitimately be 0 (printed). Teardown
  frees the HUD the director added to the root and waits a physics frame for the director's `_wait_tick` before freeing (tests/README.md).
- **Camera-pan clear rows (same file), parked high (a) and low (b)**: `S` = cloud_descent's route copies whose lint lifetime (`LayoutLint`
  `_copies()`: start + life + tail) ends after the section's last wave trigger (76.0 s); `from` = the earliest start in `S` (62.0 s), the
  earliest spawn still alive at the last trigger; the window is [`from`, last trigger + `enemies_cleared_timeout`] = [62, 86]. **Every spawn
  whose start (wave trigger + delay) lies in [`from`, deadline)** is replayed (review round 1, finding 4: also the copies that start inside the
  window and are gone by 76 s, for the real density and rounds); a spawn starting before `from` cannot be replayed by construction, and a
  formation / train whose first copy starts before `from` is dropped whole (the count of such spawns is printed; expected 0). Each is replayed
  through a real `WaveManager` in an `enemy_ai_harness.assault()` world (real `ArenaCamera`) at its own start − `from` (one wave per spawn,
  its compiled entry with `spawn_delay` 0; slots, trains and mirrors keep their own offsets; waves in time order), at 16× (time scale, tick
  rate and step cap together), with the stub parked so the camera pans to y −380 (a) / +380 (b) and settled before the first spawn. Time is
  summed physics delta from `load_section()`, never wall clock. Assert: every expected ship appeared (count = the copies of the replayed
  spawns); the container (ships and their rounds, what the director waits on) is empty with `pending_count() == 0` at a summed time below
  the deadline − `from` (24.0 s); **every `BaseEnemy` leaving the container was freed by its own follower's end rule** — at its
  `tree_exiting`, its `RouteFollower` has `_finished` set and its physics processing off, which only `_free_actor()` does before
  `queue_free()` (review round 1, finding 3; `route_finished` alone is emitted before the fly-out, so it could not catch a cull during it).
  **A death is counted and printed, not a failure** (decision: an `EnemyRocket` impact hurts other enemies, and the heavy gunships fire rear
  missiles on cue; a killed ship is not a camera cull, and the row is about the end rule over the pan box); at least one ship must leave by
  the end rule. One summary line per run.
- **`tests/integration/test_layout_boss_tails.gd`**: for every `*_layout.tscn` under `assault/` (≥ 1 found, level 1), for every
  ENEMIES_CLEARED section, every OWN spawn whose root classes meet `budget.cleared_own_allowlist`: tail = its config's
  `death_sequence_duration` + the longest `max_time` of a `BulletPool` the **built** ship marks `persist_after_owner_death` (the ship
  instanced in an Assault harness, as the retired row did, because the mount pools are built in `_ready()`); assert tail <
  `enemies_cleared_timeout`. Non-vacuity: at least one boss checked (the fortress in station_assault), its persisting pool count > 0.
  Synthetic failing row: a code-built `AssaultLayout` with one ENEMIES_CLEARED section whose timeout is the fortress tail − 1 s and an OWN
  fortress spawn → the checker reports it; the same layout at tail + 1 s → clean.
- Existing: `test_level_1_sequence.gd` green on the compiled sections; `test_level1_layout_conversion.gd` (rows 4, 7, 8 hold after the
  switch by design); `test_layout_lint.gd` sweep finds `level_1_layout.tscn` at zero errors; `test_level_clock.gd`,
  `test_station_assault_section.gd`, `test_level1_fortress_section.gd`, `test_boss_escort_routes.gd`, `test_heavy_gunship.gd`,
  `test_spawn_camera_pan.gd`, `test_rail_baselines.gd` green.

Boundary cases: the boss-tail synthetic row (timeout 1 s short fails, 1 s long passes); the wall row's equality fails for a wall started at
level load (one frame early); the no-shared-formation row fails on the unduplicated compiler output (checked once by hand during the build).

## Gate time

B1 = 198.33 s (HEAD, `gate-time.sh`). Freed (approx., summed testcase time): `test_engagement_deadline.gd` 6.2 s,
`test_level1_specialist_spawns.gd` 3.6 s, the other three pin files ~1–3 s; plus `before_all()` time outside any testcase: the specialist file's
exit probes (~13.6 s, gone) — while `test_engagement_deadline.gd`'s memoised `PH10.heavy_gunship_exit()` (~4 s) moves into
`test_heavy_gunship.gd` rather than disappearing. Each `_build_sections()` / `_build_schedules()` / `laser_column_schedule()` call costs
~0.09 s warm (counted in the measurement). New: two 24 s replays + 1.5 s settle each at 16×, one 3 s smoke at 16×, the boss tail (one fortress
build), the wall row (< 0.2 s). Required net ≤ −3.0 s on interleaved means, else ESCALATE (the replays are the lever: if they cost more
than ~3 s together, measure whether the cap on physics steps per frame or the settle is the cost before anything else).

## Risks

- The compiled layout behaves differently from the builder in `test_level_1_sequence.gd` (routes, cues, the Carrier's drones): it is the
  first full-level run of route ships. Mitigation: read failures as real findings; fix in production only where the layout path is wrong.
- `_build_sections()` cost: the first layout load is ~1.4 s cold (every enemy scene loads), ~0.09 s warm. Callers that build sections per
  test pay ~0.09 s each; accept (counted in the measurement).
- An empirical clear row fails (a ship's real overrun exceeds L8's bound, or rounds linger): that is the point of the row; report it, fix the
  route only if the layout is wrong (escalate if L8 is wrong).
- Leak: the director's waits on `_wait_tick` in the smoke row; the HUD added deferred to the root.

## Out of scope

t21's three Assault patterns, t22's determinism sweep, t23's mover deletion; any change to lint rules or templates; level 2.
