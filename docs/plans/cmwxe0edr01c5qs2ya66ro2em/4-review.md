VERDICT: CHANGES_REQUESTED

# Review: Ph12 t1, win back ≥ 8 s of GUT time (`3-plan.md`)

I read both plan files and checked the code itself: the working-tree diff (the measured A1–A4 experiment) against `git show HEAD:<path>`
for all four production files, every caller of the changed members, and the clock helpers and real-physics rows of the rule-1 candidates.
I also ran three small headless Godot 4.6.3 checks in a scratch project under `/tmp`. They touched no project file and did not run the suite.

The production half is sound, and A1–A4 are bit-identical for every real caller. Two problems block approval. First, one rule-1 conversion
as written widens a bound, which the acceptance criteria forbid. Second, the differential run in §C.2 cannot detect a failure in one of
the four changes it is meant to prove. Both fixes are small plan edits.

## Blocking

### B1. `test_sniper.gd`: `_LIVE_SPEEDUP` also scales a frame cap, so 8 → 16 widens a bound
`tests/integration/test_sniper.gd:1735`:
`while brain.phase != SniperBrain.Phase.AIM and frames < 60 * _LIVE_SPEEDUP * 14:`, with `await wait_physics_frames(8)` and
`frames += 8`. `frames` counts **physics** frames, so this cap is 6720 ticks (112 game s) at 8× and 13440 ticks (224 game s) at 16×. The
`assert_eq(brain.phase, AIM)` that follows would then pass for a sniper that needs 112–224 s. That is a doubled tick count / bound, which
the acceptance criterion "No tick count, duration, … bound … changed" forbids. §B describes this file as a one-constant change.

None of the four audit points catches this. I grepped every use of the speed-up constant in all 16 candidate files. The only use outside
the three `Engine.* =` assignments is this one (`test_mine_layer.gd`'s `_scale_clock(speedup := _SPEEDUP)` is just the helper's default).

**Required:**
- Add an audit point 0: "every use of the constant outside the three `Engine` assignments keeps its tick count".
- For `test_sniper.gd`, do one of these:
  - pin the cap at its current tick count (`60 * 8 * 14`), recorded as the one non-constant test edit; the plan's "no test edited
    beyond the clock constants" needs that exception written in;
  - or leave the file at 8× (0.42 s).

### B2. The differential cannot see the change it most needs to prove (A4's `_try_open_burst` reorder), and nothing shows it can fail
§C.2 hashes position, velocity, rotation, phase and role / pass / hold state per tick. The reorder in
`assault/scenes/enemies/fighter/fighter_brain.gd:1565-1571` (working tree) only gates **burst opening**. An AIMED burst changes
`_since_burst`, `_telegraph_left`, `_leg_a_open` / `_leg_b_open`, `weapon_mode`, the StateLight and the rounds fired, but not motion.
`_hold_nose()` only moves the nose for FORWARD bursts. So a REAR that wrongly fired an AIMED burst could leave every hashed field
unchanged, at least for some ticks. The sweep already records every round it returns to the pools (`test_fighter_squad.gd` header), so
adding shots is cheap.

**Required:**
- Add to the per-tick hash: `is_bursting()`, `_telegraph_left`, `_since_burst`, both leg flags, `weapon_mode`, and the rounds acquired
  that tick.
- **A/A control:** run HEAD twice and get identical digests. Otherwise a non-zero result could be noise. CLAUDE.md notes that a
  hand-ticked `move_and_slide()` moves by the idle delta. The sweep and the probe overwrite position, but post-slide `velocity` is
  hashed.
- **Negative control:** one deliberate perturbation must produce mismatches, for example the REAR test removed, or
  `_SLIDE_CHAIN_TIMES[0] = 1e-6`. Record the mismatch count.

The task asks for proof that can fail. Ph8 t1's differential never showed that, and this one should.

## Should fix

