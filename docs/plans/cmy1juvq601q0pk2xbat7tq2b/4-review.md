VERDICT: CHANGES_REQUESTED

The structure is right: `RamCycle` / `RamLane` / `WakeTrail` are reused unchanged, the root / brain split is correct, and the rung only writes flags.
Four things need a decision or a line in the plan first. All are small. I read the code and did not run the suite; the numbers marked *(sim)* come from
a stand-alone re-implementation of `Steering.arrive()` and `EnemyMover.step()` with the shipped config values.

## Blocking

**1. Holding the ring makes it fire on the first tick of nearly every recovery.** (`carrier_brain.gd:633`, `:668-675`; `carrier_config.tres` `pulse_cooldown` 5.0, `panic_pulse_factor` 0.5)
`_pulse_left` keeps counting during a cycle. From `core_exposed` on the pulse period is 2.5 s, while the wait for a running ring (2.17 s) + wind-up (1.2 s) + shortest charge (0.43 s)
is already 3.8 s. So the ring is always ready when RECOVER starts, and the plan lets it start there. A player who sidestepped correctly is about 200 px behind the
stopped hull centre (`ram_overshoot` 200) and 108 px to the side, well inside `pulse_trigger_range` 340. The telegraph (1.0 s) and the band to r 420 (1.17 s) then
cover the whole 2.0 s of RECOVER. Epic §2.10 calls that window "the moment to finish the core", and the plan bans a new beam in RECOVER because "the ship should be safe to approach then".
*Asked:* hold the ring to the end of RECOVER too (the simplest fix: one condition for beam and ring), or state in DECISIONS why the ring is wanted there. Add the matching row; test row 7 covers only wind-up and charge.

**2. "With no engine it stays put and shoots" (epic §2.10) is dropped without a word.** (`carrier_brain.gd:276-277`, `:356`, `:465-475`)
With both engines dead the plan returns to PANIC, and PANIC still retreats at `max_speed` x `no_engine_speed` = 28 px/s. Test row 5 says "-> PANIC in the call, ... 15, still", which the next tick contradicts.
*Asked:* either hold position in `overload` with no engine (request zero velocity, keep `_face_broadside()`) with a row for it, or keep the 28 px/s drift and record the departure. Fix the wording of row 5 to match.

**3. A ram that cannot happen is still "due", and it keeps the side beam off while it fails.** (`ram_cycle.gd:209-216`, `:235-245`; plan "Due")
The leash check runs only at the freeze, after a full line-up and 0.48 s of drawn lane. Take a hull near the edge of its circle with the player on the outward side. PANIC wants the hull on the opposite
side, but it needs far longer than 2 s to get there, and it stands still during every attempt. *(sim, hull 20 px inside the edge, player outward)*: chord 25, 104, 184, 263 px,
so three failed attempts and the fourth succeeds after about 11 s (12 s with one engine lost), in a phase the epic expects to last about 5 s. In those 11 s no side beam can start: the hull is
held while a ram is due or in a cycle, and in the 2.0 s retry gap the nose is on the player, so the flank would need a 70 degree turn at 0.35 rad/s (3.5 s) to get inside `side_beam_arc_deg` 20. The epic's rule is
"a ram is due only when it can happen".
*Asked:* add to `_ram_due`: `_leash_limit(pos, direction to the target) >= ram_min_length`. It reuses the planned function. While it fails, nothing is held and no lane is drawn; the freeze
check stays for a player who moves during the line-up. Test rows: hull at the edge with the player outward -> no RAM_* phase, no lane, and a beam still starts. The 239 / 241 px refusal
row must then move the player during the line-up (or probe the function directly), or it will no longer reach the freeze check.

**4. "The hull centre never leaves the leash circle" is not true between rams, and the plan's proof and row 4 do not show it.** (`carrier_brain.gd:474`; `steering.gd:26-35`; `test_carrier.gd:653`, `:670`)
"Follows from `length_limit` alone" holds for the cycle only. PANIC `arrive()`s at a point on the circle itself and overshoots it: about 909 px with a still player, 907 with a swinging one *(sim)*. That is why the
existing gate allows `leash_radius + 50`. Row 4 watches one cycle plus 3 s, too short to reach the far edge again, so it would stay green and hide this.
*Asked:* choose and write down one of: (a) the promise covers the ram cycle, PANIC keeps its existing +50 tolerance (a DECISIONS line, and row 4 named for what it checks); or (b) meet the acceptance criterion literally, e.g. `arrive()` at a
point slightly inside the circle while overloaded. Either way extend row 4 through a **second** ram, so one cycle starts from where PANIC really left the hull (possibly outside the circle).

## Notes

**5. Missing test rows** (cheap, each a hole in the state machine):
- LINE_UP that never gets aimed: after `ram_line_up_cap` 5 s -> PANIC, clock = `ram_retry_delay`, ring / bank / beam free again. This happens in play: a player circling at about the hull's own turn rate (1.05 rad/s, about 400 px out at the hub ship's
  420 px/s cruise; about 800 px out with one engine lost) is never within 8 degrees. The ring addition also takes the anti-hugger weapon away for up to 5 s from anyone who then moves inside 340 px. Acceptable, but say so in DECISIONS.
- The target disappears in each step. `RamCycle` flies on to the old aim (`ram_cycle.gd:190`, `:205`), while `fighting` goes false (`carrier_brain.gd:639`) and `_tick_panic()` returns early (`:466`). The cycle must be ticked by its own `match` arms, before any `has_target` return, and RECOVER must
  end without a target.

