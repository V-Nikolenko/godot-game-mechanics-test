# The Carrier's side beam and its attack gate (Phase 18 t6)

Builds §2.6 and §4.5 of the approved epic plan. This file fixes only what that plan leaves open.

## Problem
Standing off the Carrier's flank costs the player only small bursts. From `underway` the flank should burn a long beam at them: 1.2 s of warning line, 2.5 s lit, slowly following. Shooting that side's gun away must end it for good.
And nothing today stops the Carrier's weapons from all charging together.

## Design

**Scene.** `carrier_side_beam.tscn` as §2.6 lists it. In `carrier.tscn` each gun part gets `BeamSlot` (`Node2D`; port (24, 0), starboard (-24, 0) with rotation PI) holding `SideBeam` and `Emitter` (`Sprite2D`, `beam_emitter.png`).
The starboard `Emitter` sits under a slot turned by PI, so it uses `flip_v`: half-turn + `flip_v` = the horizontal mirror §2.4 asks for (`flip_h` there would give an upside-down lens).

**Config** (flat): `side_beam_first_delay` 1.0, `side_beam_period` 9.0, `side_beam_arc_deg` 20, `side_beam_range` 1000, `assault_side_beam_floor` 240, `side_beam_turn_cap` 0.25, `max_concurrent_attacks` 2.
Tags: `side_beam_period` lever `cooldown`, floor 4.0; `max_concurrent_attacks` values [1, 2, 3, 3].

**`Carrier`**
- `_build_side_beams()` right after `_build_weapons()`: `setup(self, _owner_group)` on both beams, hands them to the brain (`bind_side_beams({gun id: beam})`), and connects `died` to `cancel_side_beams()`.
- A gun's `destroyed` hides its `BeamSlot` (a lens on a wreck would lie).
- `side_beam(part_id) -> EnemyBeam`; `cancel_side_beams()` forwards to the brain, for the route actions.
- Snapshot: `attacks` gains the beam-armed flag; constant false on a route.