### S1. The reorder claim for outside-the-tree boards is not true as written
§A4 says that with an outside member present and freed, "the drop happens at the brain's next board read in the same tick instead
(nothing between the two points reads a role)". That is not guaranteed. `tick()` (`fighter_brain.gd:308-341`) calls `_tick_weapons()`
**before** the phase tick. Phases whose tick does not read the board, plus a tick with no `_has_request`, run no further read that tick.
The prune then moves into another member's tick, after this fighter's mover has stepped. `_reassign()` sorts by `global_position`
(`squad_controller.gd:216`, `_closer_to_hint`), so the roles can differ.

No shipped caller or test has such a board: Fighter, Gatling and SwarmDrone all join in `_ready()`, and so does every `sector_hub.gd`
spawn. So the change is bit-identical in practice. The text should say exactly that ("identical while no outside member is on the
board, which is every caller"), and the code comment / DECISIONS should state that the reorder depends on A1's in-tree contract. §Risks
already says so; §Design contradicts it.

### S2. A1's invariant has a second (theoretical) hole: blocked signals. Record it.
I checked old against new `SquadController` headless, with a board of 4 and each removal route below. The resulting member count and
roles were identical for:
- `free()` in the tree,
- the parent freed,
- `remove_child` then `free`,
- `replace_by` then `free`,
- a member joined outside the tree and then freed (the `_outside` path).

The invariant breaks if a member calls `set_block_signals(true)` before it is freed: old count 2, new count 3, a stale entry. It would
also break if the `tree_exiting -> leave` connection were disconnected. No project code does either: `grep` finds no
`set_block_signals`, and the only `tree_exiting.disconnect` is `support_ship_brain.gd:409`, which disconnects its own callback.
Put both conditions in the class doc comment beside the `_outside` rule.

### S3. §C.1 mixes the rule-4 proof with the clock change
C.1 compares the unchanged tree with the **final** tree, which holds A1–A4 and the 16× clocks together. Some converted files have both
hand-ticked rows and real-physics rows. A line that was stable across two 8× runs but legitimately moves at 16× would be flagged, and a
production-caused change in such a line could be put down to the clock. The build sequence already does A1–A4 before rule 1. Take one
full-output capture right after step 2 (A1–A4 only, clocks unchanged) and use HEAD-vs-that as the rule-4 printed-figure proof. Judge
the clock change separately against the bounds.

### S4. Docs that go stale
- `docs/architecture/modules/global.md:520` says membership is "pruned on every read". After A1 that is false; add it to §D.
- The converted files' prose still says 8×. Examples:
  - `test_level1_drone_exit.gd:18`
  - `test_space_fortress.gd:5, 295, 330`
  - `test_sector_hub_patrol.gd:781, 818`
  - `test_fighter.gd:2206`
  - `test_sniper.gd:1707`
  - `test_hijack_pulse.gd:12, 117, 1346`
  - `test_seeking_ordnance.gd:15, 107`
  - `test_missile_corvette.gd:11, 271`
  - `test_minefield.gd:6, 510`
  - `test_mine_layer.gd:5, 240, 1376`
  - `test_twin_laser_drones.gd:7, 928`
  - `test_laser_tender.gd:14, 765`
  - `test_fortress_weapons.gd:786`
  - `test_turret_group.gd:634`
  - `test_armor_query.gd:42`
  - `test_fortress_incoming_damage_paths.gd:21`

  "One-line reason comment" should become "update the file's clock prose".

## Minor

- **M1. Assert-count stability (AC: counts unchanged).** Some scaled rows assert inside a loop over a real-physics outcome:
  - `test_fortress_weapons.gd:842` (`for e in hits:`, inside the 16×-candidate spoke/ring row at `:830`);
  - `test_hijack_pulse.gd:1493` (`for d in received:`).

  At 16× the outcome may legitimately change the number of asserts. Add "per-file assert count identical before / after" to audit
  point 4, so that a count drift is found per file rather than in the suite total.
- **M2. The permanent A1 boundary row is deferred.** It is justified, since the counts must not change. Note, though, that the
  outside-member prune path was untested in HEAD as well: every `test_squad_controller.gd` fixture is in the tree. After this task it is
  dead in production and covered only by a throw-away run. Name the follow-up in DECISIONS (and the README), with the test it should add,
  so it is not lost.
- **M3. Temporary differential test.** If any `--import` / editor step runs while it sits in `tests/`, delete its generated `.gd.uid` too.
  Make sure neither file is committed; `test_suite_integrity.gd` and the UID gate would see a leftover.
- **M4. Style.** `fighter_brain.gd:1862-1866`: `elif not lead_in:` after an `if lead_in:` block is just `else:`. It is equivalent, so
  either way is fine.

## Verified, no change needed

- **A1** (`global/enemy_ai/squad_controller.gd:58-68, 81, 189-203`):
  - All three shipped joiners call `join()` from `_ready()`, inside the tree: `fighter.gd:49`, `gatling_interceptor.gd:45`,
    `swarm_drone.gd:41`.
  - The boards come from `wave_manager.gd:244`, `sector_hub.gd:263-296`, `carrier_hangars.gd:280` and `boss_reinforcements.gd:368`.
    Each sets `squad` before `add_child`.
  - Test joiners (`test_swarm_drone.gd:606, 665`, `test_squad_controller.gd`) add the member to the tree first.
  - `role_changed` has no production listener, so prune timing has no side effects beyond board state.
  - Re-join after an explicit `leave()` keeps the original connection. A `_outside` entry is cleared by `leave()` and by the scan.
- **A2** (`enemy_world.gd:33-81`): one `arena()` lookup into a local, the same `has_method`, the same dynamic call. Identical.
- **A3** (`target_info.gd:25-31`): headless, 400 random add / remove / `move_child` / reparent / group states gave 0 mismatches between
  `get_first_node_in_group(&"player")` and `get_nodes_in_group(&"player")[0]`. `as Node2D` and `TargetInfo.of(null)` behave as before.
- **A4, slide chain** (`fighter_brain.gd:157, 1509-1512, 1825-1835`):
  - `_SLIDE_CHAIN_TIMES` is declared after `_SLIDE_TIMES`, so static initialisation order is right.
  - `predicted_track()` with `times[0] = 0.0` evaluates, branch for branch, the same expression as `predicted_position(0.0)`: the path
    index, the TURN arc (`omega*0.0 - PI/2 == -PI/2`), and the straight / stop branches.
  - The segment pairs are unchanged.
- **A4, the two hoists** (`fighter_brain.gd:1862-1866, 1870-1879, 1897-1908`):
  - The `squad_priority()` hoist is safe even under the old eager scan: a second call finds nothing new.
  - The `nows` hoist is exact: `distance_to` gives a float32 value, `PackedFloat64Array` stores it exactly, and no position moves
    between the speed steps.
- **No hidden callers:** nothing outside the two files references `_closest_on_horizon`, `_slide_aside`, `_try_open_burst`,
  `_SLIDE_TIMES` or `SquadController._prune`. There is no `FighterBrain` subclass and no GUT double of any changed class.
- **Rule 1 spot-checks:**
  - `test_level1_drone_exit.gd`: its tolerance is counted in physics ticks; 8.62 s against a 10.0 s bound; `_MIN_RUN_SECONDS` still
    covers the 0.8 s spawn timers, because the stop also requires all spawned.
  - `test_space_fortress.gd`: only rows 2–3 call `_scale_clock()` (`:298, :333`), and they wait on physics-frame counts. Its
    `wait_seconds(0.25)` rows (`:624, :676`) run at 1× and are unaffected.
  - `test_hijack_pulse.gd`: the scaled rows (`:1360, 1413, 1458, 1584`) assert tick counts. Its "TELEGRAPH within 3 ticks of
    `queue_free`" row is safe because I confirmed headless that, at 16×, the delete queue is flushed after one **physics** frame.
  - `test_seeking_ordnance.gd`, `test_minefield.gd` and `test_mine_layer.gd`: their seconds-to-frames helpers read `_saved_ticks`.
  - `level1_slice_replay.gd`: counts physics delta.
- **Acceptance criteria coverage:**
  - The two-run mean, the counts, rule 4 and the measurements in the README, the phase projection
    (225.2 + 18.4 − freed), leaks, `verify.sh` and the ESCALATE path are all in §D and in build steps 4–5.
  - The one criterion at risk is "no bound changed" (B1).

# Round 2
VERDICT: APPROVED

I read `3-plan.md` (Revisions 2 and 3) and `1-context.md`. I re-checked the working-tree diff of all four production files against
`git show HEAD:<path>`, along with their callers. I waited for the v3 differential to print `DONE` and compared every `.diff` myself
(md5 and line by line). I also checked that `d_old` matches HEAD, that `d_new` matches the working tree, and that `d_neg` differs from
`d_new` only by the REAR test. On top of that I ran two perturbation runs of my own in scratch copies (`/tmp/rv2/p_chain`, `/tmp/rv2/p_nows`,
with `test_fighter_squad.gd` run alone at `--fixed-fps 60`).

Every round-1 finding is addressed. The production half is bit-identical for every real caller, and the differential can fail. I found
no blocking problem. Four points should be fixed during implementation; each is small and concrete.

## Blocking

None.

## Should fix

### S1. `test_hijack_pulse.gd` at 16× reverses a recorded decision, and the audit as written cannot see its risk
- `tests/README.md:666` (Ph10 t1) records `test_hijack_pulse.gd` as "green and 0.8 s faster, left at 8× (its real-line-of-sight rows are
  not worth that)". Plan §B (`3-plan.md:85`) converts it without mentioning that decision.
