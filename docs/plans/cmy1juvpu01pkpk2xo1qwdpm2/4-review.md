VERDICT: CHANGES_REQUESTED

The design is sound and follows §2.5, §2.6 and §4.5. One required test cannot fail as written (finding 1), and one design statement is false in a
common state (finding 2). The fixes are text changes to `3-plan.md`; no redesign is needed.

## Findings

### 1. Blocking: the cap row (test 11) cannot fail at the default cap
The row puts the player "where two weapons bear" and asserts "never above 2". With two weapons bearing that holds with the gate deleted.

I measured today's ungated code: hull pinned at rotation 0, player 600 px off, 30 s per bearing, hangars and engine wrecked to enter each rung. Highest
number of mounts in TELEGRAPH / FIRE at once, by bearing off the nose, the same in both harnesses:

| Rung | 0 | 15 | 20 | 25 | 30 | 45 | 75 | 90 deg |
|---|---|---|---|---|---|---|---|---|
| `screen` | 1 | 1 | 2 | 2 | 1 | 1 | 1 | 1 |
| `underway` | 1 | 1 | 2 | 2 | 1 | 1 | 1 | 1 |
| `core_exposed` | 2 | 2 | **3** | **3** | 2 | 2 | 2 | 2 |

- The two batteries' arcs are disjoint (`carrier.tscn`, `traverse_deg_override` 150 at x +64 / -64), and the bank is held until `core_exposed`
  (`carrier_brain.gd:571`). So a cap of 2 bites only in `core_exposed`.
- "A beam counts as one" has no row that can fail either. In `underway` in Open Space the only other weapon bearing on a player within 20 deg of the side is
  the beam's own battery, which gate rule 1 already excludes.

**Fix.** In test 11:
- `core_exposed`, cap 2: player 20-25 deg off the nose, more than 450 px from the hull centre, so battery + bow + bank all want to fire. Name "gate not bound" as the
  mutation that must fail it.
- Beam counted: cap 1 in `core_exposed`, player on the beam's angle and beyond 450 px, so the bank wants to charge while the beam is lit. Mutation: beams left out of
  `committed_attacks()`.
- Keep `screen` and `underway` because the epic asks for each phase, but say they are not where the cap of 2 is proven. Run their cap 1 case at 20-25 deg (battery against bow).

### 2. Minor, needs a decision: the aim offset does not hold with one engine lost
The plan says the hull faces so that "the beam's line passes through the player". `_face_broadside()` ends in `_face()` (`carrier_brain.gd:433-457`), which, with exactly
one engine lost, lets the hull sag at `list_rate` 0.06 rad/s until it is `list_hold_deg` 10 off. At 775 px that is up to 135 px beside the player, against a hit reach of about
12 px plus the player's hurtbox. One dead engine is an ordinary way into `underway`, and test 8 checks the still player only with both engines.

**Fix.** State which wins and test it. Either the list keeps working during a beam (a benefit of killing an engine; then limit the claim to 0 or 2 engines and record it), or
the beam's aim bypasses the list while it warns or is lit. Add one row with one engine lost.

### 3. Minor: the sign of the aim offset is not written down, and one side could hide an error
The two sides need opposite signs. With `a = asin(40 / d)`, the slots at local y +40 and the nose at local +y:
- port: `nose = bearing.rotated(PI / 2 - a)`
- starboard: `nose = bearing.rotated(-PI / 2 + a)`

A wrong sign puts the line 80 px from the player. The plan gives only the magnitude, and "a still player 775 px off is hit" names no side, so an error on the other side would pass.

**Fix.** Write both formulas and run that row for port and starboard.

### 4. Minor: the 60 s rows do not say how they run in the crossing
"Both harnesses unless said" does not work for tests 6, 7, 8 and 11 as they stand. An unpinned hull crosses the view in about 9.5 s, and at rotation 0 the turn and aim rows mean
nothing. If the hull is pinned, the y matters: the existing `ASSAULT_PIN` (y 260, `test_carrier.gd:860`) is below the floor line (260 + 40 + 333 > 480), so no beam could ever start and
the "never both" and "one side only" assertions would hold for nothing.

**Fix.** Name the harness per row. Pin the crossing rows at a centre y between 0 and 107, and have each assert that at least one beam started. Mark test 8 (turn and aim) and test 5 as Open Space only.