**`CarrierBrain`**
- *Order in `_tick_weapons()`*: tick ring and beams, step the beam clock, write the turn rate, then the mounts, the pulse, the lights. A beam started on a tick is not ticked on it (the ring's rule), so its telegraph lasts its full length.
- *Clock.* `on_boss_phase(UNDERWAY)` arms it at `side_beam_first_delay` (once). It counts only while fighting (the mounts' own `fighting` test: Assault, SCREEN or PANIC, with a player), in and out of view. Due at `<= 1e-6`; a start sets it to
  `side_beam_period`; otherwise it waits at 0. (Fortress adds the overshoot; here a start after a wait should not come a tick early.)
- *Candidate.* The live gun on the player's side of the hull (`to_local(player).x >= 0` = port, so a tie is port); if that gun is dead, the other one. In Open Space the arc test then refuses the far side. In the crossing there is no arc test, so with one gun
  left its beam still comes, on its own side: read literally from §2.6 ("the live gun whose side is nearer"), and still safe for the dead side.
- *May start:* no beam running; Open Space: arc and range from the hull centre; crossing: centre in view and `beam.global y + assault_cross_speed x (telegraph + active) <= view bottom - floor`, the seconds read from the beam.
  Then its battery is not in TELEGRAPH / FIRE and `committed_attacks() < max_concurrent_attacks` (review note 2 of the epic).
- *Gate.* `attack_gate_for(part_id)`, bound in `bind_weapons()` for `gun_port`, `gun_starboard`, `bow`, `dorsal`:
  1. false while this part's own beam is in TELEGRAPH or ACTIVE;
  2. false while this part is `_beam_waiting`. `_beam_waiting` is set by the clock step, each tick, to the gun whose beam was due and geometrically free but was held by its own battery or by the cap; else `&""`.
     Held by the cap, the battery would be refused by rule 3 anyway; the rule matters when an earlier mount frees a slot in the same tick: it goes to the beam next tick, not to its battery;
  3. `committed_attacks() < max_concurrent_attacks`.
  "A committed part may go on" needs no branch: one mount per part, and a mount asks only before it commits. `committed_attacks()` = mounts in TELEGRAPH / FIRE + beams in TELEGRAPH / ACTIVE.
- *Turn.* `_turn_rate()` = `max_turn_rate x turn_factor()`, capped at `side_beam_turn_cap` while a beam is ACTIVE; `_apply_limits()` uses it too, so an engine lost mid-beam cannot lift the cap.
- *Aim (small addition).* The beam lies 40 px nose-ward of the hull centre, but the ship points its side at the player from the centre, so a beam would pass 40 px beside a player who stands still, every time. While a beam warns or is lit
  the hull therefore faces so that **the beam's line** passes through the player: with b = unit(player - hull centre), d the distance and a = asin(clamp(slot y in hull coordinates / d, -1, 1)), the nose goes to
  `b.rotated(PI/2 - a)` for port and `b.rotated(-PI/2 + a)` for starboard (without a: `desired_nose()`'s own two headings). It also keeps that side turned to them instead of re-choosing a side.
  **The aim wins over the list:** with one engine lost the hull faces the wanted heading directly while a beam runs (at the halved turn rate); the sag, up to 10 degrees or 135 px at 775 px, resumes after it.
  Fairness is untouched: the rate cap bounds the tip speed. Logged in DECISIONS.
- *Ending.* `_end_beam(beam)`: `cancel()`, then `tick(fade_seconds)` if fading. Called for a gun in `_on_module_destroyed()` (runs suspended too), and for both in `_silence_weapons()` (EMP, suspension) and `cancel_side_beams()` (death, route end). Then the
  turn rate is written again. The clock keeps running: a cancelled beam costs its turn.
- *Lights:* a warning beam counts as charging, a lit one as armed.

**Route.** `side_beam(side = &"port")`: `describe()` duration telegraph + active + fade from the scene through `export_of_scene`. Refused: unknown side, wreck, out of view, **any** beam not OFF (never both sides), that side's `battery` cue active.
`battery` is refused while its side's beam is not OFF. `setup()` clears every mount's `telegraph_gate`. `tick()` ticks both beams; `cancel()` ends them; the light rules as above. Like the ring, a started beam is not stopped by leaving the view.

**Rejected.** A beam `TurretMount` variant (`BEAM_CANNON`): it would aim itself, and §2.6 wants the hull to be the aim. Evaluating "would start" from scratch inside the gate: needs the target there, and the clock step already knows.

## Build sequence
1. Beam scene, config, `carrier.tscn`, root wiring. 2. Clock, gate, turn, aim, endings in the brain. 3. Route cue. 4. Difficulty tags and inequality. 5. Mutation pass, whole gate, leaks, gate time. 6. Docs.
Tests for each step are written before it.

## Test plan
New `tests/integration/test_carrier_side_beam.gd`; hand-ticked at 1/60, both harnesses unless said.
1. **Scene and config** numbers as authored; both slots; the lens mirrored; the line of each beam leaves its own side (both directions checked).
2. **Warning and hit.** The player stands on the line: unhurt for 1.2 s + grace, then 14; one standing `hit_half_width + r + 1` px off it is not hit (control: 1 px inside is). Hull and part HP unchanged, a drone in the owner group unhurt, another enemy hit. The hull's rotation is written back every tick
   (or the aim would turn the line onto the player standing just outside it).
3. **Its gun dies** while due, warning, lit, fading: OFF, invisible lines, no hazard, lens hidden, in the same call; no later beam from that side; the other side still fires. An EMP, a suspension and death: the same for warning and lit.
4. **Arming** (both harnesses, the crossing pinned at y 60). None in `screen` for 12 s at the beam's angle; after two parts, exactly 1.0 s; then every 9.0 s; both rungs in one call still arm once.
5. **Open Space geometry.** 19.5 / 20.5 degrees, 999 / 1001 px. A clock waiting at 0 starts on the tick the player comes inside.
6. **One side only** (both harnesses, the crossing pinned at y 60): a private `side_beam_period` of 1.0, so the clock is due again while a beam still runs, the player changing sides every 3 s for 20 s; never both, and both sides
   started a beam. Mutation that must fail it: "no beam running" deleted from the start conditions.
7. **Own battery** (in the crossing the hull is pinned at y 60: in view and above the floor line; the row asserts that beams started). Never both committed over 60 s with the player on the beam's angle, both keep firing, and each beam start is at most (one burst + 2 ticks) after its due time. A battery in FIRE holds a due beam. **Gate rule 2 asked directly:**
   cap 1, starboard beam due, the port battery's slot freed inside the same tick: the starboard battery does not take it, the beam starts on the next tick. Mutation: `_beam_waiting` deleted.
8. **Turn** (Open Space only: a crossing hull never turns). Player circling fast: rotation per tick <= 0.25 x DT on every tick with the beam lit; without a beam 0.35 is reached (control); an engine dying mid-beam on a private `max_turn_rate` of 0.7 (half of it, 0.35, is still above the cap, so an
   uncapped `_apply_limits()` fails; at the shipped 0.35 one engine means 0.175 and the row could not fail). **Aim:** a still player 775 px off takes **all 5 hits** (one per `rehit_interval`), on the port and on the starboard side, with both engines
   and with either one lost, the hull starting 10 degrees off. Mutation that must fail it: the list still applied while a beam runs (1 to 3 hits then, the reviewer's replay).
9. **Fairness** read from an instance: `cap x (|slot x| + length - tip_grace) + max_speed <= 360`, telegraph rule and rehit rule of `BEAMS.md`; synthetic cap 0.35 fails.
10. **Crossing.** Two parts wrecked at spawn above the view: exactly one beam, started with the centre in y 0..107, gun above the floor line on the last lit tick. Wrecked at y 110: none. Boundary y 107 / 108 with the clock already due.
    **Blocked beam:** in that last case the battery still telegraphs and fires.
11. **Cap** (hull pinned as in 7; committed parts counted by the test from mounts and beams, not from the brain), over 60 s in each phase, the player spending 5 s off the bow (22 degrees) and 5 s off the side in turn, so that Open Space beams start too; beam starts asserted from `underway` on:
    - default cap 2: never above 2 in `screen`, `underway`, `core_exposed`. In `core_exposed` the player stands 22 degrees off the nose beyond 450 px, where battery, bow and bank all bear and three commit without a gate: a control run with the mounts' gates cleared must exceed 2.
    - **a beam counts:** cap 1 in `core_exposed`, player on the beam's angle beyond 450 px, where the bank bears: never above 1, no bank salvo starts under a warning or lit beam, and beam, bank and battery all still fire.
12. **Route**, real `WaveManager`: the cue fires in `screen`; warns, lit, OFF at 3.85 s; refusals (unknown, wreck, out of view, beam running on either side, own battery cue; battery during its beam, other side's battery allowed); a gun lost mid-beam; route end
    and EMP end it; identical log on two runs; `describe()`; never autonomous in `underway`.
13. **Difficulty:** the inequality at all four levels and failing at 3.0; per-level table rows in `test_difficulty_heavies.gd`; `test_carrier_phases.gd` still holds with the longer `attacks`.

Boundaries: 7, 5, 9 and 10 name theirs.

## Risks
- `test_emergent_strike_group.gd` (seed 9) must stay green unedited. The epic's reviewer ran a cap of two there: green. The gate draws nothing, the beams draw nothing.
- Existing Carrier rows at a side angle in `underway` / `core_exposed` may now meet a beam. They stay unedited where possible; a row that needs a quiet beam sets a private `side_beam_first_delay`, and that is reported.
- GUT ceiling 219 s, last at 212.0 s: this file may cost about 5 s. Long rows share worlds and stop early once every asserted event was seen; the 60 s rows are the ones to shorten first if the ceiling is near.

## Out of scope
Stern gun, missile and stern cues, density (t7); `overload` and its ram (t10); level 1's cues (t15). The gate accepts further ids by being bound to another mount.

## Review round 2 - what changed (4-review.md, CHANGES_REQUESTED; written after the two-round cap, for the owner to decide)
Test plan only, the design is untouched: finding 1 (row 8 counts 5 hits, both sides, either engine), finding 2 (row 6 with a period of 1.0, both sides started), notes A (row 11 alternates the player's place), B (rows 4, 6, 8 name their harness),
C (gate rule 2 asked directly in row 7), D (row 8's engine loss made able to fail) and F (row 2 holds the rotation). Note E: the measured time is reported.

## As built
The owner approved building from this text (see `4-review.md`). No departure from the design. The build broke the code on purpose in 49 ways: 45 were caught at once, and four rows were sharpened to catch the rest (the
first burn's exact tick, `core_exposed` arriving in the middle of the wait, the crossing's living side burning with the player on the dead side, the full turn rate during the warning). The two rows the last review was about fail as they
should: the list applied under a beam (row 8), two beams at once (row 6).
