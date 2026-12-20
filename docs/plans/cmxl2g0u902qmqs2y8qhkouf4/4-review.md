VERDICT: CHANGES_REQUESTED

# Review: Phase 14 t1, gate room (`3-plan.md`)

Reviewed against HEAD 69163cd (`/tmp/t1v/base` is byte-identical to `/workspaces` for the four production files) and the prototype
`/tmp/t1v/c1` (L1 L2 L3 L5 M1). I read the code rather than the plan's description of it, and ran three small throw-away differentials in
`/tmp` copies (`/tmp/rv_*`, scripts in `/tmp/rv_tools/`, all at `--fixed-fps 60`). Nothing under `/workspaces` was touched except this file.

**Summary.** The production design is sound. I found no stale-cache path in any of the five levers for any real caller, and my own A/B runs
agree (0 mismatches in 238 digests). The problem is the proof. Proof (b), as specified, cannot detect a broken `_mates()` cache:
- `test_fighter_squad.gd` never adds a mate after the first tick, so a broken roster epoch goes unseen.
- Its negative control NC2 ("a queued mate kept") changes **0 of 190** digests.

The plan's Risk 1 mitigation says "NC1 / NC2 prove the differential would see a stale cache". For L2 that is false today. Both gaps can be
fixed with cheap throw-away traces (below). The other required changes are text: the contracts later tasks need, and a scope note. A
revision that makes those changes should be quick to approve; no lever needs to be redesigned.

## Required changes

**R1. Proof (b) must exercise L2's roster epoch, and needs a negative control that shows it.**
- `tests/integration/test_fighter_squad.gd:69-92` (`_spawn()`) spawns every squad in one `WaveManager._process(0.0)` before any tick. The
  first `_mates()` call therefore scans a complete roster, and no epoch bump after that can matter. Ticks inside `_cycle()` / `_run()` add
  no fighter.
- Real callers do add mates mid-fight:
  - `global/boss/boss_reinforcements.gd:380-384` and `assault/scenes/enemies/carrier/carrier_hangars.gd:279-282` give every launch of one
    payload the **same** `SquadController`.
  - They write `squad` before `add_child` (`:351-352`, `:250-251`).
- Measured (`/tmp/rv_tools/test_rv_latejoin.gd`): a V3 is ticked 3 s, then two fighters join the same board, then 25 s more. Both modes,
  three join offsets, and the squad written either just before `add_child` or 30 ticks before it.
  - base vs c1: **0 / 12** digests differ.
  - c1 with all three `roster_epoch += 1` lines removed (`fighter.gd` setter, `_enter_tree`, `_ready`): **6 / 12** differ.
  - The test is green in every case.
- Add such a late-join trace set to the differential, and add an NC4 (epoch bumps removed) that must show mismatches.

