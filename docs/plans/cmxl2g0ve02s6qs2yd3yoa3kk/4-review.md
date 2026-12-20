VERDICT: CHANGES_REQUESTED

Review of `3-plan.md` (t15, the §42 acceptance replay) against epic §2.16, "For every task" and §8 of
`docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md`, the owner's acceptance criteria and the code. The structure is sound: the file layout,
the run machinery, the latch probes, the output discipline, and FULL as the chosen form. The cost measurement holds up. The untracked draft
`tests/integration/test_emergent_strike_group.gd` takes 2.18 s alone, and seed 7 gives 14 167 + 13 420 = 27 587 ship-ticks, inside the
plan's 2.2–2.8 s projection against ≈ 4.36 s of room. The problems are the following. Three of them make rows unpassable or unfalsifiable
as written, and one is a silent change to the approved player script.

## Blocking

1. **A5 cannot pass in both runs as specified; it is off by one tick.** In `missile_corvette_brain.gd:120` the `tick()` decrements
   `salvo_cooldown` before `_read_comms()` (line 128), and `_read_comms()` sets it to `min(c, boost_salvo_cooldown)` = 1.0 (line 155).
   The boost is posted in the director tick of tick k and read at k+1 (`squad_comms.gd:118` `flush()`). Sixty decrements of 1/60 then
   reach exactly 0 at k+61, which is 1.017 s after the post. That breaks the plan's "≤ 1.0 s after the boost message" bound.
   - If the remaining cooldown was already ≤ 1.0 s, the comms-on run telegraphs on the same tick as the control, and the control's
     "later" fails. So with the post as the reference and a strict ≤ 1.0 s, at most one of the two claims can hold.
   - Measure from the corvette's own read: its `react` entry for PLAYER_BOOSTING (`reacted()` → `note_reaction()`, `squad_comms.gd:176`),
     or the post + 1 tick, and state that tolerance. The epic allows this: "windows measured by t15 and stated with a tolerance".
   - Make the control claim one falsifiable statement: the control's next TELEGRAPH after P2 comes later than the comms-on one, with its
     kind recorded. The plan's current wording ("≠ DUMB or later; at least one of the two differs, both are asserted as recorded") is not
     one claim.
   - Note that `_roll_kind()` (line 427) with `choose_kind()` against a fast player often yields DUMB anyway. Timing is therefore the
     real distinguisher. On seed 7 both runs telegraphed DUMB on tick 379.

2. **The P3 turn-back speed has been changed outside the plan.** §2.16 and the plan both fix P3 at −H × 300 px/s. The draft uses
   `TURN_BACK := 150.0`, overridable through `T15_TB` and marked `# DEBUG-T15` (draft line ~41). I ran the draft at 300
   (`T15_TB=300`): on seed 7 **both runs fail P3**, because "the Razor never entered WINDUP / FEINT_WINDUP within 6 s".
   - Since the control fails too, the cause is the geometry, not the reaction. The player script is the approved design; it is not a
     §8 number that may be tuned.
   - The plan must say what happens next. One option is the seed sweep at 300 px/s first. The other is to record the deviation in
     DECISIONS with the measurement (300 fails P3 on seed N…) and make it visible to the owner, or ESCALATE.
   - Either way, the `OS.get_environment("T15_SEED" / "T15_TB" / "T15_DUMP")` reads and the `T15_DUMP` per-30-tick dump, which bypasses
     `OS.is_stdout_verbose()`, must not ship.

3. **A4's fallback branch lets the row pass without proving anything.** The plan says: "if it was not [in APPROACH] … asserts the drain
   rule instead (kind unchanged)". With that branch, A4 holds on a seed where the bomber never reacts.
   - `bomber_brain.gd:185–196` only reacts in APPROACH and not while `_capturing()`. Make "in APPROACH and not capturing on the read
     tick" an asserted precondition of the pinned seed, as the draft already does at line ~865, and delete the branch. The owner's
     criterion is that the control differs on A4 in the full form.
   - Also state that the comms-on kind before the read must not be MINE. Otherwise "MINE the next tick" cannot distinguish a re-choice
     from the bomber's own choice (`ordnance_kind` starts as MINE, line 94).
   - On seed 7 (draft at 150 px/s) the control was already MINE ("1 -> 1"), and A8's control Razor also stopped inside the rear sector.
     The seed sweep is the right tool, but these rows must be able to fail.

