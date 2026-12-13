# Phase 14 t1 — gate room: fighters give way to squad mates faster, the exit probes run quicker, same results

**Revision 2** (answers the round-1 review in `4-review.md`: R1 late-join traces + NC4, R2 kill traces as NC2's vehicle, R3 the
contracts, R4 the scope; the recommendations: L1 re-measured last, after-figures taken in `/tmp` copies like the baseline, proof (a) logs
kept, the role in the sweep hash). The changes from revision 1 are marked **(R2)**.

## Problem

Phase 14's tasks t2–t14 add ≈ 11.0 s of GUT time to a suite measured at 228.31 s (two runs of HEAD 69163cd today, 228.366 /
228.255 s) under the 240 s ceiling and the 237 s escalation line. The player sees nothing of this task: it only buys test time.
It must free ≥ 4 s (aim 6 s), two-run means, **only** by production changes that compute exactly what they computed before
(tests/README.md rule 4), with both proofs. No tick count, duration, sample count, start grid, bound or assertion changes.

## Scope (R2, review R4)

The task's Files list names `fighter_brain.gd` "and, for the probe lever, the probe helpers / brains they tick". This plan also edits:
- `assault/scenes/enemies/fighter/fighter.gd` — L2 and L3 cannot be exact without a hook on the writer side of `Fighter.squad`;
- `global/enemy_ai/squad_controller.gd` — L5 (Phase 12 t1 changed the same file under rule 4);
- `global/enemy_ai/enemy_mover.gd` — M1: `step()` is code every probe tick (and every hand-ticked fight) runs; it is ≈ 1.95 s of the probes,
  about a third of the saving, and without it the task would very likely land under 4 s.

All three are within rule 4's intent (any bit-identical production change, as Phase 12 t1 changed `EnemyWorld`, `TargetInfo` and
`SquadController`). DECISIONS records the scope.

## Design

Five production changes, every one bit-identical for every caller. Each was prototyped in a `/tmp` copy of HEAD and timed; the
figures are `test_fighter_squad.gd` alone (GUT `Time`, mean of interleaved runs), except M1's probe figure.

| Lever | File(s) | What changes | Measured |
|---|---|---|---|
| **L1** the mates' track shared | `fighter_brain.gd` | `give_way_track()`: `predicted_track(_SLIDE_CHAIN_TIMES)` kept on the fighter until an input of the branch it came from changes. It chooses the branch exactly as `predicted_track()` does, in its order (`is_holding()` called; `_waits_for_window()` evaluated before `lead_in`, as there **(R2)**). Keys: lead-in / turn break-away → `_path_serial` (bumped by `_path_pts`'s setter; both writes are whole assignments), `_path_idx`, `config.max_speed`; turn-in → position, velocity, `_turn_sign`, `config.turn_rate`; straight → position, velocity, the `stops` flag and (when it stops) `pass_start`; holding / loitering is never memoised (a fill). A key vector with a zero component never hits (`==` cannot tell 0.0 from −0.0; non-zero equal floats are the same bits); NaN never equals. `_slide_aside()` reads it whole; `_slow_for_mates()` reads it as the horizon track shifted by one (`_HORIZON_TIMES == _SLIDE_CHAIN_TIMES.slice(1, 15)` byte for byte, checked with `var_to_bytes`), so `_closest_on_horizon()` indexes `theirs[i + 1]`. Never a frame counter. | 39.53 → 39.20 s (−0.33) first in the chain; **re-measured last (R2): 36.08 → 35.56 s (−0.52), three interleaved runs each, every run with it faster than every run without it — kept** |
| **L2** `_mates()` cached | `fighter_brain.gd`, `fighter.gd` | Per brain, keyed on the squad's instance id and `FighterBrain.roster_epoch` (static). It is bumped in **`FighterBrain._enter_tree()`** (host-agnostic: a fighter entering or re-entering the tree, a replaced `Brain` node, any other host) **(R2)**, and by `Fighter` on every write of `squad` and right after `add_to_group("enemies")` in `_ready()` — the only events that can add a node to any fighter's `_mates()`. A read re-checks each cached mate (`is_instance_valid`, brain inside the tree, actor not queued for deletion) and drops one that fails, keeping the order; so the list equals the group scan's (group order is tree order; nothing in the project removes an enemy from `enemies`, moves or reparents one). A squad's "membership version" would **not** be exact: a DISENGAGE mate leaves the board but stays in `_mates()` through its `squad` property (review). | → 38.42 s (−0.78) |
| **L3** `_squad()` pushed | `fighter_brain.gd`, `fighter.gd` | `Fighter.squad` gets a setter that hands every write to its brain (`squad_written()`), and `_ready()` hands the value it entered with; `_squad()` returns the pushed reference once pushed, else `actor.get(&"squad")` as before. Every writer goes through the property (`set(&"squad")`, `.squad =`; a setter also runs for in-class writes; `squad` is not exported). | → 37.11 s (−1.31) |
| **L5** prune guard hoisted | `squad_controller.gd` | The nine `_prune()` calls become `if not _outside.is_empty(): _prune()` — `_prune()`'s own first line, one GDScript call fewer per read (≈ 10 reads per fighter tick). | → 36.23 s (−0.88) |
| **M1** mover step | `enemy_mover.gd` | `step()` writes out `is_boosting()`, `own_velocity()` (the actor is non-null there) and `_clear_requests()` (the inlined lines carry a `# _clear_requests(), written out` marker t14 finds by grep **(R2)**), and calls `sprite_forward_angle_of(actor)` directly; the now-unused `_sprite_forward_angle()` wrapper is removed. No class extends `EnemyMover`; no test doubles it. The probes' hand ticks 22.04 → 20.09 s (four probe files alone); `move_and_slide()` itself is ≈ 0.4 µs of the ≈ 2.7 µs step. | → 35.70 s (−0.53); probes −1.95 s |