**R2. NC2 as specified does not test the `is_queued_for_deletion()` drop. Replace it with a control that does, and correct Risk 1.**
- Measured: c1 with only the queued clause removed from `_still_a_mate()` gives the same digests as c1 on all **190**
  `test_fighter_squad.gd` digests (168 sweep + 22 `_run()`, Ph12's `diff_instr2.js` hashing). 17 / 17 tests stay green.
- Why it shows nothing: a DISENGAGE mate queues itself only once it is outside the world rect, where no mate yields to it.
- If NC2 removes the whole validity check, it only "shows mismatches" through freed-instance script errors in the `lead.free()` traces. That
  is a crash, not a demonstration that the queued drop is needed.
- The case that matters in play is a fighter **killed by damage**. `base_enemy.gd:325-340` calls `queue_free()` at the death position, inside
  its mates' clearance. In a hand-ticked loop the corpse stays queued for the rest of the loop.
- Measured (`/tmp/rv_tools/test_rv_kill.gd`): V3 / W5, both modes, member 0 / 1 / 2 killed via `health.decrease()` at 2 / 5 / 8 s, then
  ticked on to 25 s.
  - base vs c1: **0 / 36** digests differ.
  - The queued clause removed: **18 / 36** differ, with the test green.
- Use traces like these as the vehicle for NC2.

**R3. Write down the contracts the levers actually rest on.** Put them in the code comments and in the DECISIONS "built in t1" entry. t4
rewrites this give-way and pass code next. The plan lists three contracts; these are missing:
- **Returned objects are shared and read-only.**
  - `_mates()` returns `_mates_cache` itself.
  - `give_way_track()` returns `_gw_track` itself.
  - Verified on this Godot 4.6: a caller writing `t[0] = …` on a `PackedVector2Array` returned from a member changes the member
    (`/tmp/rv_t1/t.gd`).
  - So one caller that edits the array in place corrupts every later cache hit. Say "never mutate" in both doc comments. Today's callers
    (`fighter_brain.gd:1817-1841`, `:1862`, `:1879-1893`, `test_fighter_squad.gd:844`) only read.
- **`_closest_on_horizon()` now takes chain tracks.** It reads `theirs[i + 1]`, so element `i + 1` is the sample at `_HORIZON_TIMES[i]`.
  Its doc comment (`fighter_brain.gd:1900-1903`) must say so. A horizon track passed by a later caller would go out of range.
- **`give_way_track()` duplicates `predicted_track()`'s branch selection** (`fighter_brain.gd:1482-1501` against c1 `:1533-1571`), with
  `is_holding()` inlined. The plan's contract ("a new input joins the key") does not cover a changed branch *condition*. Either:
  - call `is_holding()` and keep the branch order visibly the same as `predicted_track()`, with a comment pointing to it; or
  - state "a change to `predicted_track()`'s branches is mirrored in `give_way_track()`".
- **L1 reorders an evaluation.**
  - L1 writes `stops := lead_in and _waits_for_window()`. The original (`fighter_brain.gd:1501`) evaluates `_waits_for_window()` first, for
    every straight-branch mate. So a non-lead-in mate no longer calls `_in_squad()` → `member_count()` → `_prune()`.
  - That is identical only because of Phase 12's `SquadController` `_outside` contract (`squad_controller.gd:197-199`), the same caveat Ph12
    recorded for its `_try_open_burst()` reorder. Record it the same way.
- **Who must bump `roster_epoch`.** The bumps live in `Fighter` only. Two more cases need one:
  - any other node class that ever hosts a `FighterBrain`;
  - replacing a fighter's `Brain` node: the validity check drops the old brain, but nothing adds the new one.

  A host-agnostic alternative is to do the tree-entry bump in `FighterBrain._enter_tree()`. The setter bump in `Fighter` would still be needed.
- **`step()` now carries `_clear_requests()`'s body inline** (c1 `enemy_mover.gd:282-284`). Epic §2.14 has t14 save the request "before
  `_clear_requests()`". `step()` no longer calls it, so the inlined lines need a comment naming `_clear_requests()` that t14 will find by grep.

**R4. State the scope plainly.**
- The task's Files list names `fighter_brain.gd` "and, for the probe lever, the probe helpers / brains they tick". The plan also edits:
  - `fighter.gd` (L2 / L3);
  - `squad_controller.gd` (L5);
  - `global/enemy_ai/enemy_mover.gd` (M1, a shared component that runs for every AI ship).
- I consider all three within the task's intent:
  - Rule 4 allows any bit-identical production change; Ph12 t1 changed `EnemyWorld`, `TargetInfo` and `SquadController`.
  - L2 / L3 cannot be exact without a hook on the writer side of `Fighter.squad`.
  - M1 is code every probe tick runs, measured at ≈ 1.95 s of the probes, about a third of the total saving. Without it the task would very
    likely land under 4 s.
- But the plan should say so explicitly, and DECISIONS should record it. M1's proof coverage then has to be the probes (about ten ship
  types) plus the sweep, with NC3 showing mismatches. The plan already has that.

## Bit-identity, lever by lever (what I checked)