4. **The plan does not say how two inputs are observed, and the event log does not record them.** `SquadComms.log` entries are
   `[time, "post"|"react", type, id, kind]` (`squad_comms.gd:113`, `:179`), with no `value` and no grants.
   - **A9's 0.75 / 0.60 value:** this needs the `Message` objects, e.g. a per-tick `comms.unread(ALLY_DAMAGED, -1, cursor)`.
   - **A7 / P4's "first TARGET_MARKED granted to a fighter":** the TARGET_MARKED `react` entry is logged at the *claim request*
     (`fighter_brain.gd:1002–1003`), not the grant. Grants live only in `Message.grants` (`squad_comms.gd:227`) and are reachable through
     `FighterBrain._claim_msg` while it is non-null (it is cleared on resolution, line 933).
   - **Ids:** posts and reacts made by a brain carry the **brain's** instance id. Encounter posts (`_post_damaged`, `_on_member_died`,
     `encounter.gd:382`, `:423`) carry the **ship's** id.
   - The draft does all of this (lines ~485, ~594–607). The plan's "What is recorded" list must state it, because P4's start condition
     depends on it.

## Should fix

5. **The control windows are tied to comms-on ticks.** A2 uses "the same window" and A4 / A5 use "the same tick". That is valid only
   while both runs are identical up to P2. Make it an asserted guard (P2 tick equal in both runs, as the draft's
   `test_both_runs_play_the_whole_script` does) and say so in the plan.
   - State A2's window exactly. The swarm reads at post+1 (`swarm_drone_brain.gd:250` `_boost_window_open`), so the window is ticks
     post+1 … post+179. The plan's "[boost, boost + 3.0 s)" includes the post tick, on which the drone still aims at `target.position`.

6. **A6 as worded is vacuous.** The sniper spawns `PLAYER_BEHIND` 1400 px away (`encounter_catalog.gd:213`, `:247`), so "beyond 1200 px
   at least once" holds at spawn. Restrict it to after its first LOCK / RELOCATE, as the draft does.

7. **Process and figures (acceptance criterion 1):**
   - The test file already exists, untracked, while neither `tests/README.md` → *Gate time* nor
     `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` has a t15 entry. Record the baseline pair, the prototype µs/ship-tick, the
     projection and the form there first. Treat the draft as the prototype.
   - The baseline pair is 232.518 / 232.764 → 232.64 s, so the room is ≈ 4.36 s, not "≈ 4.5 s". Fill in "run 2".
   - Name the DECISIONS path.

## Checked and fine

- The latch probes exist: `latch_was_breach` (`fighter_brain.gd:284`, set at line 1302), `reactions_flown` (incremented in
  `_spend_reaction`, line 905), `_reaction_kind`, `_pass_from_reaction`, `_latched`, `pass_kind`, `_lead`, and `REACTION_LEAD` /
  `LEAD_MAX` / `REACTION_HOLD`.
- The A3 "no FRONTAL derivation" observation is sound for a squad LEAD. The slot kind is either kept or dropped by `_drop_slot_kind()`
  (line 846), and the loiter `_slot_ignored()` path is a solo's.
- These fields exist: `approach_aim` (`swarm_drone_brain.gd:169`, `:340–342`), `_hold_at` (`razor_drone_brain.gd:190`, set at
  `_stop_point()` on WINDUP / FEINT_WINDUP entry), `ordnance_kind`, `salvo_kind`, `ward` / `repaired(ward, amount)`
  (`support_ship_brain.gd:50`, `:107`), `door_changed(module_id, door)` (`carrier_hangars.gd:33`), `lifecycle()` incl. REGROUPING
  (`anchor_idle.gd:27`, `:202`), and `phase_changed` on every family used.
- The A10 / A11 mechanics match the code. `_regroup_survivors()` runs synchronously in `died` and skips bespoke members
  (`encounter.gd:456`). `_tick_reinforcements()` runs in the same director tick, after the flush that sets `formation_broken`
  (`encounter_director.gd:358`).
