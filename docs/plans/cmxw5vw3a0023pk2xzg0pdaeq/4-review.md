VERDICT: CHANGES_REQUESTED

Review of `3-plan.md` (t3: AssaultFrame, shake-free view, RouteFollower, EMP on route ships) against epic §2.4 and *For every task*
(`docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md`), checked against the code.

The design is faithful to §2.4, fills its gaps sensibly, and its claims about the code hold up (verified below). Four things need fixing
before the build: one test row fails at random, one row cannot catch the bug it is for, the facing convention the plan chooses has no test,
and the gate-time estimate leaves out most of the file. Each fix is small.

## Must fix

1. **Row 4 (shake-free view) uses exact equality, and floating-point rounding makes it fail at random.**
   `arena_camera.gd:146` writes `offset = _follow_offset + shake`. The plan's `follow_offset()` returns `offset - _applied_shake`, and
   `Vector2` stores 32-bit floats. So `(f + s) - s` is generally not exactly `f`: it is off by up to half a unit in the last place of
   `f + s`. The shake `s` is a fresh `randf_range` each call (`camera_shake.gd:47-50`), so
   `enemy_view_rect() == Rect2(global_position + _follow_offset - size/2, size)` passes or fails depending on the draw. Compare with a
   tolerance (`is_equal_approx`, or `assert_almost_eq` at 1e-3 per component). The no-shake control stays exact `assert_eq`: there
   `_applied_shake` is ZERO and `offset - ZERO` is bit-exact.

2. **The gate-time estimate counts only row 13, and the file as planned exceeds 0.6 s × 1.5 = 0.9 s.**
   - Row 13 at 8× is 300+ ticks at 480 ticks/s, about 0.63 s.
   - Row 6 awaits 10 real physics frames with no clock scaling. That is about 0.17 s at 1×, and it breaks `tests/README.md` rule 1
     (:411, "a test that awaits real physics runs on the 8× clock").
   - The plan has about twelve more hand-ticked rows, plus a Carrier instantiation (pools, mounts, hangars).

   The total is likely 1.0 s or more. Two fixes, either one or both:
   - Fold row 6's assertions (`tick_count == 0`, `is_ai_suspended()`, `is_route_driven()`) into row 13. It already runs 300 real ticks,
     which is a much stronger "brain never ticks" check than 10 frames.
   - Run row 13 at 16×. README rule 1 (:425-433) allows 16× for a light, tick-paced file. Row 13's tolerance is counted in ticks
     (±1), so 16× does not loosen it.

   Write the new estimate for the whole file into the plan.

3. **The FIXED facing convention has no row that would catch a wrong formula.** The plan's convention is
   `rotation = PI/2 + face_angle - sprite_forward_angle_of(actor)` (nose-down 0, matching `enemy_path_mover.gd:22-23,96`). The
   convention itself is right:
   - It holds for every sprite forward angle.
   - It turns t2's `mirrored()` negation (`enemy_route.gd:46`) into a true reflection: π − (π/2 + a) = π/2 − a.
   - The literal "rotation = face_angle" reading is wrong for a nose-right sprite (sf = 0): the mirror would need π − a, not −a.

   But row 7 only checks `face_angle` 0.3 on the default nose-down sprite. There, the plan's formula and plain `rotation = face_angle`
   give the same result, so the row cannot tell them apart. Add:
   - (a) FIXED 0.3 on a nose-up fixture (`sprite_forward_angle = -PI/2`) → rotation ≡ PI + 0.3, compared with `angle_difference`.
   - (b) A `route.mirrored()` FIXED route on a nose-up or nose-right fixture. Assert that the world nose direction
     (`rotation + sprite_forward`) is the reflection π − h of the unmirrored one.

   Also update the `face_angle` doc comment (`enemy_route.gd:22`) to say "0 = nose down, PI/2 = left (the old `look_angle` convention)".

4. **The PLAYER facing row cannot fail as written.** The plan snaps the ship to face the player at spawn. With a static player and a
   slow route, the target angle barely changes per tick. So "one tick turns ≤ 3/64 rad" passes even with an unlimited turn rate. Fix:
   - After spawn, move the player to a large bearing change (for example, 150° to one side).
   - Assert that the first tick turns exactly `3/64` rad (±1e-6), toward the shorter side (checked with the sign of `angle_difference`).
   - Keep the "points at the player after 2 s" check.

## Should fix

5. **Reset camera shake after the test.** Row 4's `CameraShake.add(1.0)` leaves trauma on the autoload (`camera_shake.gd:26`). Trauma
   decays only in `_process`, at 1.5/s, and `WaveManager.spawn_position` still reads the shaken `cam.offset` (`wave_manager.gd:194`).
   Leftover shake would perturb any later test file that spawns through an `ArenaCamera`. Reset `CameraShake._trauma = 0.0` in
   `after_each`; the precedent is `test_open_space_boost_verb.gd:364-368`.

