VERDICT: CHANGES_REQUESTED

# Review of t5 plan: the deterministic level clock

The plan follows epic §2.6 closely and its design is sound. It reuses t3's `AssaultFrame`, keeps the `_cancelled` / `_exit_tree()` seam, and uses `can_process()` on the waits, which is correct because `LevelDirector` is INHERIT in `level_1.tscn:31`, unlike the ALWAYS `Level1Director`. Four things need fixing before implementation:
- one clock rule is inconsistent and gives off-by-one ticks at 1/60,
- one boundary row cannot fail,
- one requirement (`physics_clock` on the level lasers) has no regression gate,
- the plan edits two helpers outside the sanctioned list.

It also needs a gate-time estimate and an explicit list of four unsanctioned tests whose timing changes.

## Required changes

### 1. Wave triggers and DURATION ends need the same `<= 1e-6` rule as everything else
- **Files checked:** `wave_manager.gd:56-67`, `level_director.gd:55-61`, `level_1_director.gd:162-176`.
- **The plan:** delayed spawns, waits and the ray are "over at `x <= 1e-6`". Wave triggers keep `_time_elapsed >= wave.trigger` ("waves trigger as today"), and so do `_section_elapsed >= s.duration` and the Level1Director schedule.
- **What happens at the real step of 1/60** (computed in double, as Godot does):

  | Ticks | Summed time | `>=` trigger? |
  |---|---|---|
  | 30 | 0.49999999999999994 | false (0.5) |
  | 90 | 1.4999999999999996 | false (1.5) |
  | 120 | 1.9999999999999978 | false (2.0) |
  | 60 | 1.0000000000000013 | true (1.0) |

  So a wave at 0.5 fires on tick 31, but a wave at 0.0 with `.delay(0.5)` spawns on tick 30, because the pending list uses the epsilon. Two spawns at the same nominal time land on different ticks depending on how they were written.
- **Why it matters later:** this is a trap for t8's L9 (built on `lethal_window()` with the epsilon rule), t20a's equivalence check and t22. It also makes row 5's "equal to the hand-computed ticks" ambiguous.
- **Fix:**
  - Use `trigger - _time_elapsed <= 1e-6` for wave triggers, the same form for the DURATION end, and the same form for the Level1Director schedule.
  - Have row 5 / row 7 compute expected ticks with the same summed-delta rule, not `round(t * 60)`.
- **Existing callers are unaffected:** `advance(0.0)` and `advance(1.0)` against triggers 0.0 / 1.0 give the same result (`test_wave_squads.gd:100-101`).

### 2. Row 2's overshoot boundary cannot fail
- **The row:** trigger 0.49 with delay 0.25 at dt 1/64. The trigger tick is 32 (0.5).
- **With the overshoot rule:** `time_left` = 0.24. After 15 ticks it is 0.005625; after 16 ticks it is −0.01, so the spawn is on tick 48.
- **Without it:** `time_left` = 0.25, which is exactly 0 after 16 ticks, so the spawn is also on tick 48.
- **Result:** the row passes with or without the overshoot rule.
- **Fix:** use a delay the rule separates, e.g. trigger 0.49 with delay 0.255.
  - With the rule: 0.245 needs 16 ticks, so tick 48 (first tick ≥ 0.745).
  - Without it: 0.255 needs 17 ticks, so tick 49.

### 3. `physics_clock` (and the 128 mask) on the level lasers is not gated
- **The gap:** row 11 shows a director column and `Laser0` hurt the player and not the enemy or asteroid. A timer-driven ray passes that too, so the row does not catch a missing `physics_clock`. Row 9 uses a ray the test builds itself.
- **What could regress unseen:** dropping `physics_clock = true` from `_spawn_laser_columns()`, or from any of the 12 rays in `laser_wall.tscn`.
- **Fix:**
  - Add a scene-state sweep over `laser_wall.tscn`, in the shape of `test_level1_laser_columns.gd:200-213`: all 12 rays have `physics_clock == true` and `hit_mask_override == 128` (count asserted as 12).
  - Add an assertion that the director's spawned columns have `physics_clock` and `hit_mask_override == 128`. `test_the_directors_columns_opt_in` (`:179`) shows how to get them.
  - Once that sweep exists, row 11 can override the instance's `warn_duration` to 0 (see item 5).