**One full run of the five together** (`/tmp` copy, `gate-time.sh` shape): GUT `Time` **222.003 s** against the HEAD mean 228.31 s
(≈ −6.3 s, one run), 3540 / 3540 passing, 299 710 asserts, output 456 762 bytes; `test_fighter_squad.gd` 38.75 → 35.1 s.

**Tried and not kept (recorded with their figures):**
- **L4, pruning the fighter's own track in `_closest_on_horizon()`.** (a) The own track in two halves with the prune test between them
  (exact: the partial minimum only falls, so once it is under `clear` and ≤ `best_gap + 1.0` neither caller test can change): **+0.78 s**,
  slower (a second `predicted_track()` prelude and a gaps array per call). (b) The prune test after each mate only: **±0.0 s** (35.76 vs
  35.70 s). Dropped.
- **The fire-density share:** `test_level1_fighter_fire_density.gd` 18.3 → 18.2 s in the full run (real physics at 16×, paced by its
  clock more than by the fighters): the levers' proportional effect, nothing to claim on its own.
- **`EnemyWorld.projectile_world_rect()`:** already one lookup since Phase 12 t1; the README note naming it is stale and is corrected.
- **Not tried, by the plan's own record:** a memo on `_derive_pass()`, GUT's `paint_after`, the `Hazards` pre-filter.

**Rejected alternatives.** A generic memo key over every input `predicted_track()` reads (≈ 14 compares per call, about the cost of
the track it saves). Sharing `_mates()` per squad instead of per brain (the per-brain cache already costs only the validity checks).
Caching `sprite_forward_angle` (an `@export` tests write at runtime). Pruning `_slide_aside()`'s segment loop with a triangle-inequality
bound (needs a rounding margin to stay exact; not worth the argument).

**Contracts later code keeps** — in the code comments and the DECISIONS "built in t1" entry **(R2: review R3 added the last five)**:
1. `predicted_track()` gains a new input → it joins `give_way_track()`'s key for that branch; a changed branch *condition* or order is
   mirrored in `give_way_track()`.
2. `_path_pts` is only ever assigned whole (an in-place edit would not bump `_path_serial`).
3. Anything that can make a node a fighter's mate without a `squad` write, a brain entering the tree or `Fighter._ready()` (a host other
   than `Fighter` joining `enemies` or writing `squad` itself, an enemy moved within its parent or reparented, one taken out of `enemies`)
   bumps `FighterBrain.roster_epoch`.
4. **Returned objects are shared and read-only:** `_mates()` returns its kept array and `give_way_track()` its kept track; a caller never
   writes either (a write to a returned packed array writes the member, checked on 4.6 by the review).
