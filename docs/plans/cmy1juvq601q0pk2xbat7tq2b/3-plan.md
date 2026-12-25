# The Carrier's overload and final ram (Phase 18 t10)

Builds §2.10 and §4.8 of the approved epic plan. This file fixes only what that plan leaves open; its numbers are taken as they are.

## Problem
Today a Carrier with an open core just retreats until it dies: the end of the fight is its quietest part. Now, with the core at 40 %, the ship should visibly go critical, burn the space behind it, and in the hub
turn its nose on the player and charge, with a drawn lane they can step out of and a still moment after it to finish the core.

## Design

**Scene** (`carrier.tscn`). `CriticalOverlay` (`Sprite2D`, `critical_overlay.png`, hidden) right after `Sprite2D`; `WakePoint` (`Marker2D`, (0, -24)) on each engine; `BossPhase_overload`: `HEALTH_AT_OR_BELOW` on `core`,
ratio 0.4, `changes` MOVEMENT | ARENA | VISUALS (41), appended to the driver.

**Config** (flat). `overload_ratio`; the ram table of §2.10 plus `ram_lead_min` 0.15 / `ram_lead_max` 0.6 (the Dreadnought's; `RamCycle` needs them); `exhaust_spacing` 48, `exhaust_max_live` 24, `exhaust_radius_factor` 0.8.
Tags: `ram_cooldown` cooldown, `ram_wind_up_seconds` telegraph, floor 1.0.

**`Carrier` (root)**
- `_bind_ladder()` writes `overload_ratio` onto the driver's own copy. `_on_phase_entered(OVERLOAD)`: shows the overlay, sets the exhaust burning (plain writes, any context).
- `_build_ram()`: a code-built `RamLane` child and `_carrier_brain.bind_ram(lane, contact_hit_box, body_size())`; `died` -> `cancel_ram()`.
- `_exhaust: WakeTrail` over the two `WakePoint`s. `_tick_exhaust()` runs from `_physics_process()` (hub, crossing) and from a new `route_tick(delta)` (route; the follower calls it through the exit flight too, so a level Carrier
  trails it as it leaves). It is the root's, not the brain's, because a route never ticks the brain.
- Snapshot appends: `movement` + ram armed (hub only, constant elsewhere), `arena` + exhaust burning, `visuals`: light mode `&"venting"` (still `&"off"` on a route), + overlay shown.

**`CarrierBrain`**
- `Phase` gains `RAM_LINE_UP, RAM_WIND_UP, RAM_CHARGE, RAM_RECOVER`. `_panicking()` = PANIC or a RAM_* phase, replacing every `== Phase.PANIC` test (the re-entry guard, `fighting`, hangars, comms, lights).
- `on_boss_phase(OVERLOAD)`: `_ram_armed = true`, `_ram_left = ram_first_delay`. The clock counts down on every tick outside a cycle.
- **Due** (`_ram_due`, computed once per tick before the weapons): armed, Open Space, phase PANIC, a target, `engines_alive > 0`, clock at 0, and the line from the hull to the player is at least `ram_min_length` long inside the leash circle
  (`_leash_limit()`): a ram that could only be refused is not due, so it holds nothing back; the clock waits at 0. **Starts** when due and nothing is in the way: no side beam warning or lit, no bank salvo committed, no pulse ring warning or expanding.
- **While due and through the whole cycle, RECOVER included:** no beam and no ring starts (and then no beam is "waiting", so its battery is not held back). RECOVER is the player's moment at the core: the ring's clock runs on through a cycle, so without this it would go off on the first tick of
  nearly every recovery at a player who had just dodged. While due and up to the charge's end the bank's gate is shut. In wind-up and charge every mount's gate is shut; an attack already committed finishes. In RECOVER the mounts fire again. So a ram waits for at most one beam, one salvo and one ring.
- **The hull stands still in the whole cycle except the charge.** `_on_ram_step()` mirrors the step into `phase` and calls `mover.halt()` on every step but CHARGE. Reasons: the charge must end dead on the circle (at 40 px/s² of braking it would coast 3.9 km),
  and the frozen lane must not slide with a 70 px/s drift. With the hull still from line-up on, "never leaves the leash circle" follows from `length_limit` alone, and a cancel in mid-charge (the last engine) stops it too.
- `_leash_limit(pos, dir)`: distance along the ray to the FAR crossing with the circle round `patrol_anchor`; 0 when the ray misses it or points outward from outside. No `clamp_dir`.
- `_ram_turn()`: `Steering.turn_toward` at `max_turn_rate x turn_factor() x overload_turn_factor`; `_apply_turn_rate()` gives the mover the same rate in line-up and wind-up, so mover and cycle agree. No list during a cycle.
- **Moving between rams, overloaded:** with no engine it stays put (§2.10) and only turns; else PANIC as before, but its retreat point lies one stopping distance (`max_speed² / 2 braking` = 61 px) inside the circle. Today's PANIC aims at the circle itself and runs about 9 px past it
  (`test_carrier.gd` allows 50); from the overload on, the circle is a promise. Before the overload nothing changes.
- `phase_changed` is emitted and `_phase_time` restarts on every ram step, as `enter_phase()` does. The target lost in a cycle: the cycle finishes on its last aim (`RamCycle`'s rule); lost while due: not due.
- RECOVER faces the player broadside at the normal rate, standing still. After it, PANIC again without a second RETREAT post or deployment.
- After a cycle: `ram_cooldown` if RECOVER ran, else `ram_retry_delay` (abort, refusal, cancel).
- Cancel (`cancel_ram()`): EMP, suspension, `died`, the last engine lost (in `_on_module_destroyed`, in any step).
- Lights: yellow in line-up and until the freeze, white from the freeze to the charge's end (over any weapon's yellow), else as PANIC. The core light flashes VENTING orange once overloaded.
- Test seam: `ram() -> RamCycle`.

**Additions to the epic plan, for DECISIONS:** the ring and the bank salvo are waited out and held (the plan names mounts and beams only; the ring rides on the hull to r 420, so a player who stepped out of the lane would be hit by it at 560 px/s); the
hull stops dead at line-up and at the charge's end; a ram the leash would refuse is not due; the overloaded retreat stops short of the circle.

**Rejected.** Raising the mover's braking for the cycle: another number, still a sliding lane at first. Shortening the charge by the braking distance: 3.9 km. A `MovementConstraint` for the leash: it would also change SCREEN and PANIC. Ticking the exhaust
in `carrier_route_actions.gd`: it is not ticked in the exit flight.

## Build sequence
1. Ladder rows + scene, config, driver, root visuals, snapshot. 2. Exhaust. 3. Ram in the brain with `test_carrier_ram.gd`. 4. Weapon holds and lights. 5. Tags, inequality. 6. Mutation pass, gate, leaks, time. 7. Docs, DECISIONS.
Tests of each step first.

## Test plan
Hand-ticked at 1/60 (`_fresh_idle_delta()` where a boost runs).

`test_carrier_phases.gd`
1. Core at 241 (real damage) is not `overload`, 240 is; repaired to 600 it stays; the ratio comes from the config and the scene's shared phase is not written.
2. The rung added to the hub / crossing and route §25 rows: hub arena + movement + visuals; crossing and route arena + visuals; steady for 90 ticks after it.
3. Overlay hidden before, shown after, in the hub, the crossing, a route; the core light shows orange and never red (hub, crossing).
4. Exhaust: puffs per 48 px from each live engine's `WakePoint`, none before the rung, none from a wreck, in the crossing and on a route including its exit flight; no HP lost by the ship or a drone in its group.

`tests/integration/test_carrier_ram.gd` (Open Space unless said)
1. Order PANIC, LINE_UP, WIND_UP, CHARGE, RECOVER, PANIC; the first line-up `ram_first_delay` after the rung; the next no sooner than `ram_cooldown` after RECOVER.
2. The lane is shown at least the frozen 0.72 s before the hull moves 1 px; hull position constant from line-up to the charge; direction, length and end constant from the freeze though the player moves; the charge runs along the nose.
3. Contact 35 in CHARGE only; 15 in every other step, after an EMP in mid-charge and after losing the last engine in mid-charge.
4. Leash: anchor offset so the hull starts at the centre, on the edge (tangent and inward), and 200 px outside; player near, far and beyond the circle and one running round it at 360 px/s, **through two rams and the retreat between them**: distance to the anchor never above 900.5 (from outside: never above its start, and never above 900.5 once inside). A charge that
   the circle cuts ends within 15 px of it (not vacuous). A line of 239 px is never due (10 s, and a side beam starts meanwhile), 241 px charges; outward from outside is never due. Shortened after line-up began (the player steps outward before the freeze): called off at the freeze, retry after 2.0 s.
   A line-up not aimed at a private cap of 0.5 s: back to PANIC, no lane, retry after 2.0 s.
5. Engines: one lost -> the ram comes, line-up turns at half the rate; the last lost in each of the four steps -> PANIC in the call, no lane, no boost, 15, still; none -> no ram in 60 s, and the hull does not move. The target removed in each step: the cycle ends in PANIC with 15 on the box and the hull still.
6. A killing blow from above 40 %: no lane, no charge. EMP in each step cancels; retry after `ram_retry_delay`.
7. No side beam, bank salvo or ring starts, and no mount commits, in wind-up or charge, and no beam or ring in RECOVER either (the player standing 200 px off the stopped hull), over 60 s of live weapons with the player ahead; bank and beam do fire in between. Real rows for "due": a beam lit when the clock runs out -> no line-up until it is out, rotation per tick <= 0.25 x DT while lit, line-up on the next tick after;
   the same for a bank salvo and a ring.
8. Both engines dead, 30 s, the player at a side's beam angle: a beam starts and that battery fires, no ram. The crossing with engines alive: the same, the hull pinned in view.
9. Crossing and route: no RAM_* phase, no lane, speed unchanged.
10. Lights: white exactly from the freeze to the charge's end.
11. Lane inequality at the four levels through `difficulty_inequalities.gd`, failing at wind-up 0.8; `test_difficulty_heavies.gd` table rows.

`test_carrier.gd`: the `Phase.keys()` row.

Mutations that must fail a row: no `halt()` after the charge; no `halt()` at line-up; `_leash_limit` = INF; the near crossing instead of the far; re-entry guard left at `== PANIC`; ram not cancelled on the last engine; beam check dropped; `_ram_due` ignoring engines; `_ram_due` ignoring the line's length; the ring not held in RECOVER.

## Risks
- `test_carrier*.gd` rows that lower the core below 240 HP for other reasons may now see a ram: fix the row's setup, not the ram.
- GUT time: 213.8 s now, ceiling 219; long rows share worlds.
- `test_carrier_density.gd` gets no `overload` state: in Assault the rung adds and quickens no weapon, so its density is `core_exposed`'s. Its header says so.
- For the owner's play check: the exhaust's cap of 24 puffs is reached partway through a charge (11.7 puffs/s per engine, 3 s each), so the trail's far end has a gap; the dead stop at the charge's end may look abrupt.
- Nothing is play-tested; whether 0.72 s of white lane reads at 560 px/s is a judgement for the owner.

## Out of scope
The level 1 cue task (t14), the closing docs task (t15), hazards / wrecks (Phase 19), other difficulty tags (Phase 20).