- **L1, `give_way_track()`: exact.**
  - **Inputs.** `predicted_track()` (`fighter_brain.gd:1478-1509`) reads:
    - for the branch choice: `phase`, `_hold_time`, `_loiter_time`, `_turn_step`, `_path_pts.is_empty()` and `config.turn_rate`;
    - tracking branch: `_path_pts`, `_path_idx`, `config.max_speed`;
    - turn branch: `pos`, `actor.velocity`, `_turn_sign`, `turn_rate`;
    - straight branch: `pos`, `v`, `stops` (= `forced_pass_kind`, the board size, `phase`) and `pass_start`.

    Every branch value is recomputed on each call, and each key covers exactly its branch's reads. A hit also requires the cached kind to equal
    the current one. Switching kinds (for example 1 → 2 → 1) therefore always recomputes.
  - **`_path_pts` writers.** Only whole assignments (`:1342`, `:1440`). No test writes `_path_pts`, `_path_idx`, `_turn_*`, `_hold_time` or
    `_loiter_time`; `tests/integration/test_fighter.gd:119-120` only reads them.
  - **Float keys.** `Vector2 ==` and `float ==` are exact. The zero-component exclusion handles ±0.0, and NaN never hits.
  - **The index shift.** `_HORIZON_TIMES` has 14 samples and the chain has 16 (`[0.0]` + 15 samples up to 1.5000000000000002); I confirmed the
    sizes in Godot. Each track element depends only on its own `times[i] * 1.0`. So `theirs[i + 1]` is bit-equal to the old `theirs[i]`.
  - **Dead branch.** Holders are skipped before any track is requested (`:1818`, `:1863`), so the kind-0 branch is dead but harmless.
- **L2, `_mates()` cache: exact for every real caller.**
  - **Joining.** A node can join the scan only by entering the tree, joining `enemies` (`fighter.gd:42`, `_ready()` only), or a `squad` write.
    All three bump the epoch.
  - **Leaving.** It can leave by being freed, leaving the tree or being queued for deletion; the per-read check covers all three. It can also
    leave by changing squad, which is a write and so bumps the epoch.
  - **Unhandled cases.** Nothing in the project calls `remove_from_group("enemies")`, `move_child`, or `reparent` on an enemy
    (`bullet_pool.gd:92/118` reparents bullets only). No test builds a `FighterBrain` host other than `fighter.tscn`; `test_fighter.gd:933`
    builds a bare brain with no host.
  - **Order.** `get_nodes_in_group` returns tree order. Dropping a member keeps the relative order. This matters because `_slide_aside()`
    sums `push` over mates, which is order-sensitive in floating point.
  - **Not iteration-unsafe.** A rebuild replaces the array rather than editing it.
  - **Key choice.** The brief suggests "the squad's membership version" as the key. That would *not* be exact: a DISENGAGE mate leaves the
    board (`fighter_brain.gd:1673-1674`) but stays in `_mates()` through its `squad` property. The plan's roster epoch is the right key.
- **L3, `_squad()` pushed: exact.**
  - Every writer goes through the property: `wave_manager.gd:206-207`, `encounter_director.gd:557`, `carrier_hangars.gd:251`,
    `boss_reinforcements.gd:352`, and the tests' `.squad =`.
  - A GDScript 4 setter also runs for writes inside the class. `squad` is not exported, so `duplicate()` does not copy it.
  - Before the `_ready()` push, the brain falls back to `actor.get(&"squad")`, so a squad written before the brain is ready still reads
    correctly.
  - The brain's extra strong reference to the board dies with the fighter in the same `free()`. The weak-ref tests
    (`test_wave_squads.gd:144-164`, `test_squad_controller.gd:401-421`) use fixture members, not fighters.
- **L5: exact.** It hoists `_prune()`'s own first-line test (`squad_controller.gd:197-199`) to the nine call sites.
- **M1: exact.**
  - No script extends `EnemyMover`, and no GUT double or stub exists in `tests/`.
  - `step()` has already returned on a null `actor` at `enemy_mover.gd:225` before `own_velocity()`'s null branch could matter.
  - The three inlined bodies match `:120-131`, `:311-314` and `:329-330` term for term, including the `_last_drift == Vector2.ZERO` test.