6. **`AssaultFrame.camera()` should not look up the `assault_arena` group itself.** `enemy_world.gd:5-8` states it is "the only code
   project-wide that looks that group up", and grep confirms that is true today. Use `EnemyWorld.arena(tree)` and then test
   `is ArenaCamera`. Fall back to `tree.root.get_camera_2d()` as planned.

7. **`RouteTimeline.exit_speed()` needs a precise definition and a test.**
   - Definition: the span ÷ duration of the last stored segment that is a leg, not a hold. Zero-length legs are already never stored
     (`route_timeline.gd:190`, `_MIN_SPAN`), so this is automatically "the last non-zero leg", as §2.4 says. A route whose last real
     segment is a hold (a stop on point n−2 followed by a zero-length last leg) must skip that hold, not divide 0 by its duration.
   - Test: `test_route_timeline.gd` is not sanctioned for edits, so put pure rows in `test_route_follower.gd`. Use a route whose last
     leg has `speed_after` set, so the exit speed differs from `route.speed`. Use `ease_legs` true, where the result must be the nominal
     speed, not the eased speed of 0. Add the hold case above.
   - Today only row 8b touches it, and only with one speed throughout.

8. **Make the EMP `cancel()` trigger once per window, not once ever, and test it.** "On the first such tick" is ambiguous. A one-shot
   flag that is never reset passes row 12 but would not cancel on a second EMP window later in the route's life. Specify that the flag
   resets on the tick the window ends. Extend row 12:
   - Two separate windows → 2 `cancel()` calls.
   - A refresh (`apply_emp` again) inside one window → still 1.

## Nits

9. State explicitly that exit mode (step 3) returns before cue firing, and add a one-line assertion: a cue at `total + 0.5` never fires
   while exiting. t4's "a cue after total_time never fires" depends on this ordering in t3's follower.
10. Row 9's rotation sub-assertion cannot discriminate. `_rotate_sprite()` (`base_enemy.gd:325-328`) rotates the `AnimatedSprite2D`
    child, never the root, so an early setup would not get its rotation overwritten. §2.4's stated reason is slightly off. The row still
    fails on an early setup through `is_armed()` and `suspended_count == 1`: `contact_profile` and `_brain` are null before
    `BaseEnemy._ready()`. Keep the rotation check, but don't count it as the guard.
11. Hull rect: don't assume the shape's rect is centred. Use
    `Rect2(cs.global_position + r.position * s, r.size * s)` with `r = shape.get_rect()`.
12. Hand-ticked rows should switch off the follower's own `_physics_process` (or never await), so a real frame cannot add an extra
    tick. Row 1 ("every tick") should also assert that it ran at least `n` ticks (*For every task* rule).
13. Say what a follower with a null `route` does: `push_error` and stay inert.

## Verified (no change needed)

- **Camera.** `arena_camera.gd:122-146`: the offset is written in `_physics_process`, not `_process` (the epic's "`_process`" was
  wrong; the plan corrects it).
  - :146 is the single `get_offset()` call.
  - :102-104 is `enemy_view_rect()` = `global_position + offset`.
  - The zoom early return is at :124, and the plan's reasoning about it holds.
  - With no shake, `offset - ZERO` is bit-identical. `test_enemy_world.gd:80-91` sets `offset` by hand and stays green.
- **Shake in the view rect.** No existing test depends on shake inside `enemy_view_rect()`. The graph's callers of
  `EnemyWorld.view_rect` are 13 production files and about 20 test rows, none of which kick `CameraShake`. Grep finds `CameraShake` only
  in `test_camera_shake.gd` and `test_open_space_boost_verb.gd`.
- **BaseEnemy line numbers are accurate:** `suspend_ai` :161, `answers_emp` :184, `apply_emp` :192, `_step_emp` :218 (one caller,
  :134), `_physics_process` returning while suspended :131 (which is why the follower must count the window).
- **Brain guard on `apply_emp`.** `suspend_ai` is called in production only by `EnemyPathMover` and by the fortress / dreadnought death
  path. Those bosses return early from `apply_emp` while `_dying` (`space_fortress.gd:454-457`, `dreadnought.gd:439-442`). So the
  `not _ai_suspended` guard changes nothing for any existing caller.
- **Other `answers_emp` overrides.** Defense turret, laser emitter, shield generator and jammer answer true unconditionally and are never
  suspended, so they are unaffected. The jammer's `apply_emp` (:71) only adds `field().suppress()` to `super`. A railed fighter still
  answers false, so `test_enemy_emp.gd:154` holds.
- **Carrier.** `carrier.gd:149-154`: the refresh call needs the guard, as the plan says. For row 14, `carrier.tscn:134-135` gives the
  `Brain` node no exported values, so swapping its script loses nothing. `@onready var _carrier_brain: CarrierBrain = $Brain` accepts a
  subclass. Using `set_script()` with an inner-class script before `add_child` already has a precedent at `test_enemy_emp.gd:39,216`,
  so that risk is resolved. Traced: the two `apply_emp` calls give started 0, refreshed 0 and a 6 s window only with both guards. Without
  the base change, `answers_emp` is false and the window stays 0.