- Hand-ticking without frames is faithful enough for these rows:
  - Spawns, adoption and hangar children are synchronous (`_with_capture`, `_adopt`).
  - `BulletPool` is synchronous apart from the deferred `_recycle`, which becomes a no-op after a direct `_recycle()`.
  - `support_ship_brain._line_clear()` casts with no hazards present.
  - Projectiles never move, which no row reads.
  - My runs of the draft printed no pool-exhaustion warning.

# Round 2
VERDICT: CHANGES_REQUESTED

Review of the revised `3-plan.md` (Round 2) and the built `tests/integration/test_emergent_strike_group.gd`, checked against epic §2.16, the
owner's two decisions of 2026-12-14 and the code. I ran the file alone twice (`--verbose` for the event log, and quiet). Both times it passed
19 / 19 with 81 asserts, GUT `Time` 2.58 s. The quiet output is 2 677 bytes: two summary lines and no dump. No production file is changed
(`git status`). Both owner decisions are applied faithfully:
- P3 is `TURN_BACK := 300.0` (test :45).
- P1 waits for `corvette_holding` (:260). The corvette enters HOLD_ARC at 190 and P2 starts at 191.
- A8 asserts only the comms-on sector and that the control Razor attacked after P3 (:985–989). The rows it relies on exist:
  `test_razor_drone.gd:971` (eight seeds, with a comms-null control that must leave the sector at least once).

Two of the findings below concern the substance of the test: A3's latch evidence (1) and the missing README record (2). The rest are small.
None of them needs a new seed sweep or a new timing measurement.

## Blocking

1. **On seed 9, A3's latch belongs to the mark, not the boost, and the replay does not say so.**
   - In `fighter_brain.gd`, the boost read at tick 192 writes the LEAD's slot at `PREC_BOOST` 1 (:960–968).
   - The first mark is granted at 240. At tick 241 `_land_mark_grant(-1)` (:1018–1021) rewrites the slot at `PREC_MARK` 4 (:205–208,
     `_write_slot` :864–884). It writes the same kind (FLANK_LEFT) and the same `REACTION_LEAD`, and it resets `_reaction_type` and
     `_reaction_read_at`.
   - So the 930 latch, which A3 asserts (test :832–846), spends a TARGET_MARKED reaction. It is the same latch A7 asserts for fighter0
     (:938–946).
   - What actually ties A3 to the boost is the slot-kind trace over ticks 193–240 (:850–861) and `lead_boost_read` (:588). The boost
     reaction's lead is never checked, and neither is the claim that it survives to a latch. A regression in the boost write's lead, for
     example, passes this row.
   - The A3 control (FRONTAL at 0.8) cannot tell the two apart, because the control has neither message.
   - DECISIONS ("the LEAD's breach-free A3 latch 930") and plan :100 present 930 as the boost's latch.
   - Fix (cheap): add `_reaction_type` and `_reaction_lead` to the slot trace (:579). From read + 1 until the slot's type changes (or the
     latch, whichever comes first), assert `_reaction_type == PLAYER_BOOSTING` and `_reaction_lead == REACTION_LEAD`, as one per-tick
     check. Then state in the plan's A3 row, the test comment and DECISIONS that on seed 9 the higher-precedence mark grant takes over the
     slot at 241 with the same kind and lead, so the A3 and A7 latches of the LEAD coincide.
   - Alternatively, pin a seed where the LEAD's A3 latch comes before any grant to it. I do not require that.
2. **Acceptance criterion 1 is half done.**
   - `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` has the t15 entry, with the room 4.36 s, 53.7 / 59.5 µs, the projection, FULL and
     the seed reasons.
   - `tests/README.md` → *Gate time* has no Ph14 t15 row (the last row is t14, :928). Plan :125 says that build step 1 writes it "with this
     round".
   - Write the room, prototype, projection and form row now. The after-figure can follow when the timing run ends.

## Should fix

3. **A11's door bound is one tick looser than both the plan and the test's own comment** (test :1102–1104).
   - The check is `>= CARRIER_DOORS - DT`, so an OPENING at 2.983 s passes.
   - The comment says the carrier's clock starts at spawn + 1, which makes 3.0 s land exactly on spawn + 180. That is what was measured
     (1729 − 1549).
   - Plan :108 and :110 state no tolerance for the doors, and the owner's criterion says "not open before 3.0 s".
   - Drop the `- DT`, or state the tolerance in the plan.