- **Whole prototype, A/B:** c1 against base on the instrumented `test_fighter_squad.gd`, 190 / 190 digests identical. With R1 / R2's traces,
  48 / 48 identical.

## Other findings (recommended, not blocking)

- **L1 earns little for its weight.**
  - Measured at −0.33 s, first in the chain (39.53 → 39.20 s). That is about the size of single-run spread: the two L1 runs read
    39.043 / 39.358 s in `/tmp/t1v/round1.txt`.
  - It is the most complex lever: 12 fields, a setter on `_path_pts`, the duplicated branch choice and the index shift. It also sits in the
    code t4 edits next.
  - Re-measure it last (c1 against c1 without L1, interleaved, two runs each). Keep it only if the saving holds; the other four levers
    (L2 L3 L5 M1) still clear 4 s on the prototype's figures (≈ 6.3 − 0.33 s).
- **Measure before and after in the same place.**
  - The HEAD baseline (228.31 s) was taken in `/tmp` `git archive` copies on the overlay filesystem. `/workspaces` is a btrfs bind mount.
  - Ph12 accepted mixing them, but this saving is smaller. Either run the after-figures in a `/tmp` copy of the changed tree too, or say where
    each was taken.
- **Proof (a) needs logs that survive.** `scripts/gate-time.sh` deletes its temp directory. Capture the after-runs with the keeping variant
  `/tmp/t1/tools/gate-time-keep.sh`, as the HEAD runs were.
- **Small gaps.**
  - The sweep's per-tick hash (Ph12 `diff_instr2.js`) has no `squad.role_of()` term; the `_run()` traces hash the whole frame, role included.
    Adding the role to the sweep row is cheap.
  - L4 and the fire-density share are acceptable as "tried, with figures". L4 measured +0.78 s and ±0.0 s. Fire density, 18.3 → 18.2 s, is
    the levers' proportional effect, not a lever of its own.
  - I see no plainly simpler exact lever. The remaining big item, `_derive_pass()`, is excluded by the brief. The other per-tick board walks
    (`_flanks_ready()`, `_rear_slot_*()`) read board membership, which is not the `_mates()` set, so `_mates()` cannot be reused for them.

---

# Round 2
VERDICT: APPROVED

Reviewed revision 2 of `3-plan.md` against HEAD (`/tmp/t1v/base`, byte-identical to `/workspaces` for the four files) and the revision-2 code in
`/tmp/t1v/final` (`/tmp/t1v/final.patch`). I read every changed hunk against the base code. I re-derived every proof-(b) comparison from the
`/tmp/t1v/diff/*.diff` files, and checked that `d_final` / `d_old` carry exactly the `final` / `base` production files and that each NC tree
carries the perturbation `tools/nc.js` names. I ran one extra small check: `test_heavy_gunship.gd` alone at `--fixed-fps 8`, twice per tree
(`/tmp/rv2_hg/`). Nothing under `/workspaces` was touched except this file.

**Summary.** Revision 2 answers R1–R4 and every round-1 recommendation. I found no stale-cache path for any real caller in the revision-2 code.
Every A/A and A/B comparison is 0 mismatches at both frame rates: sweep 190, traces 48, probes 15, for final/final2/old/old2. The new negative
controls show what round 1 asked them to show. What remains is non-blocking: one per-lever figure that has to be re-measured on the shipped
code, and three wording fixes.

## Round-1 items

