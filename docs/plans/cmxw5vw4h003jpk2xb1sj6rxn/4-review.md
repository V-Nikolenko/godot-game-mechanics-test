## Round 1

VERDICT: CHANGES_REQUESTED

The design is sound and mostly verified against the code. I checked each of the plan's load-bearing claims and they hold. Two gaps
must be closed before implementation: it is unclear which beam `cancel()` and the partner checks act on, and no test row covers the
route end. A third item needs a decision.

### Claims verified (no change needed)

- **`TwinLaserPair.tick()` cannot drive suspended drones.** `twin_laser_pair.gd:155-158`: `is_intact()` returns false when either
  drone `is_ai_suspended()`. `tick()` at `:334-336` would then call `_break_for_good()` on the first tick. The claim is correct.
- **`tick_beam()` is enough.** `twin_laser_pair.gd:374-383` takes the endpoints from the present drones (falling back to the last
  positions), calls `set_strained(strained)` (always false here, because `_strain()` only runs in `tick()`), then `beam.tick()`. The
  beam owns its own TELEGRAPH -> ACTIVE -> held -> FADE -> OFF clock (`enemy_beam.gd:154-197`, `_advance` `:275-288`). `twin_beam.tscn`
  ships `telegraph_seconds 0.8`, `active_seconds 0` (held), `fade_seconds 0.15`, `ignite_grace 0.1` and `tip_grace_px 0`.
  `start(-1, 0)` and `cancel()` behave as the plan says. Nothing else reads the rig's phase once the brains are suspended.
- **Synchronous follower setup.** `route_follower.gd:91-95` awaits `actor.ready`. Godot resumes that await inside the emit, which comes
  after `BaseEnemy._ready()`, so `_setup()` -> `suspend_ai()` (`base_enemy.gd:163-177`) has run before `add_child()` returns.
  `test_route_follower.gd:472-484` already pins this: on_suspended is called once, straight after the add. So in `launch_route_pair()`
  the brain's `on_suspended()` (`twin_laser_drone_brain.gd:115-118`) runs while `pair == null`, and no `release()` happens.
  - **If setup were not synchronous:** `bind()` would set `brain.pair` first, and the later `on_suspended()` would call
    `pair.release(A)`. That path (`:388-396`) breaks the rig and `queue_free`s the beam, because A is suspended.
  - Plan row 7 asserting "rig unbroken right after launch" is the right guard.
  - `apply_emp()` never reaches the suspended brain (`base_enemy.gd:214`), and `suspend_ai()` is idempotent. So no later
    `release()` comes through the brain either.
- **`launch_pair()` bit-identity.** The only RNG draws are `rng.randi_range` per drone, in order A then B (`laser_tender.gd:116-123`).
  Instantiation draws nothing from the tender rng. A `_make_drone(i, parent)` that does position and collision exceptions, with the
  seed draw kept in `launch_pair()`'s own loop in the A, B order, keeps the draw order. `launch_route_pair()` forwarding
  `member_seed()` / `stamp_seed()` (`wave_manager.gd:301-315`, the `turret_group.gd:114-115` rule) draws nothing.
- **`translated(Vector2.ZERO)`** (`enemy_route.gd:52-95`) gives a private copy: cues are duplicated with deep-copied params. Appending
  cues to it never writes the shared launch route.
- **Launch routes start at (0, 0)** (`route_launch_path.gd:5-6`). So `origin_override` = cradle world position puts each drone on its
  cradle. This matches `drone.position = to_local(cradle)` before the add.
- **`cue_tail()` hook.** `layout_lint.gd:601-616` computes one tail per entry from static `describe()` data, and only L8
  (`:352-368`) reads it. A generic lint rule ("any ROUTE_PARAMS param adds its route's total") would be simpler for the tender. It
  would not cover t17's carrier, whose tail is `(count - 1) x spacing + route total` and depends on params. A per-cue virtual hook with
  a describe-backed default is therefore a reasonable minimal seam, and it stays static: it is called on an off-tree `.new()`
  instance with `entry.launch_routes`. When `script_for_scene()` is null it must fall back to 0. Building the route's timeline through
  `LayoutCompiler.drawable_route()`, as `_copy()` does, keeps it consistent.

### Required changes

