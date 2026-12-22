VERDICT: CHANGES_REQUESTED

Independent review of `3-plan.md` (t17, Carrier route actions) against epic §2.18 and the code. The design is sound and mostly
verified true: the seam via a `make_child` Callable keeps `carrier_hangars.gd` free of `RouteFollower` / `WaveManager`, the AI
path stays bit-identical while `cue_left == 0`, and the "no rail fallback" claim holds. One gap in the door-hold rule (finding 1)
must be fixed in the plan, with a test row, before build. The rest are minor and can go in with it.

1. **BLOCKING: the doors close mid-launch when `spacing` > `door_hold_seconds`.** `carrier_hangars.gd:119-120` closes an OPEN bay
   once `door_time >= door_hold_seconds` (2.0 s, `carrier_config.tres:54`). The plan's OPEN branch counts `cue_wait` down and
   resets `door_time` only on each release. It never says the close is held while `cue_left > 0`. With `spacing` 2.5 the doors
   close 2.0 s after the first drone, and the bay sits CLOSED with `cue_left > 0`. The OPEN branch never runs again, so the
   remaining drones never come. A later cue passes the "door CLOSED" check and silently overwrites `cue_left`. Fix: in OPEN, close
   only when `cue_left == 0` (or refuse `spacing >= door_hold_seconds` in `start()`). Add a boundary row: count 3 at spacing 2.5
   releases 3 drones, and the doors close `door_hold_seconds` after the last one.

2. Minor: "doors 0.8 s before" is pinned at ±1 tick, which hides a real off-by-one. `route_follower.gd:203-205` fires cues (so
   `cue_launch()` sets OPENING with `door_time` 0) before it calls the actions' `tick()`. That tick runs `hangars.tick()`, and
   `carrier_hangars.gd:107` adds `delta` on the cue tick itself, so the first drone comes at 0.8 s − 1 tick. The schedule path
   adds no delta on its OPENING tick, because `_open` runs after line 107 and `_set_door` zeroes `door_time`. Pick one: skip the
   hangar's door advance on the cue tick, or document the −1 tick. Then pin the exact tick count in row 2 instead of ±1.

3. Minor: a cue-opened bay that reaches OPENING end with `cue_left == 0` falls through to `_launch(bay)`
   (`carrier_hangars.gd:281`). That would spawn the Open Space payload (`assault` is false on a route) with `_rng` draws
   (`:318`), a boost (`:332`) and `start_engaged`. That breaks determinism and the "no RNG on a route" rule. Today only the
   plan's OPENING→OPEN on abort prevents it. A `cue` flag on `Bay` that marks a cue-opened cycle, so a cue cycle never calls
   `_launch`, is sturdier. Add a row: cancel during OPENING, tick 2 s, assert 0 drones and that `_rng`'s state is unchanged.

4. Minor: a mirrored carrier copy does not work. `wave_manager.gd:266-273` gives a `_m` copy launch routes already
   `mirrored(0.0)`, but its cue params (`hangar`) are copied unchanged, and the hull is not flipped (port mouth at local +x,
   `carrier.tscn:265,295`). On the copy, a `port` launch flies the mirrored route from the +x mouth straight across the 176 px
   hull. A `starboard` launch is mirrored twice and also crosses the hull. Either swap port and starboard for a mirrored copy, or
   document it and have lint flag a mirrored carrier spawn with a `launch` cue. Log it in DECISIONS. `battery(side)` has the same
   gap, which the gunship (t15) accepted.

5. Minor: no row catches an RNG draw for the ring gap. A determinism run with one seed stays green even if the action copies
   `_try_pulse`'s `rng.randf_range` (`carrier_brain.gd:527`). Add to row 7 that `ring.gap_center_deg(0)` equals the cue's
   `gap_deg` on the start tick (0.0 by default, 30.0 in a second case).

6. Minor: doors left OPEN at the route end. `finish_route()` cancels the actions (`route_follower.gd:139`), and exit mode never
   ticks them again (`:188`). An abort during OPENING (OPENING→OPEN), or any OPEN hold at the route end, leaves the hangar open,
   hittable and lit CHARGING for the whole exit. Decide whether `cancel()` on the route end closes the doors at once. Say so
   either way.