**6. `phase_changed` / `_phase_time`** (`carrier_brain.gd:49-50`, `:235-245`). `_on_ram_step()` writes `phase` itself. The signal is documented as "emitted on every transition" and `enter_phase()` as the one place a transition happens. Say that the mirror
resets `_phase_time` and emits `phase_changed`, and that only the PANIC side effects (RETREAT post, deployment) are skipped.

**7. `exhaust_max_live` 24 runs out in the charge** (`wake_trail.gd:91-95`, `engine_wake.tscn` `duration` 3.0). Two engines at 560 px/s lay 23 puffs/s, and PANIC already keeps about 9 alive. The trail stops after about 370-580 px of a charge of up to 1120 px. The number is the
epic's, so keep it, but list it for the owner's play check, or raise it with a DECISIONS line (the Dreadnought uses 40).

**8. `test_carrier_density.gd`:** epic §4.6 asks for the bound per phase. `overload` adds no weapon, so one sentence saying why it needs no row is enough.

## Opinion on "Additions to the epic plan"

- **Ring waited out and held: right for wind-up and charge.** `AntiApproachRing` is a child of the hull (`carrier.tscn`), so a live band would be carried at 560 px/s over a player who left the lane. The wait is bounded (2.17 s, under the beam's 3.7 s), and no new ring starts while
  a ram is due, so there is no deadlock. Its effect on RECOVER is finding 1, on a circling player finding 5.
- **Bank salvo waited out and held: right.** The epic already bans it in line-up; waiting out a running one closes the gap that its telegraph is longer than a gate at wind-up can cover.
- **Dead stop at line-up: right.** Without it the frozen lane slides for up to 1.75 s. The stop is only from 70 px/s.
- **Dead stop at the charge's end: necessary.** Braking at 40 px/s² from 560 px/s takes 3.9 km, as the plan says. A 280 px ship stopping within one tick may look wrong: put it on the owner's play-check list.

## Checked and correct

- `halt()` on a step change works. The cycle ticks inside the brain's tick and `mover.step()` runs after it (`base_enemy.gd`), so the hull moves 0 px in the tick a boost ends. `halt()` clears the face request, so it must run before `face_toward()`; calling it from `step_changed` does that.
- No hazard-drift hole: `hazard_resistance` is 1.0 (`carrier_config.tres`), and avoidance is skipped for a zero request and for a boost.
- The turn rate agrees: `turn_toward` and the mover clamp by the same `rate x delta`, and `_apply_turn_rate()` runs in `_tick_weapons()` before `mover.step()`. No beam is lit in a cycle, so the 0.25 cap never reaches the line-up.
- A beam clock and a ram clock that reach 0 on the same tick: `_ram_due` is computed first, so the ram wins and only one beam is ever waited for. `_beam_waiting` stays empty, so no battery is silenced.
- Killing blow from above 40 %: the driver enters `overload` inside `health.decrease()`, before `destroy()` sets `_dying`. The flags are written, and the ship is freed in the same call without a tick. Harmless.
- EMP, suspension, a rung entered on a suspended or EMP'd brain, and the crossing: `RamCycle.cancel()` from IDLE emits nothing (`ram_cycle.gd:117-126`), so the crossing's boost is not halted.
- `route_tick()` is called in the exit flight (`route_follower.gd:191`) and not during an EMP hold. The root's `_physics_process` is off on a route, so the exhaust is never ticked twice. Tick it before the existing `not assault` early return in `carrier.gd:123`.
- Lane fairness: the tuned wind-ups 1.56 / 1.2 / 1.02 / 1.0 s give at least 0.60 s frozen against 0.55 s needed; 0.8 s gives 0.48 s and fails. `_check_dreadnought_ram_lane` is the model.
- `changes` 41 = MOVEMENT | ARENA | VISUALS. `critical_overlay.png` exists.
- The build order works.

## Round 2

VERDICT: APPROVED

All four blocking findings of round 1 are resolved in the plan, and each has a row (and, for 1 and 3, a mutation) that can fail.

1. **Ring in RECOVER: resolved.** Beam and ring share one hold from "due" to the end of RECOVER; row 7 puts the player 200 px off the stopped hull, inside the trigger range, so it is not vacuous.
2. **No engine: resolved.** The hull stays put and only turns, in the overload only; row 5 checks it over 60 s.
3. **Due rule: resolved.** The leash chord is part of `_ram_due`. A clock waiting at 0 while the ram is not due holds nothing back, so a beam or ring may start then and the ram waits for it when it becomes due. That is bounded, not a deadlock.
4. **Leash: resolved.** I re-ran the stand-alone movement model with the retreat point at 839 px: a still, circling (60-420 px/s, 100-1200 px out) or randomly moving player gives at most 848 px from the anchor, and losing the last engine
   at any moment of the retreat coasts to the same 848 px. Row 4 now runs through two rams and the retreat between them.

Notes of round 1: `phase_changed`, target lost, un-aimed line-up, density and the play-check items are all in.

### Remaining notes (none blocking, no further review needed)

- **Row 4, "a line of 239 px is never due (10 s ...)": pin the hull.** It retreats from the outward player, so in the model the chord passes 241 px after 0.3 s and the ram then rightly becomes due. Write the hull position back each tick (or move the player and hull together), or the row fails on correct code.
- **Momentum carried into the rung.** If the core reaches 40 % while the old PANIC is just overshooting the circle, the hull still coasts out to at most about 908 px (model) before it turns back. It comes from before the overload, so it is acceptable;
  "from the overload on, the circle is a promise" should say so in DECISIONS, and row 4 should start from a hull at rest, not from a PANIC overshoot.
- **DECISIONS line still missing from the "Additions" list:** a player who circles at about the hull's own line-up turn rate can make it run into the 5 s cap, and the ring is held for that time (round 1, note 5). One sentence.
