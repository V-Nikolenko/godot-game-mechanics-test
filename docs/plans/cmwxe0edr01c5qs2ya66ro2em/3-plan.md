# Ph12 t1 — gate room: ≥ 8 s of GUT time back (target 10 s)

Context and every measurement: [`1-context.md`](1-context.md). Epic plan §2.15 (Ph12 owner choice 8: rule 4).

**Revision 2** (review round 1, `4-review.md`): B1 the sniper frame cap is pinned at its tick count and audit point 0 added; B2 the differential hashes the
burst / weapon state and the rounds fired, has an A/A control on both trees and a negative control, and runs each traced file **alone** (the earlier
full-suite pair showed the sweep's digest depends on suite context, §C.2); S1 the A4 reorder claim restated; S2 both holes of A1's invariant go in the class
doc; S3 a separate rule-4 printed-figure capture before the clocks change; S4 stale docs and every converted file's clock prose; M1 per-file assert counts;
M2 the boundary row named as a follow-up; M3 the differential runs in `/tmp` copies, never in `tests/`; M4 `else`.

**Revision 3** (no new review findings; evidence from running Revision 2's §C.2, before the round-2 review): the alone-run A/A control **failed on
both trees for the sweep** — the digest hashes the post-`move_and_slide()` `velocity`, and a hand-ticked `move_and_slide()` moves by the **idle
delta** (CLAUDE.md, Ph10), which in this CPU-bound file is the engine's clamp (8 steps × 1/60 = 0.133333 s) or a little above it depending on machine
load (0.135851, 0.145833 seen). Runs under the **same** idle delta agreed old against new on all 168 layouts (old run 1 = new run 1, both 0.133333);
the probes, the boundary rows and the sweep's printed figures were identical in all four runs. So §C.2 now pins the idle delta for the sweep with
Godot's `--fixed-fps N` command-line flag (no real-time sync: every idle frame is exactly `time_scale / N`) at two values, 60 and 8, and runs the
A/A, A/B and negative controls at each. The flag is used only by the throw-away differential, never by the gate.

**Implementation notes (round 2 `VERDICT: APPROVED`, its should-fix points taken in the build):** S1 `test_hijack_pulse.gd` **stays at 8×**
(Ph10 t1 left it there on purpose, and its real-physics blast row depends on the player's idle-frame i-frame `Timer`; audit point 1 is widened to
"no idle-time timer decides a scaled row's outcome"); S2 the final full-suite capture re-checks every printed line of the converted files' hand-ticked
rows (only lines of sped-up rows may move, inside their bounds); S3 rule 4's README text carries the differential protocol (alone, `--fixed-fps`,
A/A, A/B, negative) and quotes the observed idle deltas (0.016667 at 60, 0.1225 at 8); S4 the reviewer's second negative control (the slide chain's
leading 0.0 dropped: every test green, 107 / 168 sweep digests and the printed separations changed) is cited in DECISIONS.
**As built (deviation from §B):** the robustness rounds sent two more candidates back to 8×, as §B's rule requires: `test_level1_drone_exit.gd` (red once in 10
plain rounds: `WaveManager`'s idle-frame spawn timers against a 1.5 s margin, while a 16× idle frame may hold 128 steps = 2.13 game s) and
`test_seeking_ordnance.gd` (red 2 of 3 loaded rounds: the player's idle-frame i-frame `Timer`, the S1 mechanism). 13 files converted; the final set ran
130 / 130 alone and 78 / 78 under twelve busy loops. Result: 224.82 → 211.08 s (two-run means), −13.74 s.

## Problem

GUT is 224.82 s (two-run mean at the start of this task) of a 240 s ceiling, and Phase 12's remaining tasks are allotted 18.4 s, which would end the phase at
≈ 243 s. Nobody plays the test suite, but every later Dreadnought task (weapons, wake, ram, art) needs the room; the developer-facing goal is a suite that keeps
proving exactly what it proves today, ≥ 8 s faster, with no tick count, duration, grid, start set, bound or assertion touched.

## Design

Two levers, both inside the rules of `tests/README.md` → *Gate time*. Measured potential: rule 4 ≈ 5–6 s, rule 1 ≈ 8 s (summed standalone gains; a full-suite
run will not add them linearly, so the plan carries more than the 10 s target).

### A. Rule 4 — bit-identical production speed-ups (Ph8 t1 route)

Four changes, each identical by construction, then proven by printed figures and a differential run (§C).

**A1. `SquadController._prune()` scans only while a member that joined from outside a scene tree is on the board.** Today every board read (`role_of`,
`member_count`, `members`, `rear_index`, `rear_count`, `member_index`, `claim_side`, `release_lead`, `is_engaged`) runs a validity scan over all members:
9.1 scans per fighter tick in the sweep. The class doc already states why the scan exists: *"A member freed without ever entering a tree cannot fire
tree_exiting, so every read also prunes stale entries."* A member that joined **inside** a tree is dropped by `tree_exiting -> leave()` the moment it leaves
the tree (a node is always removed from the tree before it is freed, and `NOTIFICATION_PREDELETE` removes it from its parent, which emits `tree_exiting`), so
while it is on the board it is valid and the scan can never find it. New: `join()` records `member` in `_outside: Dictionary` when
`not member.is_inside_tree()`; `leave()` and the scan's own removal erase it; `_prune()` returns at once while `_outside` is empty and otherwise runs the
existing scan unchanged (conservative: an outside member that later entered the tree keeps the scan on until it leaves). Every shipped caller (`Fighter`,
`GatlingInterceptor`, `SwarmDrone`) joins from `_ready()`, i.e. inside the tree, so in the game and in every test the scan was a no-op that cost ≈ 0.5 µs a
call. The class doc comment is updated to say so and names **both** conditions the in-tree rule rests on (review S2): the member's signals are not blocked
(`set_block_signals(true)` before a free suppresses `tree_exiting`), and the `tree_exiting -> leave` connection `join()` makes is never disconnected by
anyone else. No project code does either (no `set_block_signals` anywhere; the only `tree_exiting.disconnect` is `support_ship_brain.gd`'s own callback);
a future caller that needs either joins from outside the tree or calls `leave()` itself. `docs/architecture/modules/global.md` (*"pruned on every read"*) is
corrected to match.

**A2. `EnemyWorld` getters look the provider up once.** `projectile_world_rect()`, `cull_rect()`, `view_rect()` and `movement_constraint()` call their
`has_*()` (an `arena()` group lookup + `has_method`) and then `arena()` again. New: one `arena(tree)` into a local, the same `has_method` test, the same
return. The group cannot change between the two lookups (single-threaded, no code runs between them), so the provider, and the result, is the same object.

**A3. `TargetInfo.player()` reads `tree.get_first_node_in_group(&"player")`** instead of `get_nodes_in_group(&"player")[0]`. Godot's
`SceneTree::get_first_node_in_group` and `get_nodes_in_group` both call `_update_group_order()` and read the same `nodes[0]`; the first only skips building an
array. Empty group → null → `TargetInfo.new()` as before.

**A4. `FighterBrain` give-way and burst gate:**
- `_slide_aside()`: the segment chain started with `mate.predicted_position(0.0)` and then sampled `mate.predicted_track(_SLIDE_TIMES)`. New: one call,
  `mate.predicted_track(_SLIDE_CHAIN_TIMES)` with `_SLIDE_CHAIN_TIMES` = `[0.0] + _SLIDE_TIMES` (static, built once); `prev = track[0]`, the loop runs
  `track[1..]`. `predicted_track(times, scale)[i] == predicted_position(times[i] * scale)` value for value (Ph8 t1's differential); with `times[0] == 0.0`
  every branch evaluates the same expression with `t == 0.0` (`0.0 * scale == 0.0`).
- `_slow_for_mates()`: `mate.squad_priority()` was evaluated twice for a lead-in mate (`>= 0` then `< mine`); now once into a local (a pure read: its
  `role_of()`'s `_prune()` finds nothing new between two calls). `_closest_on_horizon()` recomputed `pos.distance_to(mate)` ("now") for every one of up to six
  speed steps; it is computed once per mate in `_slow_for_mates()` into a `PackedFloat64Array` and passed in (nothing moves between the steps).
- `_try_open_burst()`: the cheap `open` test (phase, leg flags, `_nose_on()`) now runs before the REAR test (`pass_role == REAR or (_in_squad() and _role() ==
  REAR)`). Both are early returns of pure predicates, so the `or` of the two is order-independent; the only impure piece is `_prune()`, which A1 makes a strict
  no-op whenever no outside-the-tree member is on the board. **So the reorder is identical while no outside member is on the board, which is every caller**
  (all three join in `_ready()`). With an outside member present and freed it is *not* guaranteed identical (review S1): `tick()` runs `_tick_weapons()`
  before the phase tick, so the prune the skipped `_role()` would have done can move into another member's tick after this fighter's mover stepped, and
  `_reassign()` orders by position. The code comment beside the reorder and the DECISIONS line state that it depends on A1's in-tree contract.
- Style (review M4): `elif not lead_in:` after the `if lead_in:` block becomes `else:`.

Measured on the throw-away profile: brain 40.77 → ≈ 34.0 µs per fighter tick (−17 %); `test_fighter_squad.gd` alone 45.77 → 41.10 s with A1–A3 + the first two
A4 items, figures identical.

**Rejected (rule 4):** a precomputed corridor rect in `AssaultCorridorConstraint` (measured: no gain); caching `_squad()` / `_in_squad()` across a tick
(membership changes mid-tick: `enter_phase(DISENGAGE)` leaves the board); re-implementing `Geometry2D.get_closest_point_to_segment` in GDScript (the engine
works in float32, GDScript in double: not bit-identical); a bounding early-out in `_slide_aside()` (needs per-branch extents of `predicted_track()`: fragile
for ≈ 2 µs); per-run memo of the ram view probe (rule 2, 0.48 s; its runs share one world, so their independence would need its own proof);
`low_processor_mode_sleep_usec` (a behaviour change, Ph10 t1).

### B. Rule 1 — 16× on tick-paced files

Each file's clock constant goes 8 → 16 (`_SPEEDUP`, or `_LIVE_SPEEDUP` in `test_sniper.gd` / `test_fighter.gd`), with a one-line reason comment. Candidates
(green and faster in the trial, gain in GUT s): `test_missile_corvette.gd` 1.7, `test_hijack_pulse.gd` 1.35, `test_fortress_incoming_damage_paths.gd` 0.7,
`test_level1_drone_exit.gd` 0.6, `test_minefield.gd` 0.55, `test_twin_laser_drones.gd` 0.5, `test_seeking_ordnance.gd` 0.48, `test_sniper.gd` 0.42,
`test_space_fortress.gd` 0.4, `test_armor_query.gd` 0.35, `test_laser_tender.gd` 0.35, `test_fortress_weapons.gd` 0.3, `test_sector_hub_patrol.gd` 0.3,
`test_fighter.gd` 0.27, `test_mine_layer.gd` (`_SPEEDUP` only; `_SLICE_SPEEDUP` is already 16) 0.25, `test_turret_group.gd` 0.13.

**Audit, per file, before it converts** (a file failing any point stays 8×):
0. every use of the constant outside the three `Engine.* =` assignments keeps its tick count (review B1). Grep of the 16 candidates: the only such use is
   `test_sniper.gd:1735`, the AIM wait cap `frames < 60 * _LIVE_SPEEDUP * 14`, which counts **physics** frames (6720 ticks = 112 game s at 8×). It is
   rewritten as `60 * 8 * 14` with a comment saying it is a tick count fixed at the 8× value — **the one test edit beyond the clock constants and their
   prose**, and it keeps the tick count, i.e. the bound, unchanged; `test_mine_layer.gd`'s `_scale_clock(speedup := _SPEEDUP)` is only the helper's default;
1. no scaled row compares a time against a fixed tolerance tighter than a 16× idle frame (≈ 0.26 game s) — e.g. `wait_seconds(x)` followed by a state check
   whose window is shorter than that, or a measured time against a bound with less headroom than one idle frame;
2. no scaled row derives an expectation from `Engine.physics_ticks_per_second` without the saved value (the files that convert seconds to frames already read
   `_saved_ticks`);
3. no scaled row awaits a `LevelDirector` wall-clock wait or a `Timer` / `SceneTreeTimer` whose firing time the row asserts to better than an idle frame;
4. any figure a scaled row prints is recorded before / after (real-physics figures may shift by a frame; each must stay inside its unchanged bound), and
   the file's **assert count** is identical before / after when run alone (review M1: `test_fortress_weapons.gd:842` and `test_hijack_pulse.gd:1493` assert
   in a loop over a real-physics outcome; a drift there is found per file, not in the suite total).

Each converted file's clock **prose** is updated with the constant (review S4: the header and section comments that say "8×" in
`test_level1_drone_exit.gd`, `test_space_fortress.gd`, `test_sector_hub_patrol.gd`, `test_fighter.gd`, `test_sniper.gd`, `test_hijack_pulse.gd`,
`test_seeking_ordnance.gd`, `test_missile_corvette.gd`, `test_minefield.gd`, `test_mine_layer.gd`, `test_twin_laser_drones.gd`, `test_laser_tender.gd`,
`test_fortress_weapons.gd`, `test_turret_group.gd`, `test_armor_query.gd`, `test_fortress_incoming_damage_paths.gd`).

**Excluded:** `test_enemy_beams.gd` `COVER_SPEEDUP` (red at 16× in both trial runs), `test_laser_fence.gd` (red in one of two), `test_emp_blast_module.gd`
(0.05 s), `test_enemy_emp.gd` / `test_jamming_structure.gd` (< 0.2 s files), `test_level1_fighter_exit.gd` (known red, README rule 1),
`test_enemy_beams.gd` `CADENCE_SPEEDUP` and the fire-density schedule row (4×, by design).

**Robustness** (Ph10 t1's protocol): the converted files together, 10 consecutive rounds alone, all green; 3 rounds against eight busy loops, all green. A file
that goes red even once reverts to 8× and is named in the README with the failing row.

### C. Proof of bit-identity (rule 4) and of "nothing else moved"

1. **Printed figures.** The whole suite's output is captured to a file twice on the unchanged tree (a `git archive HEAD` copy) and once on the tree **with
   A1–A4 only, before any clock changes** (review S3); every `gut.p` line of a hand-ticked file must be byte-identical between them (after stripping GUT's
   timing columns); lines that already differ between the two unchanged runs (real clock) are listed and compared against their bounds instead. The rule-1
   conversions are judged separately, per file, against their unchanged bounds (§B point 4). The sweep's own line — `open_space: 84 layouts; worst separation 69.3 px … 109.3 px; 0 …`,
   `assault: 84 layouts; 67.4 px … 121.9 px; 7 …` — and every probe figure (`slowest DISENGAGE … s over … runs`, the deadline and peak rows) are quoted in the
   README.
2. **Differential run** (throw-away instrumentation, never in `/workspaces`): two `git archive` copies under `/tmp` (HEAD's production files / the new
   ones), each with the same throw-away instrumentation applied to `test_fighter_squad.gd`, `tests/helpers/specialist_exit_probe.gd` and a boundary test
   file (review M3: nothing is ever added to `/workspaces/tests`, so no `.uid` can leak and the integrity gates never see it). It traces:
   (a) the 168 sweep layouts exactly as `_cycle()` runs them, hashing per tick and per fighter: position, velocity, rotation, phase, pass role / kind /
   start / dir, seek target, hold / loiter time, deadline, the board's `attack_window_open`, **and (review B2) `is_bursting()`, `_telegraph_left`,
   `_since_burst`, `_leg_a_open`, `_leg_b_open`, `weapon_mode` and the rounds each pool holds that tick** (the sweep recycles them every tick, so that is
   the rounds fired that tick); one SHA-256 per layout, printed with its tick count and the idle delta the layout ran under;
   (b) every probe key of the suite (scene, phase, speeds, start set, prepare hook, cap): position, velocity, rotation and phase per tick, one SHA-256 per
   key with its run and tick counts;
   (c) a `SquadController` boundary: a member joined from outside the tree and freed is dropped on the next read with the same roles, and an in-tree board
   still drops members freed in the tree.
   **Idle delta (Revision 3).** The sweep (a) and the file's own `_run()` traces are compared under `--fixed-fps 60` and `--fixed-fps 8` (two
   different, exactly repeatable idle deltas), A/A, A/B and negative at each; the probes (b) and the boundary (c) do not depend on it (identical in
   every run so far) and are compared on ordinary runs.
   **Run context.** The earlier attempt's full-suite pair (old / new, each one whole-suite run) agreed on every probe line and every printed figure but
   differed on 108 of the 168 sweep digests, while two **alone** runs of the old tree agreed with each other and with the new full-suite run: the sweep's
   digest depends on what ran before it in the process (it is recorded with the idle delta to show which). So the sweep and the boundary are compared on
   runs of their file **alone** (`-gselect`), and the probes on the files that build them alone and in the suite.
   **Controls (review B2):** A/A — each tree run twice, identical digests required on both, else the comparison is void; A/B — old against new, **0
   mismatches** required; negative — a third copy with one deliberate perturbation (the REAR test removed from `_try_open_burst()`) must show mismatches,
   and its count is recorded. Counts of layouts, probe keys, runs and ticks are recorded with the result.
3. The existing suite stays green unchanged (3144 tests, 112596 asserts).

### D. Records

- `tests/README.md` → *Gate time*: **rule 4** written as a rule (what qualifies, the two proofs, the stale-cache warning, the `low_processor_mode` non-lever);
  this task's before / after table (two-run means, per-file table, the figures of C.1, the rule-1 exclusions with reasons); the **phase projection**
  225.2 + 18.4 − freed, and the remaining margin to 237 s.
- `DECISIONS.md` → `### Phase 12, built in t1`: the four production changes (A1's `_outside` rule is a contract later boards keep, with its two conditions;
  A4's reorder depends on it), the measurements, what was left (rule-1 exclusions, the probe floor), and the **follow-up** (review M2): a permanent row in
  `tests/unit/test_squad_controller.gd` — "a member joined outside the tree and then freed is dropped on the next read, and the remaining roles are
  reassigned" — which this task cannot add (counts must stay unchanged); the same follow-up is named in the README.
- `docs/architecture/modules/global.md` → *SquadController*: "pruned on every read" becomes the A1 rule (review S4).

## Build sequence

1. **A1–A4** in the four production files (the experiment is already measured; rewrite it cleanly, with comments in the files' style).
2. **Differential harness** (§C.2) in `/tmp` copies only: A/A on both trees, A/B with 0 mismatches (or the offending change is dropped), the negative
   control showing mismatches. Then the **rule-4 printed-figure capture** (§C.1): one full-suite output on the A1–A4 tree before any clock changes.
3. **Rule 1**, one file at a time: audit (§B, points 0–4), convert the constant and the file's clock prose (and `test_sniper.gd`'s cap, point 0), run alone
   ×2 with the assert count compared; then the robustness rounds over all converted files.
4. **Measure:** `scripts/gate-time.sh` ×2 (two-run mean ≥ 8 s under 224.82 s, counts unchanged), `scripts/check-test-leaks.sh`, full-suite output capture
   for §C.1, `bash /agent/verify.sh`.
5. **Records** (§D). If the mean is short of 8 s with every candidate in: keep the green gains, record, `Result: ESCALATE` naming what is left (the 31 s of
   probes and the 41 s sweep are code under test at its GDScript floor).

## Test plan

No test is added or removed, and none is edited beyond the clock constants, their prose and `test_sniper.gd`'s AIM cap rewritten at its unchanged tick
count (counts must stay 3144 / 112596). The proof is:
- **Printed figures identical** (§C.1) for every hand-ticked file, in particular `test_fighter_squad.gd::test_members_never_come_within_two_hull_radii`
  (168 layouts) and the probe figures of `test_level1_specialist_spawns.gd::test_measured_exits_are_real` /
  `test_migrated_sections_peak_alive_specialists_within_2_5x`, `test_engagement_deadline.gd`, `test_hacker_frigate.gd`, `test_laser_tender.gd`,
  `test_heavy_gunship.gd`.
- **Differential run** (§C.2), 0 mismatches over 168 layouts and 18 470 probe runs, A/A identical on both trees, the negative control red, **with its
  boundary case**: a member joined outside the tree then freed is still pruned on the next read (old and new code agree), i.e. A1's conservative path works.
- **Regression net:** `tests/unit/test_squad_controller.gd` (every board rule: leave on free, reassignment, window clearing, sides, `is_engaged`),
  `tests/unit/test_enemy_world.gd`, `tests/unit/test_target_info.gd` (if present) and every fighter / gatling / drone / probe file, unchanged and green.
- **Rule 1:** each converted file green alone ×2, the set 10 rounds green, 3 rounds under load green.

## Risks

- **A1's invariant** (an in-tree member is always dropped on `tree_exiting` before it can be freed) is engine behaviour with two holes (blocked signals, a
  removed connection; review S2), neither used anywhere; if a future caller joins from outside the tree, `_outside` keeps the old scan. The doc comment states
  the rule and both holes. The suite has no row that joins an outside member (HEAD has none either; the boundary lives in the differential run; a permanent
  row would change the test count, so it is the named follow-up).
- **The differential's own blind spots**: it compares digests under one run context per file (alone); the full-suite context is covered by the printed
  figures (§C.1), which are the gate's own assertions.
- **A4's reorder** is identical only because A1 makes `_prune()` a no-op for in-tree boards; the argument is written next to the code.
- **Rule 1 flakes** under the harness's load: the robustness rounds include a loaded run; a file that flakes reverts. Ph10 t1 saw one unexplained red full run
  that never recurred; a red run here is investigated by name before any clock changes.
- **Run noise** is ±1–3 s on the full suite; the acceptance uses two-run means, and the plan carries ≈ 13 s of measured potential for a 10 s target.

## Out of scope

Any change to what a test asserts, any new test, the 240 s ceiling, the remaining 8× files listed as excluded, `LevelDirector`'s wall-clock waits, and any
behaviour change in production code.