4. **A4's control reads the comms-on run's kind before the read** (test :889, :893–894).
   - The identical-up-to-P2 guard (:753–761) compares phase and join events only, not `ordnance_kind`.
   - Add `_bomber_kind_at(_off, read - 1) == kind_before` so the control's claim stands on its own record.
5. **A7's "control: no claims" is true by construction.** The recorder collects `_claim_msg` only when `comms != null` (test :595), so
   `_off.marks` is always empty (:951).
   - Either read `b._claim_msg` whatever `comms` is, or say in the comment that this half is structural.
   - The real A7 control is the LEAD's FRONTAL at `LEAD_MAX` after the first LOCK (:955–961), which matches §2.16.
   - Note the measurement: the control's mate latches FLANK_RIGHT at 0.8 (1287), so fighter1's A7 difference is `_lead` alone. §2.16 asks
     only for the LEAD, so no change is needed there.
6. **The plan carries stale state.**
   - "Measured findings before round 2 … waiting for the owner" (:155), "Owner decision requested (NEEDS DECISION, attempt 2)" (:180) and
     "Attempt 3 … The draft is parked … It still has the DEBUG-T15 environment hooks" (:182–193) all describe a situation that no longer
     exists. The decisions are made, `draft_test_emergent_strike_group.gd.txt` is deleted in the working tree, and the file has no hooks
     (grep: no `get_environment`, `FileAccess`, `DEBUG` or `T15_`).
   - Mark these sections as history, or fold them into *Owner decisions*.
7. **Cosmetic:** `rising = spawn + 1 + i` (test :1096). `dist[0]` is recorded on the spawn tick, so the reported tick is one too late.

## Round-1 findings: resolved

- **R1-1 (A5):** the reference is the post + 1 tick, and the control claim is one strict "later" (plan :102, test :906–916).
  - Measured: comms on, DUMB at 252 (post + 61); control at 273.
  - `missile_corvette_brain.gd:120/128/155` confirms the 1-tick latency.
- **R1-2 (P3, hooks):** 300 px/s is restored, and the environment hooks and the per-30-tick dump are gone. The only full-log print is
  behind `OS.is_stdout_verbose()` (:83). One stale reference is left in the plan (finding 6).
- **R1-3 (A4):** the fallback branch is deleted. The preconditions are asserted: read in APPROACH (:885) and kind before ≠ MINE (:890).
  - `bomber_read` is keyed on `_react_at`, which only `reacted()` sets, and `bomber_brain.gd:185–190` reacts only in APPROACH and only
    while not `_capturing()`. So this is a real precondition, not a skip.
- **R1-4 (observation):**
  - ALLY_DAMAGED values come from `comms.unread(…, -1, cursor)` (:487). `squad_comms.gd:137` is side-effect free.
  - Grants come from `_claim_msg` / `Message.grants` (:595–612).
  - Labels resolve both ship and brain ids (:631).
- **R1-5 (control windows):** P2 is equal in both runs and the pre-P2 events are identical line for line (:750–761).
  - A2's window is post + 1 … post + 179 (:560). This matches `swarm_drone_brain.gd:251` (`< 3.0 s`).
- **R1-6 (A6):** the row now counts only after the first LOCK (:515).
- **R1-7 (process):** DECISIONS is done; README is not (finding 2).

## Checked and fine

- Every other per-step row can fail:
  - A2, both runs: the player moves on every tick of the window, so lead 0 and lead 0.6 differ by about 250–420 px.
  - A9: the trailing post is 0.60 at 1420 = P4 + 30, the ward switches at 1421, and the repair of +4 lands at 1548. `gained` is the real
    health gain (`support_ship_brain.gd:709–715`). The control's ward stays the corvette.
  - A10: ALLY_DESTROYED and FORMATION_BROKEN fall on kill tick 1549. Fewer than 3 regroupers fails the row, and so does any lifecycle drift.
    The control is checked over every tick from its kill.
  - A11: the carrier spawns on the kill tick, OPENING at +180 and LAUNCH at +228. The children's membership and channel are checked after
    the run.