5. **`_closest_on_horizon()` takes chain tracks** (`give_way_track()`): element `i + 1` is the sample at `_HORIZON_TIMES[i]`; a horizon track
   passed by a later caller would read the wrong samples (or out of range).
6. **The order of `_waits_for_window()`.** `give_way_track()` evaluates it where and in the order `predicted_track()` does, so a straight-branch
   mate still reads the board exactly when it did; on a miss it is read twice in a row. That is identical because `_prune()` is idempotent at one
   instant, and, as Phase 12 t1 recorded for its `_try_open_burst()` reorder, because of the `SquadController` `_outside` contract.
7. **`EnemyMover.step()` repeats three helpers' bodies:** a change to `is_boosting()`, `own_velocity()` or `_clear_requests()` is made in
   `step()` too (the `# _clear_requests(), written out` marker; t14's `repeat_last_request()` saves the request before those lines).

## Build sequence

1. Port L1, L2, L3, L5, M1 into `/workspaces` with comments in the files' own style (the reference is `/tmp/t1v/final`, which carries the
   revision-2 code).
2. **Proof (b), differential** (throw-away, `/tmp` copies of HEAD and of the changed tree; `diff_instr3.js` = Ph12's `diff_instr2.js` plus
   the role, lane / side, pass count, wait / stagger / REAR state and path index in the sweep row). Traced, per tick, SHA-256 per run:
   - every `test_fighter_squad.gd` sweep layout (168) and `_run()` trace (22): position, velocity, rotation, phase, role, pass fields, hold /
     loiter / deadline, the window, burst / telegraph / leg / weapon state and the rounds in each pool;
   - the probes (15 keys): position, velocity, rotation, phase;
   - **(R2, review R1) 12 late-join traces** (`test_zz_t1_late.gd`, the review's `test_rv_latejoin.gd`): a V3 ticked 3 s, then two fighters
     join the same board (written right before `add_child` or 30 ticks before it), three join offsets, both modes, 25 s more;
   - **(R2, review R2) 36 kill traces** (`test_zz_t1_kill.gd`, the review's `test_rv_kill.gd`): V3 / W5, both modes, member 0 / 1 / 2 killed
     by `health.decrease()` at 2 / 5 / 8 s, ticked to 25 s (the corpse stays queued inside its mates' clearance).
   Each file alone, `--fixed-fps 60` and `--fixed-fps 8`: A/A (each tree twice) identical, A/B 0 mismatches. **Negative controls** (each must
   show mismatches; record which tests, if any, go red):
   - NC1 `give_way_track()`'s straight key without position; NC1c its lead-in key without `_path_idx`; NC1e `theirs[i]` instead of
     `theirs[i + 1]` (sweep);
   - **NC2 (R2)** `_still_a_mate()` without its queued-for-deletion clause (kill traces);
   - **NC4 (R2)** every `roster_epoch` bump removed (late-join traces);
   - NC3 `step()` without the boost countdown and NC3c `step()` facing with `DEFAULT_SPRITE_FORWARD_ANGLE` (probes).
   The test files and copies live in `/tmp` only.
3. **Proof (a), printed figures:** every `gut.p` line of the whole suite on the changed tree against the two HEAD captures
   (`/tmp/t1/headrun{1,2}/gut.log`), lines that already differ between the two HEAD runs judged against their bounds. There is no clock
   change in this task, so the captures are the two after-runs of step 4, **kept** with `/tmp/t1/gate-time-keep.sh` (the repo's
   `scripts/gate-time.sh` deletes its logs) **(R2)**.
4. **Two after-runs in a `/tmp` copy of the changed tree** (HEAD archive + the four files), the same place and filesystem as the baseline
   **(R2)**; then `scripts/check-test-leaks.sh` and `bash /agent/verify.sh` in `/workspaces` (their figures stated as taken there).
5. Record: `tests/README.md` → *Gate time* (before / after means, slowest-15 before and after, each lever's measured saving, both proofs,
   the stale note fixed, the Phase 14 allotment table with the surplus pool); `DECISIONS.md` "Phase 14, built in t1" (saving, surplus pool =
   saving above 4 s, scope, the seven contracts). Run `updating-project-docs` only if a doc names the changed internals.

## Test plan

No test is added or changed: the acceptance criteria require the same tests and the same assert count (3540 tests, 299 710 asserts).
The proof is the existing suite plus the two rule-4 proofs:
- Every existing row green, in particular `test_fighter_squad.gd` (17 tests, 1896 asserts), `test_fighter.gd`, `test_squad_controller.gd`,
  `test_enemy_mover.gd`, `test_enemy_mover_single_writer.gd` (the mover change writes motion only inside `step()`), the probe users.
- Proof (b) above. Its boundary cases are the ones each lever's cache can get wrong: a mate joining mid-fight (L2's epoch, NC4), a mate
  killed inside the clearance and left queued (L2's drop, NC2), a mate freed outright (the `_run()` kill rows), roles changing mid-run
  (L1 / L3, the demotion rows), a stale path index or position (L1, NC1 / NC1c), the horizon shift (NC1e), a ship facing with a non-default
  sprite angle (M1, NC3c).
- Proof (a) above.

## Risks

1. **A memo goes stale in a way the traces never exercise** (a later input to `predicted_track()`, an in-place `_path_pts` edit, an enemy
   moved within its parent, a new host). Mitigation: keys on the inputs themselves; the seven contracts in code and DECISIONS; the late-join,
   kill and sweep traces with NC1 / NC1c / NC2 / NC4 show the differential sees each stale-cache kind this change could introduce **(R2: in
   revision 1, NC2 changed 0 of 190 digests and no trace added a mate; corrected)**.
2. **Timing noise** (≈ ±2 s per run). Every figure is a two-run mean; the per-lever figures are interleaved file runs.
3. **The saving lands under 4 s on the two-run mean.** Then it is stated plainly (DONE at ≥ 2 s; the shortfall falls on t15).
4. **`--fixed-fps` artefacts.** Under a pinned frame rate a few real-clock rows of the probe files fail on both trees (the lit laser replays of
   `test_level1_heavy_spawns.gd` at 8 fps; the `_fresh_idle_delta()` rows of `test_heavy_gunship.gd`, flaky on both trees: HEAD failed 2 of 5
   runs, the changed tree 1 of 3). They are outside every hash and pass in plain runs; recorded, not chased.

## Out of scope

Any change to a test, a tick count, a bound or a clock; rule 1 conversions (none left to make); the per-brain DISENGAGE ticks of the
probed ships (each a separate brain for ≈ 0.1–0.3 s); the follow-up `SquadController` outside-member row from Phase 12 (counts must stay).

## As built (2026-12-13, after the round-2 `VERDICT: APPROVED`)

- **L1 dropped (review N1).** Re-measured on the revision-2 code it saves nothing: `test_fighter_squad.gd` alone, interleaved, three runs each,
  revision 2 **35.866 / 35.751 / 36.089 s (mean 35.90)** against the same tree without L1 **35.807 / 35.833 / 35.754 s (mean 35.80)**. Revision 2's
  order-keeping `give_way_track()` reads the board on every straight-branch call (twice on a miss) where the round-1 prototype short-circuited it,
  and that ate the −0.52 s c1 measured. The review asked for L1 to be dropped if its saving did not hold; it is the most complex lever and sits in
  the code t4 edits next. So `predicted_track()`, `_slide_aside()`, `_slow_for_mates()` and `_closest_on_horizon()` are HEAD's, `_path_pts` has no
  setter, and contracts 1, 2, 5 and 6 (all L1's) do not apply. The shipped change is **L2, L3, L5 and M1**; the four files are the revision-2 code
  minus every L1 hunk (built from HEAD plus the L2 / L3 hunks, `/tmp/t1v/tools/mkship.js`).
- **Proof (b) was re-run on that exact tree** (`/tmp/t1v/d_ship`, twice, against batch 2's HEAD runs `old` / `old2`); the negative controls that
  apply are NC2q and NC4 (L2) and NC3 / NC3c (M1). Figures in `tests/README.md` → *Gate time* and `DECISIONS.md` → *Phase 14, built in t1*.
- **N2 / N3** are recorded as the review words them: NC3 is blind to the differential (no traced ship boosts) and caught by 12 red probe-file tests,
  NC3c is M1's differential control; the `test_heavy_gunship.gd` BROADSIDE row fails deterministically on both trees at `--fixed-fps 8` (pinned
  idle delta), it is not a load flake. **N4** applied to `predicted_track()`'s doc in the revision-2 code, then moot with L1. **N5**: with L1 gone,
  `fighter/ENEMY.md`'s give-way line is accurate as it stands.