### 4. Helper edits outside the sanctioned list
- **The edits:** the plan changes `tests/helpers/level1_slice_replay.gd:317` and `tests/helpers/level1_column_replay_worker.gd:155` (`wm.set_process(false)` → `wm.load_section([])`).
- **Why that is a problem:** neither line calls `_wm._process`, and neither file is one of the three wall-clock files. The task says "anything more -> ESCALATE".
- **Fix:** drop the edits.
  - After the change, `set_process(false)` is a harmless no-op on a node with no `_process`. Both files still compile.
  - No gate step runs `run()` or the column worker (checked: nothing in `tests/` calls `run(`), and t20b deletes them.
  - Record in DECISIONS that their "stop triggering" line is now stale. If you want the edit anyway, get it sanctioned first.

### 5. Gate time: no estimate, and the rows as written risk the allotment
- **The problem:** the plan has no per-row budget against the 0.9 s allotment (hard limit 1.35 s).
- **My rough estimate of the real-physics rows at the stated parameters** (game seconds ÷ multiplier, before setup costs):

  | Row | Speed | Game time | Real time |
  |---|---|---|---|
  | 5 | 4× | ≈ 1 s | ≈ 0.25 s |
  | 6 (two variants) | 16× | ≈ 2.3 s + 2.7 s | ≈ 0.31 s |
  | 7 | 4× + 16× | — | ≈ 0.15 s |
  | 9 (warn 0.3, active 0.4, to the dissolve tick ≈ 1.26 s) | 4× + 16× | ≈ 1.26 s | ≈ 0.4 s |
  | 11 (`Laser0` keeps the scene's 3.0 s warn, lethal ≈ 3.56 s) | 16× | ≈ 3.56 s | ≈ 0.23 s |

  That is about 1.3–1.4 s total, over the allotment.
- **Fix:**
  - Add the budget table.
  - In row 11, set `warn_duration = 0` on the `Laser0` instance before `add_child()`; the scene value is covered by item 3's sweep.
  - Shorten row 9's warn / active, e.g. warn 0.1 and active 0.1; the row asserts tick equality, not span lengths.
  - Keep row 5's section to under 1 s of game time.

### 6. Four unsanctioned gates now need a physics tick inside 4 idle frames
- **The tests:** each loads a section, then `for i in 4: await get_tree().process_frame`, then asserts the WaveManager spawn arrived.
  - `test_turret_group.gd:548-550`
  - `test_laser_fence.gd:631-633`
  - `test_laser_tender.gd:877-879`
  - `test_twin_laser_drones.gd:1035-1037`
- **Why they are not in the plan:** today an idle frame triggers the wave. After the change only a physics tick does. The plan's Risks section lists only `test_level_1_sequence.gd`.
- **Margin:** at the README's ≈ 6.9 ms headless idle frame, 4 frames ≈ 27 ms of real time against a 16.7 ms tick at 1×. That is likely at least one tick, but the margin is only about 1.6 ticks. TurretGroup and TwinLaserPairSpawn then spawn through a deferred call, which is flushed in that same tick.
- **Fix:** list these four tests in Risks and run each several times (e.g. 10×) after the change. Since they are not sanctioned, any red run means `Result: ESCALATE`, not a test edit.

### 7. Row 4's Level1Director check is vacuous with the `set_script` trick
- **The problem:** a script attached after the node is in the tree never gets the READY-time auto-enable of `_process` / `_physics_process` (`test_spawn_camera_pan.gd:81-88` relies on exactly that). So `is_processing() == false` holds for Level1Director whether or not `_process` was removed.
- **Fix:** for all three scripts (`WaveManager`, `LevelDirector`, `level_1_director.gd`), assert that `get_script_method_list()` contains no `_process`. Keep the live-node "5 idle frames advance nothing" check for `WaveManager` and `LevelDirector`, which are real `.new()` nodes.

## Minor (fix in the plan text; no new review needed)

- **ENEMIES_CLEARED timeout with entries still pending.** The plan frees the container and breaks, but leaves `_pending` alone, so the leftover spawns into the next section. Say so explicitly and log it, or drop the pending entries on timeout. The epic only says "the timeout still ends the wait".
- **`_spawn_ship()` called directly with no seed key** (`test_wave_squads.gd:168`): state that a missing or 0 seed writes nothing.
- **Seed index in `TurretGroup.spawn_members()`** (`turret_group.gd:84-111`): the loop runs over every child and skips non-slots, so `i` must be a slot counter, not the child index.
- **Row 6 needs a camera.** Today `_spawn_ship` with no camera spawns nothing (`wave_manager.gd:178-181`, a rule the plan keeps), so without one the "pending ship" never appears.
- **One-tick ordering quirk (no action needed in t5; t20b moves the events).**
  - At a DURATION boundary, `section_started` fires in `LevelDirector._physics_process`, so the WaveManager (earlier sibling) first advances the new section on the next tick, while Level1Director (later sibling) advances its own clock in the same tick.
  - At an ENEMIES_CLEARED boundary, both advance in the same tick, because the wait resumes on `physics_frame` before any node runs.
  - Level1Director's schedule is therefore one tick ahead of WaveManager after a DURATION boundary only. It is deterministic, and row 8 compares against a control. Note it in DECISIONS for t20b.
- **Pre-existing ScoreTracker issue, not t5's to fix:** a pending spawn carried over a DURATION boundary still emits `enemy_spawned` with the previous section's wave index into the freshly cleared tally (`score_tracker.gd` `section_loaded`).
- **Accepted deviation:** not rewiring the six pan-subtracting entities is fine. §2.6 says they "keep doing so". Their shake-free `EnemyWorld.view_rect()` (t3, `arena_camera.gd:107-115`) agrees with `spawn_position()`, and the plan logs it in DECISIONS.

## Checked and fine

- **WaveManager hand callers:** `_wm._process` callers are exactly `test_wave_squads.gd`, `test_fighter_squad.gd:76`, `test_fighter_reactions.gd:96`, `test_wave_builder_formations.gd:79`, `test_spawn_camera_pan.gd:50,73`, plus the comment in `test_enemy_path_mover.gd:18`. All are synchronous; stamped seeds are overwritten where those tests set `rng.seed` after spawning.
- **Rows already on physics or wait-until timing:** `test_bomber.gd:804-830` (physics frames; the seed set in `child_entered_tree` runs after the stamp), `test_boss_reinforcements.gd:433-470` and `test_fortress_reinforcements.gd:370-410`.
- **`test_level_1_sequence.gd`:** delays and staggers are zeroed and there is no camera, so nothing is ever pending. 600 / 1200 idle frames ≈ 4 / 8 s of real time.
- **The three wall-clock files:** `test_level_director_polling.gd` test 3 (`:85-104`) needs physics-frame awaits for its 100 polls to resume, which counts as sanctioned "clock driving". `test_station_assault_section.gd:96-159` budgets still hold (the 0.3 s timeout now advances at ≈ 0.5 s, against a 1.8 s wait).
- **Default rays are unchanged:** `test_level1_laser_columns.gd` and `test_enemy_module.gd:177-190` drive default rays through `_on_animation_finished()`. Since `physics_clock` defaults to false, this is bit-identical. Director columns with warn 0 / active 0 in `:179` are freed at once.
- **Open Space stays bit-identical:** `EncounterDirector._spawn_instance()` (`encounter_director.gd:627-641`) stamps `Brain` / `TwinLaserPairSpawn` only, never a root `TurretGroup.rng_seed`, so the hub keeps seed 0.
- **Root `rng_seed` properties the stamp will reach:** `Minefield` and `TwinLaserPairSpawn` (which forwards `rng_seed + i`). Every brained enemy scene names its brain `Brain`.
- **Turret seeds:** `TurretMount.setup()` (`turret_mount.gd:88-98`) draws its scan offset and direction from the brain's rng, which `DefenseTurret._build_mounts()` (`:137-150`) passes in. So seeding the member's brain is enough for row 12.
- **`lethal_window()`:** the formula matches `laser_ray.gd:182-225` (init plays inside the warn wait). The lengths come from the `SpriteFrames` sub-resource in `laser_ray.tscn:118-237` (speed 5.0, no `speed_scale` override), which agrees with `ray_timing()`.
- **`set_physics_process(physics_clock)` in `_ready()`** correctly overrides the READY-time auto-enable.

## Round 2

VERDICT: APPROVED

I re-checked all seven required changes against the code at `HEAD` and against the revision text (`3-plan.md:131-154`). Each one is addressed. The epsilon rule breaks no existing row. Four minor points for the implementer follow; none needs another review.

### Required changes from round 1

1. **One clock rule (`3-plan.md:133-136`): addressed.**
   - The DURATION end (`level_director.gd` `_process`, `>= s.duration`), the Level1Director drain (`level_1_director.gd` `_process`, `>= event["time"]`) and the wave trigger now all use the same `x - elapsed <= 1e-6` rule as the pending list. The overshoot term `delay - (_time_elapsed - trigger)` therefore lands on the same tick as a direct `trigger + delay`, to within about 1e-15, which the 1e-6 window covers.
   - **Can the rule break a row that asserts a wave does *not* fire at an exact time?** A wave would have to be asked about a time within 1e-6 *below* its trigger, and nothing does that.
     - Every hand caller passes 0.0 or a whole second: `test_wave_squads.gd:58-156` (`advance(0.0)`, then `advance(1.0)` against triggers 0.0 / 1.0 at `:100-101`), `test_fighter_squad.gd:76`, `test_fighter_reactions.gd:96`, `test_wave_builder_formations.gd:79`, `test_spawn_camera_pan.gd:50,73`.
     - Every other `WaveManager` / `LevelDirector` user runs on real frames and asserts no tick-exact non-trigger: `test_station_assault_section.gd`, `test_level1_fortress_section.gd`, `test_level_1_sequence.gd`, `test_level_director_polling.gd`, the four rows of item 6, `test_bomber.gd`, and the two reinforcement files.
     - No test drives Level1Director's `_process` by hand. `test_level1_laser_columns.gd:22,66` only calls the pure `_build_schedules()`.
   - New row 1 (`3-plan.md:89`, dt 1/64, exact) still separates tick 32 from tick 31: 31/64 = 0.484375, far outside the epsilon.
2. **Row 2's boundary (`:137`): addressed.**
   - The trigger at 0.49 fires on tick 32. The subtraction 0.5 − 0.49 is exact by Sterbenz's lemma, so `time_left` = 0.26 − 0.010000000000000009 ≈ 0.25, which 16 exact 1/64 decrements bring to within about 1e-17 of 0. So the spawn is on tick 48 with the rule.
   - Without the rule, 0.26 needs ⌈16.64⌉ = 17 ticks, so tick 49. The row can fail.
3. **Level-laser config gate (`:138-140`): addressed.**
   - A `get_state()` sweep with the count asserted as 12, plus an assertion on the spawned column. That catches a dropped `physics_clock` or a dropped mask, which row 11 alone could not.
   - `laser_wall.tscn` is used only by `level_1.tscn` and tests, so the race is untouched.
4. **No helper edits (`:141-142`): addressed.**
   - Re-checked: nothing in `tests/` instantiates `level1_slice_replay.gd` or calls `run(`. Tests read only its static data helpers: `section`, `warm_start`, `lit_seconds`, `placed`, `ray_timing`, `wall_placement`.
   - `level1_slice_replay.gd:317`'s `set_process(false)` is a stale no-op. The plan says DECISIONS will record it.
5. **Gate-time budget (`:143-146`): addressed, with the caveat in minor point A.**
6. **The four unsanctioned 4-idle-frame rows (`:147-149`): addressed.**
   - Running each 10× with ESCALATE on any red run is the right response.
   - Supporting fact: a headless idle frame is paced by the engine's low-processor sleep (≈ 6.84 ms, `tests/README.md:684`), not by CPU speed. A faster machine therefore does not shrink the four-frame window, so the measured margin of about 1.6 ticks does not depend on the machine.
   - In all four files the row runs at 1× and outside the `_SPEEDUP` helpers: `test_turret_group.gd:548`, `test_laser_fence.gd:631`, `test_laser_tender.gd:877`, `test_twin_laser_drones.gd:1035`.
7. **Row 4 (`:150-151`): addressed.**
   - `get_script_method_list()` is not vacuous. Re-adding `_process` to any of the three scripts fails it.
   - The live idle check stays on the two real nodes.

The round-1 minor points are all answered (`:152-154`).
- `test_level1_fortress_section.gd` row (b) asserts `_container.get_child_count() == 0` after the timeout, which a kept pending list could in principle break. It is safe: `station_assault` has no `.delay()` (`level_1_director.gd:322-335`, one wave at 0.0).
- The plan says DECISIONS will record keeping the pending list on timeout.

### Minor (no new review needed)

- **A. The budget is planned above the allotment.**
  - The plan's own sum is ≈ 1.05 s before setup (`:145`), against the 0.9 s allotment. The 8× fallback saves only ≈ 0.22 s. Once the setup cost of the fixtures is added (`laser_wall.tscn`, a big asteroid, the harness), the result is likely still over 0.9 s, though under the epic's hard limit of allotment × 1.5 = 1.35 s (`cmug256uq0059m52wv34kmb52/3-plan.md:1052-1055`).
  - Row 6 is the largest item (≈ 0.33 s), and its numbers carry no meaning:
    - A 0.5 s delay still separates the fixed build (section 1 starts after the spawn is freed) from the broken one (it starts at ≈ 0.2 s).
    - A timeout of about 0.8 s still proves the timeout counts physics time and ends the wait on the exact tick.
  - Shrinking row 6 recovers ≈ 0.2 s with no loss of coverage. Do that before moving rows to 8×.
  - Record the measured delta either way. Only a delta above 1.35 s is an ESCALATE.
- **B. The empty-container branch of the clear-wait must count its tick.**
  - The branch "container empty, only pending spawns left → wait one tick" (`3-plan.md:43-45`) must also do `elapsed += get_physics_process_delta_time()`. Otherwise the timeout stops counting while a spawn is pending, and starts only after the spawn appears.
  - Row 6's timeout variant catches the omission: with a 2.0 s delay and a 2.5 s timeout, the broken build would advance at ≈ 4.7 s instead of 2.7 s. Spell it out in the plan anyway.
- **C. Hand-ticked rows must switch off the rig's own physics processing.**
  - A `WaveManager` in the tree now advances on every real physics tick, and so does a `physics_clock` ray. A hand-ticked row (1, 2, 3, 8, 12) that awaits anything would count time twice.
  - The rows must call `set_physics_process(false)` on those nodes. Row 4's text implies it, and the implementation of the hand rows in progress already does it (`test_level_clock.gd:124`). State it once in the test-plan header.
- **D. One-tick DURATION offset.** The Level1Director-vs-WaveManager offset after a DURATION boundary (round-1 minor) is now *exact* under the shared epsilon rule, so t20a / t22 can rely on it. The DECISIONS entry for t20b should give the direction: Level1Director is one tick ahead.