7. Minor: the seed rules are honoured. `member_seed` (`wave_manager.gd:301`) is exactly §2.18's `hash([seed, index])`, and a
   per-drone k is right. Two small gaps: there is no row for carrier seed 0 (nothing written), and the plan should say the seed
   is read from `Carrier`'s `Brain.rng_seed` the way the tender does (`laser_tender_route_actions.gd`, `tender.brain().rng_seed`).

8. Minor: the describe and lint numbers are honest and conservative. L8 adds `tail` after the carrier's whole life
   (`layout_lint.gd:363`), so the extra `door_open_seconds` costs only margin, which is fine and logged. Also document in the
   actions doc header what the gunship doc already says about its cooldown: the described `launch` duration excludes the 2.0 s
   door hold, so a second launch on the same hangar inside it is silently refused. Space them by hand.

9. Minor: say explicitly that `carrier.gd` and `carrier_hangars.gd` must name neither `RouteFollower` nor `WaveManager` (the
   t16 script-cycle leak). The Callable design already does this. Also: only the hull `StateLight` is driven. Do not copy the
   gunship's per-part light loop, which would overwrite the hangar `Light` that `CarrierHangars` sets.

Verified true, no change needed:
- "No rail fallback": there is no `rail_*` field in `carrier*.gd` or `.tres`. `on_suspended()` only silences
  (`carrier_brain.gd:164`). The W9 "rail" case (`test_carrier.gd:1259-1267`) only asserts `suspend_ai()` ends the ring, which
  stays true. `test_enemy_bullet_lifetime.gd` and `test_enemy_rounds.gd` do not mention the carrier. The sanctioned edits are
  rightly unused.
- `WORLD_X_VIEW_Y`: the follower awaits `ready` (`route_follower.gd` `_ready`), so the shift in `carrier.gd:80` is overwritten.
  `AssaultFrame.origin` gives (0, view y). Row 8 is a sound pin.
- Ring: `cancel()` + FADE finish on route end, EMP and tree exit is the brain's `_kill_ring`. Ticking it from the action is its
  only clock. The inherited `carrier_pulse_ring.tscn` leaves `fade_seconds` unset, so the `ring_export` fallback is needed and
  correct.
- Mounts draw `rng` only at build (`turret_mount.gd:92-97`). The carrier sets no `telegraph_gate`, so nothing needs clearing.
- Rows 2, 3, 4 and 6 can each fail on a plausible broken build: the mouth read at the release tick catches a cue-time origin, the
  negated x catches a missing mirror, and the per-side zero counts catch wrong `can_fire` routing.

## Round 2

VERDICT: APPROVED

I re-read the revised `3-plan.md` against `carrier_hangars.gd`, `route_follower.gd` and `wave_manager.gd`. Findings 1 to 9 are
all resolved:
- 1: OPEN never closes while `cue_left > 0`, and a boundary row covers spacing 2.5 s, longer than the 2.0 s hold.
- 2: `cue_fresh` skips the advance on the cue tick, and 52 ticks is pinned with no tolerance. I checked the arithmetic: at
  dt = 1/64 the k-th tick after the cue gives `door_time = k/64`, which first reaches `0.8 - 1e-6` at k = 52 (sums of 1/64 are
  exact in binary). That is the same as the schedule path, where `_open` zeroes `door_time` after line 107's add.
- 3: the `cue` flag means a cue cycle never calls `_launch()`, and a row checks that `rng.state` is unchanged.
- 4: the mirrored-copy gap is documented under Limits, with the lint rule deferred to t19 / t20a.
- 5: the gap check in row 7 rejects an rng draw.
- 6: `seal_cue_bays()` on cancel closes the hangar, with a row for "CLOSED on the tick the route finishes".
- 7: there is a seed-0 row, and the seed source is named.
- 8: the hold limit is documented.
- 9: the no-cycle note and the hull-light-only note are both in.

`seal_cue_bays()` touches only bays with `cue` set and skips dead bays, so the schedule path stays bit-identical.

Remaining nits, none blocking:
1. Nit: row 2 says "exactly 3 drones (≥ 3 asserted)". Assert `== 3`. A fourth drone is a real failure, for example a cue
   cycle falling through to `_launch()`.
2. Nit: row 5's seed-0 case has to clear the stamped seed, because `spawn_now()` always stamps one. Write 0 to the carrier
   `Brain.rng_seed` after spawn and before the cue. The action reads it at release time, so that works; say so in the row so
   the implementer does not look for a spawn path that stamps 0.