- **R1, the late-join traces and NC4: answered.**
  - `/tmp/t1v/tools/test_zz_t1_late.gd` is the 12-trace set round 1 asked for:
    - both modes;
    - the squad written either right before `add_child` or 30 ticks before it;
    - three join offsets.
  - It hashes position, velocity, rotation, phase, pass fields, deadline / hold / loiter, `seek_target`, role, bursting and both pools' rounds.
  - `nc.js` NC4 removes all three bumps: `fighter_brain.gd:329-330` (the `_enter_tree()` bump), and `fighter.gd:37` and `:50` (the setter and
    `_ready()` bumps). Confirmed in `/tmp/t1v/d_NC4`.
  - Results: **6 / 48** trace digests differ from `final`, the test stays green. final vs old / old2 / final2: 0 / 48 at fps 60 and at fps 8.
  - Plan: build sequence step 2, the "(R2, review R1)" bullet.
- **R2, NC2 rebuilt on the kill traces: answered.**
  - `/tmp/t1v/tools/test_zz_t1_kill.gd` runs the 36 kill traces: V3 / W5, both modes, member 0 / 1 / 2 killed by `health.decrease()` at
    120 / 300 / 480 ticks.
  - NC2q drops only the queued clause of `_still_a_mate()` (`fighter_brain.gd:1920-1922`; confirmed in `/tmp/t1v/d_NC2q`). It gives
    **18 / 48** digests different, with the test green.
  - Risk 1 now says plainly that revision 1's NC2 changed 0 of 190 and that no trace added a mate.
- **R3, the contracts: answered.** All seven are in the plan's *Contracts* list and in step 5's DECISIONS entry. The code comments, checked in
  `/tmp/t1v/final`:
  - Shared, read-only returns: `_mates()` doc `fighter_brain.gd:1899`; `give_way_track()` doc `:1563-1564`.
  - Chain tracks into `_closest_on_horizon()`: doc `:2033-2034`, the read at `:2043`, and the caller's comment.
  - The branch selection: `give_way_track()` now calls `is_holding()` (`:1566`). Its branches follow `predicted_track()`'s order (`:1524-1543`).
    Its doc says "a change to its branches is mirrored here" (`:1563`). `predicted_track()`'s doc points back to it (`:1518-1519`).
  - The evaluation order: the reorder is gone. `var stops := _waits_for_window() and lead_in` (`:1592`) is base `:1501`'s order. On a hit the
    board is read exactly as before; on a miss it is read twice in a row. Contract 6 records this correctly: `_prune()` is idempotent at one
    instant, and nothing runs between the two reads that could free a member.
  - Who bumps the epoch: the bump moved into `FighterBrain._enter_tree()` (`:328-330`), so it does not depend on the host. `EnemyBrain` has no
    `_enter_tree()` that it would shadow (checked). The `roster_epoch` doc (`:249-254`) lists the remaining cases.
  - Step 7: the `# _clear_requests(), written out` marker is at `enemy_mover.gd:285`, and `step()`'s doc (`:224-226`) names all three inlined
    helpers.
- **R4, scope: answered.**
  - The plan's *Scope (R2, review R4)* section names `fighter.gd`, `squad_controller.gd` and `enemy_mover.gd`, says why each is needed, and
    cites the Ph12 t1 precedent.
  - Step 5 records the scope in DECISIONS.
- **Recommendations:**
  - **L1 re-measured last: done, but on the round-1 code.** `/tmp/t1v/logs/c1_*` against `c2_*`: 35.48 / 35.53 / 35.67 s against
    36.03 / 35.97 / 36.23 s. See N1 below.
  - **The same filesystem: answered.** Step 4 takes the after-runs in a `/tmp` copy, and states where `verify.sh` and `check-test-leaks.sh`
    were run.
  - **Kept logs: answered.** Step 3 uses `/tmp/t1/gate-time-keep.sh`, which exists. So do the HEAD captures `/tmp/t1/headrun{1,2}/gut.log`.
  - **Role in the sweep hash: answered.** `diff_instr3.js` hashes `squad.role_of(df)` and lane / side, pass count, the wait / stagger / REAR
    state and the path index.
  - **L4 and fire density: answered.** Both are recorded as tried, with their figures.

## Bit-identity of the revision-2 deltas (beyond round 1's lever-by-lever check)