- The concrete risk is row 22b, `test_a_still_player_loses_one_18_point_blast_on_real_physics` (`test_hijack_pulse.gd:1457`, scaled at
  `:1458`).
  - Three blasts land within 3 ticks (`:1491`, "so the i-frames decide"), and HP must drop by exactly 18 (`:1495`).
  - The i-frames are `PlayerBase._invincibility_timer` (`global/entities/player_base.gd:118-121`, read at `:152`). That is a default
    `Timer`, which runs on idle frames.
  - An idle `Timer` subtracts the whole idle delta, including the ticks before the hit. So the i-frames end early in physics time
    whenever **one** idle frame of ≥ 0.5 game-s falls between blast 1 and blast 3. A second blast then lands and HP drops by 36.
  - At 16× that takes a real frame of ≥ 31 ms; at 8× it takes ≥ 62 ms.
- Audit point 1 judges against the *nominal* 16× idle frame (≈ 0.26 s < 0.5 s), so it passes the row. Point 3 covers only awaited
  timers. The under-load rounds (8 busy loops on this 8-core box) may not reach the harness's worst frame.
- Do one of the following:
  - keep the file at 8×, which leaves ≈ 7.3 s of rule-1 potential plus ≈ 6 s of rule 4, still above the 10 s target;
  - or record the largest idle delta seen in that row across the robustness rounds, including the loaded ones. Convert only if it stays
    well under 0.5 s, and say in the README why the Ph10 t1 judgement no longer holds.
