VERDICT: CHANGES_REQUESTED

Reviewed `3-plan.md` and `1-context.md` against epic `cmug256tc003lm52wbdoxucrr/3-plan.md` ("For every task", §2.1, §2.7–§2.7.4, §2.15, §2.16) and the code.

## What holds (checked, no change needed)

- **Sign conventions.** D5 tangent point `dir.rotated(e·asin(R/d))`: with e = −1 the target ends up on the starboard side (`h.rotated(+PI/2)`). The orbit tangent `dir.rotated(e·PI/2)` with e = −1 is screen-clockwise, and e = +1 (port dead) is counter-clockwise. The D3 yaw bias `−s·0.05` (s = +1 port) rotates the heading toward port. D2's per-side clamp plus bias gives ω_dead = turn_rate + bias and ω_live = turn_rate·live_turn − bias, which matches the epic exactly. The stadium runs counter-clockwise with every turn to port, starboard facing down on the rightward leg and port facing down on the leftward one. All correct.
- **Radius formula.** sqrt(v² + drift²)/ω is right for a drift that stays perpendicular to the heading. The hand-ticked polygon error is O((ω·dt)²), which is negligible.
- **Single writer.** The brain only calls `request_velocity` / `face_toward`. `heading.rotated(` does not match the gate's `rotate\s*\(` receiver pattern (`tests/integration/test_enemy_mover_single_writer.gd:35-49`). `actor.rotation` is already read today (`dreadnought_brain.gd:108`, gate green).
- **D1 (the brain's heading is authoritative)** is sound:
  - `EnemyMover.step()` measures the face point after `move_and_slide()` (`enemy_mover.gd:280-288`).
  - With `max_turn_rate` 2.5 and `turn_lerp` 0 (`dreadnought.tscn:174-180`), the mover lands the rotation on the heading.
  - The t6 shell row that sets `rotation` and then reads `heading()` without ticking (`test_dreadnought.gd:582-584`) stays valid.
- **§25 movement snapshot.** The brain hears both start phases at bind (`test_dreadnought.gd:378ff`). The root writes `_dead_engine_side` before forwarding (`dreadnought.gd:251-268`). Every path P1–P3 moves at least one snapshot field, and with MOVEMENT plus VISUALS built, `_assert_declared_changes` (`test_dreadnought.gd:173`) already requires 2 changed keys on every path.
- **Reuse.** `AnchorIdle` is used for noticing only. Its COMBAT → RETURNING (`anchor_idle.gd:62-71`) has no 4 s delay and no hull leash, so not using it there is justified.
- **Config and scene.** The config stays flat. `constraint_mode` AUTO matches epic §2.7.3. The corridor's visible rect (`assault_corridor_constraint.gd:95-100`, x −100…1380, y −380…1100) contains the stadium.
- **Gate time.** I estimate about 25k hand ticks, which is plausible inside 2.0 s with the dt lever.

## Findings

**F1 (must fix): the test seam's STRAIGHT contradicts D2, and row 2's drift assertion cannot catch lost drift in Open Space.**

- D9 defines STRAIGHT as "the heading itself", re-read every tick. The clamp is then 0 every tick, and the bias turns the hull 0.05 rad/s toward the dead side without ever being corrected. That contradicts D2's "a straight request settles a negligible bias·dt off the wanted heading".
- Over 5 s in Open Space (v = 78 px/s, curvature radius 1560 px) the curve alone moves the hull 1560·(1 − cos 0.25) ≈ 48.5 px sideways relative to the start heading. That beats the plan's "> 0.5 × drift × 5" = 45 px even with `one_engine_drift` = 0. In Assault it is 36 px, so only that harness catches the bug.
- "Perpendicular to the heading" is ambiguous when the heading turns 14°.
- Fix:
  - Make STRAIGHT hold the world heading captured when the request is set, so the bias is corrected the way guidance corrects it.
  - Assert that the heading stays within bias·dt (plus ε) of that captured heading.
  - Assert lateral displacement = `one_engine_drift` × 5 s within 5 % in both harnesses (the drift is then exact, 90 px).

**F2 (must fix): row 7's listing overshoot does not measure an end-turn overshoot, and cannot detect a missing live-side slowdown.**

- With the starboard engine dead, the drift on the upper leg (heading left) points along starboard = `(-h.y, h.x)` = (0, −1), i.e. up and outward.
- Pure pursuit settles where the hull's lateral velocity cancels the drift: θ = asin(18/58.5) ≈ 17.9°, which puts the hull 120·tan θ ≈ 39 px off the leg, at y ≈ 121.
- So "min y < 152 over a lap" holds on the straight leg alone. It stays green with symmetric turn rates (no `one_engine_live_turn`) and with no end-turn overshoot at all. The epic's row says "overshoots the upper leg by more than 8 px **at an end turn**".
- Fix:
  - Measure the overshoot within the end-turn region (|x − cx| > `assault_sweep_half_width`), relative to the upper leg's own settled y (for example, the mean y over the middle half of the leg). The starboard-dead case must show > 8 px and the port-dead case ≤ 8 px.
  - Or add a control: the same run with `one_engine_live_turn` raised until ω_live ≥ v/r must not overshoot.
- Make ENEMY.md say what actually happens: the ≈ 39 px leg offset toward the dead side, inward with the port engine dead, outward with the starboard engine dead.

**F3 (minor): D5's radial correction is stated in words only.**

- Write it as a formula: `desired = dir.rotated(e × (PI/2 − corr))`, with corr = clamp((d − R)·gain, ±max).
- "Rotated toward T" needs sign −e, which an implementer can easily get backwards. Row 4's 700 ± 150 band would still catch it, but only through a slow divergence.

**F4 (minor): `turn_asym` should state its zero-vector behaviour.**

- It should match `Steering.turn_toward` (`global/enemy_ai/steering.gd:170`): zero `desired` holds the heading.
- Cite `turn_toward` as the symmetric precedent; it is the existing "only way a brain bends a path".
- Cases that produce a zero desired: the guidance with the player exactly at the hull, and HOLD with no player. D4 says what HUNT does with no player but not what HOLD does; state it (hold the heading).

**F5 (minor): row 4's listing case must not depend on a hunted seed.**

- The brain's `rng` is shared with `build_mounts` and `BossReinforcements` (`dreadnought.gd:118-123`). Any draw t8 adds before `_start()` silently changes which side a seed gives.
- Fix: read `engaged_side()` after the first tick, kill the engine on the opposite side, and assert that precondition explicitly.

**F6 (minor): the Assault centre x is unbounded.**

- At the leg ends the hull's x half-extent is 104, so the hull stays inside `projectile_world_rect()` only for cx ≈ 440–840 (and inside the corridor's visible x only for cx ≤ 880). The epic fixes cx = spawn x, so do not clamp it.
- Document the valid spawn range in ENEMY.md beside the camera-pan limit, both owned by Ph15.