- **The `_enter_tree()` move.** The brain enters the tree right after its host, inside the same synchronous `add_child()`. The `_ready()` bump
  (`fighter.gd:50`) still covers the moment the host joins `enemies`. So no `_mates()` scan can fall between joining and bumping.
- **`is_holding()` and the eager `_waits_for_window()`.** Both are pure reads, apart from the `_prune()` that base also ran at this exact call.
- **The remaining key inputs.** `_turn_sign` is only ever ±1.0 (`fighter_brain.gd:1015/1023`). `_path_pts` has exactly two writers, both whole
  assignments (`:1381`, `:1479`). No test writes `_path_idx`, `_turn_*`, `_SLIDE_CHAIN_TIMES` or `_HORIZON_TIMES`.
- **No subclasses or doubles.** No script extends `SquadController` or `EnemyMover`, and nothing in `tests/` doubles either.
- **The removed wrapper.** `_sprite_forward_angle()` is named nowhere outside `enemy_mover.gd` and old plan docs.
- **The proof-(b) logs** show no script errors or parse warnings from the changed files.

## New findings

**Blocking:** none.

**Non-blocking:**

- **N1. L1's −0.52 s was measured on c1, not on the code that will ship.**
  - What changed since the measurement:
    - c1 short-circuited `lead_in and _waits_for_window()` and tested `_hold_time` inline.
    - Revision 2 calls `is_holding()` (`fighter_brain.gd:1566`).
    - It evaluates `_waits_for_window()` on every straight-branch call, twice on a miss (`:1592`, then `predicted_track()` `:1543`).
  - On a straight-branch mate read by two fighters, the cost changes like this:
    - base: two board reads and two tracks;
    - revision 2: three board reads and one track.
  - The saving is probably still positive but smaller. The acceptance criteria want "the measured saving of each lever tried". Re-measure L1 on
    the revision-2 code (final against final without L1, interleaved, at least two runs each) before writing its figure into README. Drop L1 if
    the saving does not hold: it is still the most complex lever, and t4 edits this code next.
- **N2. NC3 does not show mismatches, but step 2 says every NC must.**
  - Measured: NC3 (the boost countdown removed) changes 0 / 15 probe digests and 0 / 190 sweep digests; 12 probe-file tests go red. No traced
    ship boosts.
  - So M1's boost path (`enemy_mover.gd:232` `_boost_left > 0.0` and the countdown) has no differential coverage. Only the suite's own asserts
    cover it.
  - The inline is term for term, so I do not ask for a new trace. Record NC3 as it is: blind to the differential, caught by the suite. Name NC3c
    (1 / 15, all green) as M1's differential control.
- **N3. Risk 4 mislabels the BROADSIDE row.**
  - The row is `test_heavy_gunship.gd:559-563`. It does not call `_fresh_idle_delta()`.
  - Run alone at `--fixed-fps 8`, it fails **deterministically and identically on both trees**: 43 % / 32 % against 0.8, two runs per tree, and
    the same probe DIFF digests (`/tmp/rv2_hg/`). The cause is the pinned 0.125 s idle delta.
  - In the batched runs it passed or failed depending on the files that ran before it.
  - It is not a tree difference and it is outside every hash. But Risk 4 should name it beside the `_fresh_idle_delta()` rows, as "fails on
    both trees at fps 8", rather than as the load flake.
- **N4. Put the whole of contract 1 in `predicted_track()`'s doc.**
  - Its doc (`fighter_brain.gd:1518-1519`) says only that "a new input must join that branch's key there".
  - Add "and a changed branch condition or order is mirrored in `give_way_track()`". `predicted_track()` is where a t4 editor starts reading;
    today that sentence sits only in `give_way_track()`'s doc.
- **N5. A doc that names a changed internal.**
  - `assault/scenes/enemies/fighter/ENEMY.md:129` says the give-way samples with `predicted_track(times, scale)`. After L1 the give-way reads
    mates through `give_way_track()`, which keeps that function's result.
  - Step 5's conditional "run `updating-project-docs` only if a doc names the changed internals" is met by this line. Update it by one sentence.