- Either way, widen audit points 1 / 3: an idle-processed `Timer` / tween / animation whose window decides a scaled row's outcome is
  judged against the worst idle frame the rounds observe, not the nominal one. I swept the other 15 candidates' scaled rows for the
  same pattern:
  - `test_seeking_ordnance.gd:778`: its two blasts are 1 s apart and the second is shield-absorbed.
  - `test_fortress_weapons.gd:788`: it counts the beams' own `target_hit`, not player HP.
  - The rest touch no player i-frames.

  22b is the only row of this kind.

### S2. The final capture has no identity check for hand-ticked lines in the converted files
- §C.1 (`3-plan.md:118-123`) compares HEAD with A1–A4 *before* the clocks change, and then says the converted files are "judged
  separately, per file, against their unchanged bounds".
- Several converted files print figures from **hand-ticked** rows or memoised probes, which the clock must not move. Print lines per
  file: `test_laser_tender.gd` 18, `test_hijack_pulse.gd` 11, `test_twin_laser_drones.gd` 11, `test_mine_layer.gd` 10,
  `test_sector_hub_patrol.gd` 9, `test_sniper.gd` 4, `test_fortress_weapons.gd` 3, `test_missile_corvette.gd` 2,
  `test_level1_drone_exit.gd` 1.