1. **Say which beam `cancel()` and the lights act on, and keep it to the instance that lit the beam (drone A's).**
   - **The gap.** Both drones get their own `TwinLaserDroneRouteActions` instance, and both brains hold the rig after `bind()`
     (`twin_laser_pair.gd:136-139`). The plan's `cancel()` is "`beam.cancel()` and then snap the fade (`beam.tick(fade_seconds)`)",
     but it never says which beam. If it is implemented as `actor.pair().beam`, then B's instance acts on A's beam:
     - B's `cancel()` runs on B's EMP window, B's route end and B's `tree_exiting` (`route_follower.gd:135-140, 213-220, 237`), and
       would cancel and tick A's beam.
     - That makes a second clock on the beam, against plan §2.17's "A's action tick is the rig's only clock".
     - It changes behaviour: B finishing its route while still in view (exit mode, still alive) would put out a beam both drones
       still hold.
     - It breaks row 4's "kill B mid-ACTIVE -> fades out via A's ticks". B's follower is connected to `tree_exiting` before the rig's
       hook (setup before bind), so B's cancel would snap the beam OFF when B frees, before A's ticks can fade it.
   - **The fix.** State that the action holds `_rig` only when its own `beam_on` started it as drone A. `cancel()`, the light updates
     and the partner-EMP check act only on that rig. B's instance has no beam and does nothing to it.
   - **The test.** Add a row: B's EMP window or route end does not tick A's beam; A's next tick handles a partner EMP. Kill B and
     assert that A's beam goes through FADE for `fade_seconds` of A's ticks, not OFF at once.
   - **Partner EMP.** Also say whether A's tick does a plain `cancel()` (A keeps ticking, so FADE runs) or a snap. Row 6 says "OFF on
     A's next tick", which implies a snap. Pick one and make the design and the row agree.

2. **Add a test row for the route end while the beam is lit.** The design depends on `cancel()` snapping the beam OFF at the route
   end, because after `finish_route()` the follower ticks no actions (`route_follower.gd:21, 188-193`).
   - **Failure mode without the snap:** the beam stays ACTIVE and drawn, and stays registered in `Hazards` as a `&"laser_wall"`
     (`enemy_beam.gd:245-254`) for the rest of A's exit. It is not lethal, because no tick means no scan, but it is visibly stuck.
     That is the "anything left stuck" case.
   - **Row 4 does not cover it:** that row frees A, which frees the beam with it.
   - **Row needed:** A's route ends with the beam ACTIVE (and once in TELEGRAPH). Assert the beam is OFF on that tick,
     `hazard_info()` is null, both lights are OFF, and nothing relights in exit mode. Do the same for an EMP window on A that opens
     during TELEGRAPH.

3. **Decide on the "rounds only in view" rule for a held beam.**
   - **The issue.** The plan checks the view only at `beam_on`. After that the beam is held lit until `beam_off`, the route end or a
     death, however far A or B has flown. *For every task* says actions "release rounds only with the hull inside
     `EnemyWorld.view_rect()` ... else the round is skipped". A beam's per-tick lethal scan is its release, so a beam whose endpoint
     has left the view can hurt the player from off-screen.
   - **Lint does not catch it:**
     - L6 (`layout_lint.gd:296-310`) checks only A's route and only for `beam_on`'s `duration` (the 0.8 s telegraph), not the held
       part.
     - L6 never checks B's route.
   - **The options.** Either have A's tick cancel the beam (plain cancel, so it fades) once either drone's centre leaves the view, and
     add a row for it. Or log in DECISIONS that the held beam is exempt, and why.

### Non-blocking

4. **Row 2's "≤ 0.01 px at their current positions" depends on tick order.**
   - `tick_beam` reads B's position inside A's tick (`twin_laser_pair.gd:379-380`).
   - On real physics A's follower runs before B's (A is added first), so B's end trails B by one tick, as it does for the brain path.
   - The hand-ticked row must either tick B's follower before A's, or compare against B's position as of A's tick. Otherwise the row
     fails for a correct implementation.
   - Row 2's "the drones' and nothing else's health changes" probably means "neither drone's (nor the tender's) health changes".
     Write it that way.
5. **Bit-identity of `launch_pair()` rests on the unedited Open Space rows.** I found no existing row that pins per-drone
   `rng_seed`s from `launch_pair()`; `test_laser_tender.gd:157-159` only seeds the tender. A cheap direct row would close this: copy
   the tender brain's `rng.state` before `launch_pair()`, replay two `randi_range(1, 0x7FFFFFFF)` draws, and assert A's and B's seeds
   match.
6. **The L8 tail under-reports in one case.**
   - The plan's tail ("the longer route's `total_time()`", the §2.17 literal) is added to the tender's life. It leaves out the
     launched drones' own exit overrun.
   - The bound holds only while `tender life - cue time >= drone overrun`. A launch near the end of the tender's route, followed by a
     drone route ending in view, can outlive the computed `gone` time.
   - The drone's overrun cannot be computed statically, because the cradle position is unknown, so the literal is acceptable. Note
     the gap in DECISIONS, or add a conservative overrun term (e.g. the drone hull's `exit_overrun` from the route's end point).
7. **The new action files hold drones.** The t12 decision (`test_twin_laser_drones.gd:21-24, 380-397`) is that every non-brain file
   holding a drone joins the no-motion sweep. That file must not be edited, so add the same sweep in the new test file over
   `twin_laser_drone_route_actions.gd`, `laser_tender_route_actions.gd` and the changed `laser_tender.gd`, using
   `SINGLE_WRITER._hits`.
8. **Tuning values.** The `beam_on` / `beam_off` defaults (1.0 / 4.0) are cue params. The sibling t15 put its route tuning in config
   (`route_ward_seconds`, `support_ship_route_actions.gd:5, 39`). Cue params are resource fields, so this is allowed. Keep them marked
   *(judgement)* in `describe()` and in ENEMY.md.
9. **A `beam_on` with no later `beam_off` holds the beam until A's route ends or the rig breaks.** That is fine once item 2 is
   covered. Mention it in ENEMY.md as a layout rule.
10. **Lint L11 and an empty `partner`.** A layout `beam_on` cue whose `partner` is `""` fails L11 with an empty-name error
    (`layout_lint.gd:473-484`). This is consistent with the Support Ship's `target`. The runtime-appended tender cues are never
    linted, so they are unaffected. No action needed. Just don't promise in docs that a layout author can leave `partner` empty on a
    main-route drone.

## Round 2

VERDICT: APPROVED

I re-read the revised `3-plan.md` against the round-1 findings and the code from round 1. All three required changes are resolved,
and none of the revisions introduces a new problem.

### Required findings, resolved

- **R1-1, beam ownership. Resolved.**
  - The beam is now held in a private `_rig`, which only a `beam_on` started on drone A sets (`_rig.drone_a == actor`). `tick()`, the
    lights, the partner-EMP and view checks, and `cancel()` all act only through it.
  - So B's EMP window, route end or `tree_exiting` cancel (`route_follower.gd:135-140, 213-220, 237`) no longer reaches the beam.
  - B leaving is handled only by the rig's own hooks (`twin_laser_pair.gd:140-142, 518-541`): the beam goes to FADE, and A's ticks
    then fade it out. That makes row 4's "fades out via A's ticks" true.
  - Row 9c pins this. A partner EMP now snaps the beam off, which is consistent with row 6 ("OFF on A's next tick").
- **R1-2, route end while lit. Resolved.** Row 9a asserts OFF on that tick and `hazard_info()` null. The snap,
  `beam.tick(fade_seconds)` after `cancel()`, does reach OFF in one call:
  - `enemy_beam.gd:280-285` moves FADE to OFF once `_t + EPS >= fade_seconds`.
  - The hazard unregisters at the FADE transition (`:238-254`).
- **R1-3, the "in view" rule for a held beam. Resolved, with a decision.**
  - While the beam is TELEGRAPH or ACTIVE, A's tick cancels it (a normal FADE) on the first tick either drone's centre is outside
    `EnemyWorld.view_rect()`. A is still ticking, so the fade completes.
  - Row 9b pins this. It also bounds a `beam_on` that has no `beam_off`.

### Non-blocking findings, addressed

- **Row 2 tick order.** B's follower is now ticked first, so the "≤ 0.01 px" assertion is exact.
- **Seed pin (9d).** Added.
- **No-motion sweep (9e).** It covers the two new action files. The changed `laser_tender.gd` is already in the existing sweep
  (`test_twin_laser_drones.gd:23, 386`), so it stays covered without editing that file.
- **Judgement marks.** Added to the 1.0 / 4.0 s defaults.
- **L8 tail slack.** Recorded for DECISIONS.

### Remaining nits (no further review needed)

1. **Row 9d's fallback is weaker than it needs to be.** The fallback ("compare against two identical tenders") proves only
   determinism, not the draw order the helper split must keep. An exact pin with no hedge: read the tender brain's `rng.state` just
   before calling `launch_pair()`, then replay two `randi_range(1, 0x7FFFFFFF)` draws on a fresh `RandomNumberGenerator` set to that
   state.
2. **Row numbering.** Rows 9a-9e come before row 9. Renumber them so failure messages are easy to locate.
3. **Row 7 has a garbled clause.** "the tender's health unchanged while the stub-less beam is lit across it is not needed (owner group
   asserted)" should simply say that the tender is asserted to be in the rig's `owner_group`.
4. **Row 2's health wording is still ambiguous.** "the drones' and nothing else's health changes" should read "neither drone's health
   changes".
