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