- The acceptance criterion is "every figure the affected hand-ticked files print is identical before / after". So, in build step 4's
  final capture:
  - every line that was byte-identical across HEAD's two runs **and** is printed by a non-scaled row must be byte-identical on the final
    tree;
  - only lines printed by scaled rows may move, each inside its bound.

### S3. Rule 4 must carry the differential protocol, and Revision 3 overstates `--fixed-fps`
- The lesson of v2 and v3 belongs in the README rule 4 text (§D, `3-plan.md:149`), not only in this plan. A hand-ticked digest that
  includes post-`move_and_slide()` state depends on the idle delta: `d_old_f8_1` against v2's idle-0.1333 run gives **166 of 168**
  sweep digests different, with **identical** printed figures. So a rule-4 differential must:
  - run the traced file alone;
  - pin the idle delta with `--fixed-fps`;
  - get A/A green before A/B;
  - carry a negative control.
- `3-plan.md:16` says that under `--fixed-fps N` "every idle frame is exactly `time_scale / N`". The run printed **0.1225** at N = 8, not
  0.125 (it is repeatable: A/A was identical). Record the observed values, not the formula.

### S4. Record the second negative control: the one the suite's own asserts miss
The REAR-removal negative is real, but the suite catches it by itself (2 tests red in both `d_neg` runs). The A4 give-way changes need
evidence that the *differential* catches what the asserts do not. My two runs, against `d_new_f60_1`:

| Perturbation | Tests | Printed figures | Sweep digests differing | `_run()` digests differing |
|---|---|---|---|---|
| `_SLIDE_CHAIN_TIMES := _SLIDE_TIMES` (the chain's leading 0.0 dropped) | all 17 green | changed: open_space 69.3 → 67.1 px, assault 67.4 → 68.1 px | 107 / 168 | 3 / 22 |
| `nows.append(0.0)` | 1 red | — | 163 / 168 | 19 / 22 |

Cite these (or re-run them) in DECISIONS. Together they show the proof fails on the slide chain and on the hoisted `nows`, not only on
the reorder.

## Minor

- **M1.** Ph10 t1's paragraph (`tests/README.md:666`) lists ten of today's candidates as "no faster" at 16×:
  - `test_missile_corvette.gd`, `test_seeking_ordnance.gd`, `test_mine_layer.gd`, `test_minefield.gd`, `test_twin_laser_drones.gd`;
  - `test_laser_tender.gd`, `test_level1_drone_exit.gd`, `test_armor_query.gd`, `test_sector_hub_patrol.gd`, `test_turret_group.gd`.

  Eight of them have not changed since (git log). `test_armor_query.gd` and `test_fortress_incoming_damage_paths.gd` changed only in the
  2026-11-24 station retirement. The new table contradicts the old record (`test_missile_corvette.gd` 5.77 → 4.01 / 4.04 s). Add one
  sentence saying how this measurement differs: per file, alone, GUT `Time`, two runs.
- **M2.** "≈ 20 000 probe runs" (`3-plan.md`, Test plan): the 15 probe lines sum to 18 470 runs. Quote the measured number.
- **M3.** All 42 of the negative control's mismatching layouts are `open_space w5` (a W5 REAR in Assault is promoted, never sent on a dry
  pass). That is worth one clause in the record, so nobody reads 42 / 168 as weak coverage.