**F7 (minor): the Risks section allows a band change without escalation.**

- "A documented tolerance" for the [152, 408] band would change an epic acceptance number. Escalate it or put it in DECISIONS.md; do not widen it in the test.

---

# Round 2

VERDICT: APPROVED

I re-checked revision 2 of `3-plan.md` against each round-1 finding.

- **F1, fixed (D9, row 2).**
  - STRAIGHT now holds `_straight_heading`, captured when the request starts. Each tick the per-side clamp (`turn_asym`) corrects the previous tick's bias, then adds `bias·dt` again. The heading therefore stays exactly `bias·dt` off the captured heading, so the bound `bias·dt + 1e-4` is right.
  - The tilt adds about 78·8e-4·5 ≈ 0.3 px of sideways error over 5 s, against a 90 ± 4.5 px band, so the drift assertion is now exact and can fail.
  - The plan records why it is stricter than the epic's "> 0.5 × drift × 5".
- **F2, fixed (row 7).**
  - Overshoot is now measured from the settled upper-leg y, which cancels the ≈ 39 px drift offset.
  - The control uses `one_engine_live_turn` 1.0: ω_live = 0.9 − 0.05 = 0.85, and v / r = 58.5 / 120 = 0.49 (matches the plan). The control isolates the slow live-side turn.
  - The coordinator's throw-away simulation (34.7 / 2.3 / 2.8 px; twin engines y [160.1, 399.9]) puts each threshold well clear of the measured values. Twin engines stay inside the [152, 408] band.
- **F3, fixed (D5).** `dir.rotated(e × (PI/2 − corr))`: with e = −1 and corr > 0 this is `dir.rotated(−PI/2 + corr)`, which turns toward T. Correct.
- **F4, fixed (D2, D6).** A zero `desired` holds the heading (the `Steering.turn_toward` contract is cited), and HOLD with no player holds the heading.
- **F5, fixed (row 4).**
  - Killing broadside D first makes `_update_side` pick −D, because the side-switch clock starts ready. Killing engine D then forces side D.
  - The row is now independent of the rng draw order. It also covers the epic's "orbits with its silent side to the player" combination.
- **F6, F7, fixed.** The valid spawn range (≈ 440–840) goes into ENEMY.md in build step 6. The [152, 408] band is never widened: the lookahead is the only lever, else escalate.

Non-blocking note: the Risks line still says "≈ 22 000 hand ticks". Row 7's three listing runs of ≥ 15 s plus a lap at 58.5 px/s (≈ 39 s) each push the file toward ≈ 30 000. Measure it against the 2.0 s allotment as planned; the dt 1/30 lever stays available.