### 5. Minor: the time budget is too low
The measurement above ran 86,400 hand ticks in about 9 s including start-up, so roughly 0.1 ms per tick before any beam work. Test 11 alone (3 rungs x 2 caps x 2 modes x 3600 ticks = 43,200) is over 4 s,
and tests 4, 6 and 7 add about 16,000 ticks. That is about 6 s against the stated "about 2 s", from 212.0 s with a ceiling of 219 s, and tasks t7 to t16 still have to fit.

**Fix.** Walk one carrier through the three rungs in one world, run cap 1 for the full 60 s only where it can fail (finding 1), and stop control loops as soon as they are satisfied. Correct the estimate.

### 6. Minor: gate rule 2 has a condition that does nothing
Rule 2 refuses while `_beam_waiting` "and the cap has room"; rule 3 refuses whenever the cap has no room. Together that is exactly "refuse while waiting, or while the cap is full".

**Fix.** Drop "and the cap has room" and its explanation. Behaviour is identical.

## Deviations from the epic
- **Aim offset: accept.** The premise is right: the slot is at local y 40 (`carrier.tscn`, `GunPort` (64, 40)), and `desired_nose()` points from the hull centre. Without it a player who stands still is
  missed every time. The turn cap still bounds the tip speed.
- **`flip_v` on the starboard lens: accept.** A half-turn plus a vertical flip equals the horizontal mirror; `flip_h` under a slot turned by PI would be upside down.
- **Crossing side choice: accept.** It matches the wording of §2.6, and a beam from the surviving gun still never covers the dead side.

## Checked and found correct
- **Crossing window.** Centre y 107: 107 + 40 + 90 x 3.7 = 480 = 720 - 240. The start tick does not tick the beam, so 222 ticks of fall match exactly.
- **Turn cap order.** The brain ticks before the mover steps, and `EnemyMover.step()` reads `max_turn_rate` then (`enemy_mover.gd:300`), so a cap written on the tick the beam lights binds that
  tick's turn. Fairness: 0.25 x 964 + 70 = 311; at 0.35 it is 407.
- **No deadlock.** `_beam_waiting` is recomputed every tick before the mounts and lasts only while the own battery is committed or the cap is full. At Easy's cap of 1 another mount can take the freed slot first, but
  only for one shot before its own cooldown, so the beam is delayed, not starved.
- **Endings.** `cancel()` then `tick(fade_seconds)` reaches OFF before the cover cast (`enemy_beam.gd:283`, `:302`), so it is safe inside a damage callback. `_on_module_destroyed()` returns early for non-engines
  today (`carrier_brain.gd:313`); the plan's change there is needed and works while suspended.
- **Gate seam.** `TurretMount` asks `telegraph_gate` last and only from TRACK (`turret_mount.gd:290`), so "a committed part may go on" needs no branch.
- **Both rungs in one call.** `BossPhaseDriver.evaluate()` enters every rung in order, so `underway` always arms the clock.
- **Existing tests.** Read by hand, not run against an implementation: the `test_carrier.gd` and `test_carrier_phases.gd` rows that lose two or more parts keep the player off the beam's angle, pin the hull below the
  floor line, or assert nothing a beam changes. `_turn_time` with both engines dead does meet a beam, but it ends well before the hull settles.
- **Later tasks.** Nothing here blocks the stern gun (t7), the ram (t10) or the level 1 cues (t15).

# Round 2

VERDICT: CHANGES_REQUESTED

The design is accepted as it stands, including the new aim rule. What is left is the test plan: one row added to settle round-1 finding 2 passes on the build it is meant
to reject, and one row passes with the guard it covers deleted. Both are one-line changes to `3-plan.md`. If they are made as written below, I have no further objection to the plan.

## Round-1 findings
| # | State |
|---|---|
| 1 cap row | Resolved: row 11 names 22 degrees beyond 450 px, an ungated control that must exceed 2, and a cap 1 beam row. One leftover contradiction, note A |
| 2 aim and the list | Decision made and right; **its test row cannot fail** (finding 1 below) |
| 3 aim signs | Resolved. I re-derived both formulas from nose = local +y, port = local +x, slot y +40; both are right. Both sides are tested |
| 4 harness per row | Mostly resolved: rows 7 and 11 are pinned at y 60 (60 + 40 + 333 = 433 <= 480). Rows 4, 6 and 8 still say nothing, note B |
| 5 time | Resolved: about 5 s is realistic, note E |
| 6 gate rule 2 | Resolved, note C |

## Findings

### 1. Blocking: the one-engine aim row (test 8, plan lines 65-66) passes with the list still winning
The row starts the hull 10 degrees off and asserts that the still player "is hit". From there today's list code turns the hull back by itself: `_face()` (`carrier_brain.gd:447-457`) starts correcting above
`list_hold_deg` 10 and turns at 0.175 rad/s, so the line sweeps across the player inside the 2.4 s it can hurt.