## Verified

- **Round 1:**
  - B1: point 0 added (`3-plan.md:91-94`). `60 * 8 * 14` is the only non-`Engine` use of a constant; I grepped all 16 files.
    `test_fighter.gd:2257`'s cap is a literal `60 * 6`.
  - B2: the hash now covers burst and weapon state plus pool counts (`/tmp/t1/tools/diff_instr2.js`), with A/A and negative controls.
  - S1: restated at `3-plan.md` §A4 and in the code comment (`fighter_brain.gd:1571-1573`).
  - S2: both holes are in the class doc (`squad_controller.gd:16-19`).
  - S3: build step 2.
  - S4: `global.md:520` and the clock prose.
  - M1: point 4. M2: §D. M3: `/tmp` only. M4: `else` (`fighter_brain.gd:1869`).
- **v3 differential** (`/tmp/t1/v3`, `DONE`):
  - `--fixed-fps 60`: A/A identical on both trees (`fbd67d98…` ×4). A/B 0 mismatches over 168 sweep + 22 `_run()` digests.
    Negative: 42 / 168 + 1 / 22.
  - `--fixed-fps 8` (idle 0.1225): A/A and A/B identical (`cdfc2c52…` ×4). Negative: 42 + 1.
  - Probes: 15 lines (12 distinct keys) plus the two boundary rows, identical in v2 ×4 and v3 ×2 (`50a7a1d6…`).
  - v2 at idle 0.133333: old run 1 equals new run 1 on all 168.
  - The sweep's printed figures were 69.3 / 109.3 / 0 and 67.4 / 121.9 / 7 in every run, including the gate-like idle.
  - The boundary rows can fail: with `_outside` never set, `out[1][0]` would read 3, and the assert fails.
- **A1** (`squad_controller.gd:66-75, 197-211`): identical for every real caller.
  - The only joiners are `fighter.gd:49`, `gatling_interceptor.gd:45` and `swarm_drone.gd:41`, all from `_ready()`; the test joiners add
    to the tree first.
  - No project code uses `set_block_signals`, a generic `get_connections()` disconnect, or a `tree_exiting.disconnect` other than
    `support_ship_brain.gd:409`'s own callback.
  - Re-join, explicit `leave()` and outside-then-inside are all conservative.
- **A2** (`enemy_world.gd:33-81`): the same `has_method`, the same provider, and `has_method` runs no script.
- **A3** (`target_info.gd:25-31`): the same `_update_group_order` and the same `nodes[0]`.
- **A4:**
  - `predicted_track([0.0, …])[0]` equals `predicted_position(0.0)` branch by branch (`fighter_brain.gd:1458-1506`; the
    `omega * 0.0 - PI / 2.0` and `v * 0.0` paths included).
  - The `nows` and `squad_priority()` hoists read only.
  - The reorder's skipped reads (`_squad()`, `member_count()` / `role_of()`, `_nose_on()`, `sprite_forward_angle_of()`) are pure under A1.
  - `tick()`'s order (`:308-341`) is as S1 says.
- **Rule 1:**
  - The other 15 files' scaled rows count physics ticks: `wait_physics_frames`, `physics_frame`, `_frames(n)`, or physics-process
    tickers (`test_minefield.gd:158-162`, `test_twin_laser_drones.gd`'s `_Sampler`).
  - `EngagementBudget.update(delta)` is physics delta.
  - The seconds → frames helpers read `_saved_ticks` (`test_minefield.gd:68`, `test_seeking_ordnance.gd:104`).
- **Records:** README rule 4 and its tables, the phase projection 225.2 + 18.4 − freed, DECISIONS `### Phase 12, built in t1` with the
  named follow-up row, and `global.md`. Together with leaks, `verify.sh` and the ESCALATE path, they cover every acceptance criterion.
  The sequence fits one session: about six full-suite-length runs plus the robustness rounds, and the differential is already done.