- The P4 gating matches §2.16 in both runs:
  - Comms on: P4 = 1390, after 930 (A3) and 1389 (both claimants).
  - Control: P4 = 997, after the LEAD's 996.
  - Caps are measured from the message, and a reached cap sets `a3_cap` / `a7_cap`, which the rows fail on.
  - P4 never wounds the ward: bomber0 is the ward on, missile_corvette0 off, and fighter0 is wounded in both runs.
- The player is still from P3's end to P4: one per-tick check over `player_vel`.
- Output discipline: one summary per run; `_check` dumps at most 100 + 100 lines once per run label and prints one line for each later
  failure; per-tick rows are single assertions that name the first tick and the count.
- No awaits. Worlds are freed with `free()` before the next run is built, so the mines registered by the on-run cannot reach the control
  (and the pre-P2 guard would catch it if they did). The `set_meta` lives on nodes the run itself frees. No static or autoload state is
  written.
- Cost: 31 917 ship-ticks and 2.58 s alone, in line with the plan's 2.45 s and the 4.36 s of room. The two-run suite figure is not mine to
  judge.

# Round 3 (fix confirmation)
VERDICT: APPROVED

This pass only confirms the round-2 fixes. I re-ran `tests/integration/test_emergent_strike_group.gd` alone: 19/19 passed, 86 asserts,
GUT `Time` 2.48 s. The summary lines are unchanged: comms on 1 807 ticks, control 1 387 ticks.

1. **A3/A7 overlap: fixed, and the new check can fail.**
   - The slot trace now records `_reaction_type` and `_reaction_lead` (test :583–584).
   - The new boost-owned span check (test :866–887) covers the ticks from the read until the slot's type first changes, with the latch as
     the latest end. Every tick in that span must have type PLAYER_BOOSTING, the flank opposite the mate and `REACTION_LEAD`, and the span
     must not be empty.
   - It fails in three cases:
     - The boost write lands no type: the span is empty.
     - The boost write lands the wrong flank: n > 0.
     - The boost write lands the wrong lead: n > 0.
   - It still fails in those cases even though the mark grant at tick 241 rewrites the slot with the same kind and lead
     (`fighter_brain.gd:864–884`, `:1018–1021`).
   - The overlap is disclosed in plan :100 and :169–174, in the test comment at :866–868, and in DECISIONS (the t15 entry, "A3 and A7 share
     the LEAD's latch on seed 9").
2. **README *Gate time* row: still pending.** It waits for the running timing measurement, as the coordinator stated, and is tracked in plan
   :175 and in build step 3. It must be in place before the task closes. This does not block the test plan.
3. **A11 door bound: fixed.** The check is now `>= CARRIER_DOORS - 1e-9` (test :1150), so an opening at tick 179 fails. The measured opening
   is +180 ticks. Plan :108 now reads "not before exactly 3.0 s".
4. **A4 control: fixed.** The control's own kind on read − 1 must equal the comms-on kind there (test :920–921). Its kind on read + 1 is then
   compared with that own value (:922–923).
5. **A7 control: fixed.**
   - The vacuous "no claims" check is gone.
   - `test_a7_control_the_claimants_fly_their_role_passes_at_lead_max_after_the_lock` (test :980–997) asserts:
     - the LEAD flies FRONTAL at `LEAD_MAX`;
     - each comms-on grantee's first non-breach latch after the control's first LOCK flies its role pass at `LEAD_MAX` (`_role_pass` :1000).
   - It can fail: a missing latch fails, and a REACTION_LEAD or off-role kind fails.
   - `_p6_due` keeps the control running until those latches, capped at `REACTION_HOLD` (test :410–418). It reads `_on.first_grant`, which
     is set because `before_all()` replays comms-on first. Labels follow the spawn order, which is guarded by the identical-before-boost row.
   - Nit, no change needed: fighter0 is both the LEAD and a grantee, so the control checks it twice.
6. **Stale plan sections: fixed.** They are replaced by *History (resolved)* (plan :155–166).
7. **Carrier rise tick: fixed.** It is now `rising = spawn + i` (test :1143).