I replayed `_face()` and the mover's turn step (`enemy_mover.gd`, `max_turn_rate x delta`) outside the engine: 775 px, one engine, telegraph 1.2 s + grace 0.1 s, lit to 3.7 s, both beam sides, either engine dead, target
radius 5 and 14. Hits on the still player:

| Hull starts | Plan's rule | Aim heading, but the list still applied |
|---|---|---|
| 10 degrees off, either way | 5 | 1 to 3: **never 0, the row stays green** |
| exactly on the aim heading | 5 | **0 in all eight cases** |

**Fix.** Start that row with the hull already on the aim heading (`_correcting` false), or keep the 10 degrees and assert the number of hits (5, one per `rehit_interval`) instead of "is hit".
Run it for both sides, and name "the list still applies while a beam runs" as the mutation that must fail it.

### 2. Should be fixed in the same edit: "one side only" (test 6, plan line 63) holds with its guard deleted
There is one clock, a start sets it to `side_beam_period` 9.0 (floor 4.0), and a beam lasts 3.85 s. So the clock is never due while a beam runs, and deleting "no beam running" (line 29) changes nothing the row can see.
The row can only catch a build with one clock per side.

**Fix.** Set a private `side_beam_period` below 3.85 (for example 1.0) in this row, and assert that both sides started a beam.

## Notes, not blocking
- **A. Row 11 contradicts itself in Open Space.** It asserts beam starts "from `underway` on", but at 22 degrees off the nose the player is 68 degrees off the side's normal, outside the 20 degree arc, so no beam can start in
  `core_exposed` there. Assert starts in `underway` in both modes, and in `core_exposed` in the crossing (no arc test) or in the cap 1 part.
- **B. Say where rows 4, 6 and 8 run.** Row 8 is Open Space only: a crossing hull never turns (`_tick_cross()`, `carrier_brain.gd:468`), so its 0.35 control would be red there. Rows 4 and 6 need the y 60 pin in the crossing.
- **C. Deleting gate rule 2 (`_beam_waiting`) will keep every planned row green.** While the own battery is committed it does not ask, and while the cap is full rule 3 refuses. Mounts tick port, starboard, bow, bank
  (`carrier_brain.gd:566-571`), so the only earlier mount that can free a slot for a battery is the port one, for the starboard battery. The epic asks for the rule, so keep it, but ask the gate directly in one assertion
  (starboard beam due, cap full, then the port battery freed in the same tick), or record it as untested.
- **D. "An engine dying mid-beam" (row 8) cannot break the 0.25 cap.** One engine already means 0.35 x 0.5 = 0.175 (`turn_factor()`, `carrier_brain.gd:235`). To make it say something, assert 0.175 both while lit and after the beam ends.
- **E. Time.** 212.0 + about 5 leaves about 2 s under the 219 s ceiling for t7 to t16. Report the measured cost. Stopping early is fine for controls and "it happens" rows, but the epic asks the "never" rows (7, 11) for the full 60 s.
- **F. Row 2 must hold the hull's rotation.** Otherwise the new aim turns the line onto the player standing just outside the band.

## Checked and found correct in the changed parts
- **Aim.** Both formulas; the clamp covers d < 40; d = 0 already returns early (`carrier_brain.gd:435`). `_tick_screen()` and `_tick_panic()` both go through `_face_broadside()`, so one change covers both.
- **Turn cap.** Written after the beam is ticked and before the mover steps, so it binds on the first lit tick. The faster turn during the warning cannot hurt.
- **Fairness.** 0.25 x (88 + 900 - 24) + 70 = 311; at 0.35 it is 407.
- **Beam held by the cap.** With `_beam_waiting` set, only the bow or the bank can take a freed slot, once each before a cooldown: delayed, never starved, also at cap 1.
- **Blocked beam.** `_beam_waiting` needs a geometrically free beam, so below the floor line the battery is not held, as the epic demands. Row 10 catches the opposite.
- **Endings on a route.** `ModularHull.module_destroyed` reaches `_on_module_destroyed()` while the brain is suspended, and `died` is connected on the root.

# Owner decision (2026-12-25)

The two-round cap was reached with the design accepted and two test-row fixes outstanding; both fixes are in `3-plan.md`. The owner decided: **"Build it now"** - treat the reviewer's "no further
objection" as the approval and build from the amended plan; the build breaks the code on purpose to confirm that the two edited rows catch it.