- **EMP module.** `emp_blast_module.gd:34-71`: routing by `answers_emp()`, `_STUN_DURATION` 5.0, the immune list, and the
  `PROCESS_MODE_DISABLED` + `SceneTreeTimer` fallback all match the plan. The 8× clock in `test_emp_blast_module.gd:29-41` keeps one
  tick at 1/60 game-second, so "300 ± 1 ticks" is the right expectation.
- **Facing and suspension.** `enemy_path_mover.gd:62-71,94,96` (suspension sequence, travel facing, `look_angle`) and
  `enemy_mover.gd:365` (`sprite_forward_angle_of`, default PI/2) match the plan. TRAVEL row values are right: rightward with PI/2 → −PI/2;
  with −PI/2 → PI/2.
- **Row 12 arithmetic.** `apply_emp(1.0)` at dt = 1/64 holds for ticks 1–63 and resumes on tick 64. 1/64 is exact, so `_emp_left`
  reaches 0 exactly, which is ≤ `EMP_CLOCK_EPSILON`.
- **Contact arming.** `contact_profile.gd:62-90`: `setup()` disarms RAMMING, so the `await actor.ready` ordering is load-bearing, and
  row 9's `is_armed()` check is a real guard.
- **Route timeline.** `route_timeline.gd`: `sample()` already clamps and marks `done`. The plan's `total - _t <= 1e-6` done rule is
  stricter, and correct. Cue at 0.5 s → tick 32 is exact.
- **Single writer.** `test_enemy_mover_single_writer.gd` sweeps brains, `global/enemy_ai/*` and mover-driven roots, not
  `assault/scenes/systems/routes/`, so no allowlist change is needed (matches §2.4).

## Round 2

VERDICT: APPROVED

I re-read the revised `3-plan.md` against each finding from round 1. All thirteen are addressed. I re-traced every new row to check that it fails on the defect it is meant to catch.

- **1 (row 4 tolerance).** The shaken check now compares within 1e-3 per component, and its precondition requires `offset != follow_offset()` by more than 1e-3. The control (offset set by hand, no shake) is still an exact `assert_eq`, which is bit-exact because `offset - ZERO` is exact. Resolved.
- **2 (gate time).** Row 6 is folded into row 13, and a hand-ticked row still checks `tick_count == 0`.
  - Row 13 runs at 16×: 300 ticks at 960 ticks/s is about 0.31 s.
  - Its ±1 tolerance is counted in ticks, so the 16× clock does not loosen it.
  - The whole-file estimate of 0.6–0.7 s is plausible against the 0.9 s limit.
  - Resolved; see the nit below about the fallback.
- **3 (FIXED convention).** The nose-up row expects PI + 0.3. Plain `rotation = face_angle` would give 0.3 there, so this row now fails on the wrong formula.
  - The mirror row uses a nose-right fixture (sprite forward 0). Under the plan's formula the nose points at π/2 + 0.3, and the mirrored route's nose at π/2 − 0.3, which is exactly the reflection π − h.
  - Under plain `rotation = face_angle`, the noses would be 0.3 and −0.3. The reflection of 0.3 is π − 0.3, not −0.3, so the row fails on the wrong convention.
  - The doc comment update is in the plan. Resolved.
- **4 (PLAYER).** The player now jumps to a bearing about 150° away, and the row asserts the first tick turns exactly 3/64 rad toward the shorter side.
  - The gap is far larger than 3/64, so the clamp always applies.
  - The ship's own movement on that tick does not change the step size.
  - Resolved.
- **5–8.** The `after_each` reset of `CameraShake._trauma` is in. `AssaultFrame.camera()` now goes through `EnemyWorld.arena()`.
  - `exit_speed()` is defined as the last stored leg, skipping a trailing hold, and it has pure rows. With `speed_after` 400 it must return 400 (≠ `route.speed`). With `ease_legs` it must return the nominal speed, not 0. The trailing-hold case and the one-point route are covered.
  - The trailing-hold row is constructible: a stop on point n−2 is legal, and `route_timeline.gd:190` does not store a zero-length leg.
  - The `_emp_held` flag clears on the tick the window ends, and the rows assert a refresh gives 1 cancel and a second window gives 2.
  - Resolved.
- **9–13.** Exit mode returns before cues and has a row (a cue at total + 0.5). The rotation in row 9 is relabelled as not the guard. The hull rect is no longer assumed centred. The follower's own physics is off in hand-ticked rows, and row 1 asserts its tick count. A null route leaves the follower inert, with a row. Resolved.

**Remaining nit (not blocking).** The fallback "if over, row 13's route is shortened first" would save almost nothing. Row 13's cost is the 300-tick EMP window set by `EMPBlastModule._STUN_DURATION` (`emp_blast_module.gd:5`), and the route has to outlast that window anyway. If the measurement in step 5 comes in over the limit, the real levers are:
- trimming the ticks the row runs after the route resumes;
- spending less on spawn and setup, for example by sharing the harness.

Lowering a tick count or a duration is not allowed (README *Gate time* rules). Note this in DECISIONS if it happens. It does not block approval, because the estimate already fits.
