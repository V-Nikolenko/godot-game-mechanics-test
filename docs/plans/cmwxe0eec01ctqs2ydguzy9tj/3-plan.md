# Ph12 t7 — the Dreadnought hunts on long arcs, swings round with jets, lists or stops dead as it loses engines

Epic plan: `docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md` §2.1, §2.7 (rows §2.7.4), §2.15, §2.16. Context: `1-context.md`.

## Problem

After t6 the Dreadnought is a hull that never moves: its brain's movement `Phase` stays IDLE and nothing requests a velocity. The player should meet a
warship that hunts them: in Open Space it closes on a curve (never head-on), settles into a wide 700 px orbit turning one broadside to the player, swaps
sides when that broadside is wrecked, fires side jets to swing round when the player sits behind it, and gives up and goes home when the player leaves
its zone. Losing one engine makes it visibly lopsided (fast tight turns one way, wide slow turns the other, a sideways crab toward the dead side);
losing both stops it dead, only slewing on thrusters. In Assault it flies a stadium loop in the top half of the view, alternating broadsides on each
leg. Critical damage makes it faster. Every change is measurable on positions (never the sprite).

## Design

Everything lives in `dreadnought_brain.gd` (plus a `Movement` config group, one scene field, tests and docs). The epic plan's design (§2.7) is followed
as written; this section fixes the implementation choices the epic leaves open.

### D1. The brain's heading is authoritative

The brain keeps a unit `_heading` (world space), initialised from `actor.rotation` on its first tick (`_start()`); `heading()` returns it once started
and keeps the t6 rotation-derived answer before that (the t6 shell row sets `rotation` and reads `heading()` without ticking). Each tick:
`mover.request_velocity(_heading × speed + drift)` and `mover.face_toward(pos + _heading × FACE_REACH)` (`FACE_REACH` 10000). The mover (`turn_lerp` 0,
`max_turn_rate` 2.5 > every brain rate: 0.875 rad/s with jets, 0.9 Assault) then sets the rotation to the heading exactly.
**Rejected:** re-deriving the heading from `actor.rotation` every tick. The face direction is measured from the position *after* `move_and_slide()`,
so with a sideways drift each tick tilts the facing by ≈ drift·dt / FACE_REACH, and a re-derived heading accumulates it (≈ 0.5 % of ω_dead over a
listing turn — inside the 5 % tolerance but systematic). Positions in the tests are then the exact integral of the brain's model.

### D2. The turn model

`static func turn_asym(heading, desired, rate_port, rate_starboard, delta) -> Vector2`: the signed angle `heading.angle_to(desired)` clamped to
`[−rate_port·delta, +rate_starboard·delta]` (a port turn decreases the angle); a zero `desired` holds the heading — the asymmetric form of
`Steering.turn_toward` (`global/enemy_ai/steering.gd`), which cannot take two rates (review F4). Then the yaw bias: `heading.rotated(yaw_bias · delta)` (signed, rad/s,
negative = toward port). With jets the two rates (not the bias) are × `jets_turn_factor`. So a full turn toward the dead side runs at
`turn_rate + bias`, toward the live side at `turn_rate × one_engine_live_turn − bias` — the epic's ω_dead / ω_live exactly — and a straight request
settles a negligible `bias·dt` off the wanted heading.

Drift: `+ one_engine_drift × side_vector(dead side)` (port vector `Vector2(h.y, −h.x)`), perpendicular to the heading and turning with it, so a constant
full turn traces radius `sqrt(v² + drift²) / ω` (§2.7.2).

### D3. Movement fields are written only in `on_boss_phase` (§25)

`_recompute_movement()` runs on every `on_boss_phase` from (engine phase, `critical` reached, dead side read from the root's `dead_engine_side()`),
which the root writes before forwarding `listing`:

| Field | twin_engines | listing (dead side s: +1 port, −1 starboard) | crippled |
|---|---|---|---|
| `speed_factor` | 1 (× `critical_speed_factor` once critical) | `one_engine_speed` (× critical) | 0 |
| `turn_factor_port` / `_starboard` | 1 / 1 | dead side 1, live side `one_engine_live_turn` | 0 / 0 |
| `yaw_bias` (signed rad/s) | 0 | −s × `one_engine_yaw_bias` | 0 |
| `translation_enabled` | true | true | false |
| `thruster_turn_rate` | 0 | 0 | `thruster_turn_rate` (× `critical_thruster_factor` once critical) |
| `ram_enabled` | false (t10 writes it) | false | false |

`movement_snapshot()` = `[speed_factor, turn_factor_port, turn_factor_starboard, yaw_bias, translation_enabled, thruster_turn_rate, ram_enabled]`.
Every §25 path gains ≥ 1 movement change per declared MOVEMENT entry: `listing` (speed / turn / bias), `crippled` (speed 0, translation, thruster),
`critical` with an engine (speed × 1.15), `critical` while crippled (thruster × 1.5). The base speed / rate per mode is read from the config at use
(`cruise_speed` / `turn_rate` in Open Space, `assault_cruise_speed` / `assault_turn_rate` in Assault); the factors are mode-free.

### D4. Brain phases

- **Open Space:** `_start()`: `patrol_anchor` defaults to the spawn; `start_engaged` → HUNT, never leashed; else an `AnchorIdle(anchor, perceive_radius,
  lose_radius, notice_time, idle_radius)` drives IDLE → NOTICING → HUNT (it is updated only while IDLE / NOTICING; its COMBAT → RETURNING is not used,
  because the epic's lose rule has a 4 s delay and a hull leash AnchorIdle does not have). IDLE and NOTICING fly the idle orbit (the same orbit guidance,
  centre `patrol_anchor`, radius `idle_radius`, `idle_speed`).
  HUNT → RETURNING when the player has been beyond `lose_radius` of the hull for `lose_seconds` (accumulated, reset when inside) or the hull is beyond
  `hunt_leash_radius` from the anchor. RETURNING steers to the anchor at `return_speed` and becomes IDLE (a fresh `AnchorIdle`) within `idle_radius`; it
  does not re-notice on the way (a hull that re-noticed at the leash edge would flap between HUNT and RETURNING there). Not engaged while returning
  (weapons cold, no wake: t8 / t9 read `is_engaged()`).
- **Assault:** ENTER (straight down at `assault_enter_speed`) while the hull centre is above `assault_leg_high_y`, then HUNT (the stadium). An Assault
  spawn already at or below the upper leg starts in HUNT.
- **Crippled** (translation off): HOLD from any phase except ENTER (the scripted entry finishes first; both engines can hardly be hit while the stern is
  above the view). HOLD is engaged.
- **No player:** HUNT keeps flying — Open Space the idle orbit round the anchor, Assault the stadium (it does not need the player).

### D5. Open Space hunt guidance (§2.7.1)

- T = `TargetInfo.predicted_position(hunt_lead)`, d = |T − p|, `e` = engaged side (+1 port, −1 starboard).
- d > `loiter_radius + close_band`: desired = `(T − p).normalized().rotated(e × asin(loiter_radius / d))` (the tangent point on the engaged side).
- otherwise: desired = `(T − p).normalized().rotated(e × (PI/2 − corr))`, corr = `clamp((d − loiter_radius) × radial_gain, −radial_correction_max,
  radial_correction_max)` (`radial_correction_max` 0.6 is a config field: the epic's ±0.6). corr 0 is the orbit tangent (e = −1: the centre on the starboard side,
  a clockwise orbit); corr > 0 (outside the circle) turns the desired heading toward T. (Review F3.)
- Side choice (`_update_side`, twin_engines / critical / crippled): prefer the side whose broadside lives; both or neither → keep; at most one switch per
  `side_switch_min` (the clock starts ready). Seeded 50 / 50 from `rng` in `_start()`. In `listing` the side is the dead engine's side, no hysteresis.
  `engaged_side()` is public.
- Jets (Open Space HUNT only, never while crippled / HOLD): the player within ±`stern_arc_deg` of the stern (−heading) and within `loiter_radius +
  close_band` accumulates `_jets_trigger_time` (reset when outside); at `jets_trigger` with `_jets_cooldown_left` ≤ 0 → `_jets_left = jets_seconds`,
  `_jets_cooldown_left = jets_cooldown` (counted from the start). `jets_active()` = `_jets_left > 1e-6`.

### D6. Crippled HOLD (§2.7.2)

`request_velocity(ZERO)` every tick; the heading turns (symmetric, no bias, no jets) at the snapshot's `thruster_turn_rate` toward: the engaged broadside
abeam to the player (`to_player.rotated(e × PI/2)`) if that side's broadside lives (side chosen by `_update_side`), else the bow (`to_player`). In
Assault the side at HOLD entry is the one currently facing the player more (then `_update_side` keeps it). No player: the heading is held.

### D7. Assault stadium (§2.7.3)

Centre x `cx` = the hull's x at `_start()` (after the root's world anchoring). Legs y `assault_leg_high_y` 160 / `assault_leg_low_y` 400 over
`cx ± assault_sweep_half_width`; end radius r = (low − high) / 2 derived (never a config field); end centres (`cx ± half_width`, (high + low) / 2).
Parametrised by arc length s from the upper leg's right end, counter-clockwise on screen (upper leg leftwards, left semicircle, lower leg rightwards,
right semicircle). `_stadium_project(p) -> s` (nearest point over the four segments) and `_stadium_point(s)`; pure pursuit: desired = toward
`_stadium_point(project(p) + assault_track_lookahead)`, turned at the side rates (listing factors and bias apply; no jets in Assault), speed
`assault_cruise_speed × speed_factor`.

### D8. Scene and config

- `EnemyMover.constraint_mode` 1 (NONE) → 0 (AUTO), as epic §2.7.3 states (t6 copied the fortress's NONE); the corridor's visible rect contains the
  stadium, so it is a no-op once entered; t10's ram expects the filter.
- `DreadnoughtConfig` group `Movement` (all §2.7 / §2.16 values): `cruise_speed` 120, `turn_rate` 0.35, `idle_speed` 50, `idle_radius` 300 (judgement:
  50 / 300 = 0.17 rad/s < `turn_rate`), `perceive_radius` 1100, `notice_time` 0.8 [fortress], `lose_radius` 1800, `lose_seconds` 4.0, `hunt_leash_radius`
  1400, `return_speed` 90, `hunt_lead` 1.0, `loiter_radius` 700, `close_band` 300, `radial_gain` 0.002, `radial_correction_max` 0.6, `side_switch_min` 6.0,
  `stern_arc_deg` 40, `jets_trigger` 1.5, `jets_cooldown` 8.0, `jets_seconds` 1.5, `jets_turn_factor` 2.5; group `Engine loss`: `one_engine_speed` 0.65,
  `one_engine_live_turn` 0.5, `one_engine_yaw_bias` 0.05, `one_engine_drift` 18, `thruster_turn_rate` 0.12, `critical_thruster_factor` 1.5,
  `critical_speed_factor` 1.15; group `Assault`: `assault_enter_speed` 140, `assault_leg_high_y` 160, `assault_leg_low_y` 400, `assault_sweep_half_width`
  380, `assault_cruise_speed` 90, `assault_turn_rate` 0.9, `assault_track_lookahead` 120.

### D9. Test seam

`var turn_request: TurnRequest` (`enum TurnRequest { NONE, PORT, STARBOARD, STRAIGHT }`): anything but NONE replaces the guidance's desired heading
(full port: the heading rotated −PI/2; full starboard: +PI/2) at the mode's hunt speed, in every phase except HOLD (where it replaces the thruster
target the same way). **STRAIGHT holds the world heading captured on the first tick of the request** (`_straight_heading`, recaptured whenever the
request changes), so the bias is corrected the way guidance corrects it (review F1). Used by rows 1–2 only ("a fixed full turn request").

## Build sequence

1. Config group fields (`.gd` + `.tres`), scene `constraint_mode` AUTO. Tests: config rows (invariants, stadium cap) fail first.
2. `tests/integration/test_dreadnought_movement.gd` rows 1–7 (failing), `BUILT_KEYS` + shell row update in `test_dreadnought.gd`.
3. Brain: heading model, `turn_asym`, `_recompute_movement`, `movement_snapshot`, seam → rows 1–3 green.
4. Open Space hunt, side choice, jets, idle / return → rows 4–6 green.
5. Assault ENTER + stadium → row 7 green.
6. `test_dreadnought.gd` §25 rows green with MOVEMENT; single-writer gate; `ENEMY.md` (movement; the known camera-pan limit owned by Ph15; the
   listing leg offset ≈ 39 px toward the dead side; the valid Assault spawn x ≈ 440–840 for the hull to stay inside `projectile_world_rect()` at the leg
   ends, also Ph15's, review F6);
   `DECISIONS.md` `### Phase 12, built in t7`; gate time in `tests/README.md`; `verify.sh`.

## Test plan — `tests/integration/test_dreadnought_movement.gd`

Quiet fixture spawn, `FIXTURE.hand_tick(d, 1/60)`; circle radii by an algebraic least-squares fit (Kåsa) over the sampled positions.
1. `test_twin_engines_turn_equally_both_ways` (both harnesses): full port 6 s then a fresh spawn full starboard 6 s; radii equal within 2 % and equal to
   (mode speed / mode turn rate) within 3 %. Spawn points are chosen so the circles stay inside the Assault corridor's visible rect.
2. `test_one_engine_lists_toward_its_dead_side` (both harnesses, parameterised over the dead side): ratio (radius toward the live side ÷ toward the dead
   side) = (turn_rate + bias) / (turn_rate × live_turn − bias) from the config within 5 %; each radius = sqrt(v² + drift²) / ω within 5 %; straight 5 s:
   the heading stays within bias·dt + 1e-4 rad of the captured one, the displacement perpendicular to it toward the dead side = drift × 5 s within 5 %
   (this is stricter than the epic's "> 0.5 × drift × 5", which a bias-curved track passes with no drift at all: review F1); along-nose speed =
   one_engine_speed × mode speed within 1 %.
   `test_engine_loss_config_invariants`: ω_live > 0 and ω_dead ≥ one_engine_speed × cruise_speed / loiter_radius.
3. `test_both_engines_dead_stops_and_slews_on_thrusters` (both): 5 s, displacement ≤ 1 px; |Δrotation| over 1 s = thruster_turn_rate within 2 %, and the
   angle to the wanted bearing shrinks; after the core to 35 %: × critical_thruster_factor. Boundary: with one engine left (listing) it still translates.
4. `test_open_space_hunt_closes_on_a_curve_then_orbits` (Open Space): from 1600 px (player on the engaged side, stationary), while d > 1000 the heading is
   never within 10° of the player; after the approach, 20 s inside 700 ± 150 with the engaged broadside within 30° of abeam.
   `test_the_orbit_side_follows_the_live_broadside`: kill the engaged broadside → `engaged_side()` flips at once and the orbit's angular direction about the
   player reverses within 25 s. `test_listing_orbits_toward_the_dead_side` (parameterised over the dead side D, never on a hunted seed:
   review F5): kill the broadside on side D first, so after the first tick `engaged_side()` is −D (asserted as a precondition), then the engine on side D:
   `engaged_side()` = D at once (forced, no hysteresis, even though that broadside is dead) and the angular direction matches (port dead → counter-clockwise).
5. `test_jets_fire_from_the_stern_arc` (Open Space): player kept 600 px astern every tick: no jets before 1.5 s, jets at 1.5 s, the heading turns at
   turn_rate × 2.5 (within 2 %) while active (1.5 s), then not again until 8 s after the first. Boundary: a crippled hull with the player astern for 5 s
   never fires jets.
6. `test_lost_player_sends_it_home` (Open Space, not engaged, anchor set): notices → HUNT; player moved 2600 px away: still HUNT at 3.9 s, RETURNING by
   4.1 s, closing on the anchor at `return_speed`; IDLE within `idle_radius`. `test_the_leash_sends_it_home`: hull beyond `hunt_leash_radius` from its
   anchor with the player near → RETURNING. `test_start_engaged_never_returns`: player 2600 px away for 6 s, still HUNT.
7. `test_assault_stadium` (Assault): ENTER from y −300 ends with the hull centre at 160 ± 8; over two laps the centre stays in y [152, 408] and x cx ±
   508; on each leg (|heading.y| < 0.1) the side facing down is starboard on rightward legs and port on leftward ones, both seen ≥ 2 times; every tick
   from the end of ENTER the four hull corners lie inside `EnemyWorld.projectile_world_rect()`. `test_assault_listing_overshoots_only_toward_its_live_side`:
   overshoot = (the upper leg's settled y: the mean hull y over |x − cx| < half_width / 2 on the upper half, after the first 15 s) − (the minimum
   hull y over the same window); the drift moves the whole leg ≈ 39 px toward the dead side (outward with the starboard engine dead, inward with the port
   one), which this measure ignores (review F2). Starboard engine dead (the loop's port turns are toward the live side) → overshoot > 8 px; port engine dead
   → ≤ 8 px; **control**: starboard dead with `one_engine_live_turn` raised to 1.0 (ω_live 0.85 ≥ v / r 0.49) → ≤ 8 px, so the measure sees the slow
   live-side turn and not the drift. (A throw-away simulation of the model gave 34.7 / 2.3 / 2.8 px, and 1.4 px with two engines.) Config row
   `test_assault_stadium_fits_its_turn_rate`: assault_cruise_speed / ((low − high) / 2) ≤ assault_turn_rate.
8. `test_dreadnought.gd`: `BUILT_KEYS` gains MOVEMENT (the three paths, incl. crippled-then-critical ≥ 2), the shell row reads the new snapshot.

Boundary cases: the 36 % core (t6) stays; row 3's one-engine control; row 5's crippled refusal; row 6's 3.9 s still-HUNT; row 7's dead-side no-overshoot.
`test_enemy_mover_single_writer.gd` already sweeps every `*_brain.gd`.

## Risks

- Pure pursuit overshoot at the end of a U-turn could exceed 8 px outside the legs (simulated: twin engines stay in y [160.1, 399.9]). The epic's
  [152, 408] band is an acceptance number: it is never widened in the test; if it fails, the lookahead (config) is the only lever, recorded in
  DECISIONS.md, else escalate (review F7).
- The orbit convergence (radial gain 0.002 rad/px, heading lag) may oscillate; the 700 ± 150 band is wide. If it fails, the radial gain is the lever
  (epic value; a change goes into DECISIONS).
- Gate time: ≈ 22 000 hand ticks across the file; measured, target ≤ 2.0 s. Lever: dt 1/30 for the long rows (still far below every rate's step).

## Out of scope

Weapons and the broadside fire turn cap (t8), the wake (t9), the ram and `ram_enabled` (t10), bays (t11), art (t13), hub placement (t14), fitting the
Assault loop to the camera pan (Ph15; documented as a known limit).

## Revision 2 (answering review round 1)

F1 STRAIGHT holds a captured heading and row 2 asserts the drift exactly (D9, row 2). F2 the Assault listing overshoot is measured against the settled
leg, with a fast-live-turn control (row 7; numbers from a throw-away simulation). F3 the orbit formula is written out (D5). F4 `turn_asym` holds on a zero
target; HOLD with no player holds the heading (D2, D6). F5 the listing row forces the pre-listing side by killing a broadside (row 4). F6 the valid Assault
spawn range goes into ENEMY.md (build step 6). F7 the [152, 408] band is never widened (Risks).

## Revision 3 (as built, after measurement)

Row 7's listing overshoot: the revision-2 simulation numbers (34.7 / 2.3 / 2.8 px) came from a throw-away script that counted the yaw bias twice (it subtracted
the bias from the clamp *and* added it). Measured on the real brain, the crab moves the whole loop ≈ 40 px toward the dead side and the slow live-side end turn
fits between the drifted legs, so "overshoot past the settled leg" is ≈ 3.0 px for the starboard-dead hull — the measure cannot see the turn with the crab on.
The row as built asserts (a) the epic's literal row with the crab on (starboard dead: min y 119.6 < 152; port dead: min y 197.2 ≥ 152) and (b) the turn
asymmetry with `one_engine_drift` 0 on the private config (starboard dead: overshoot 50.9 px > 8; port dead 2.4 ≤ 8; control with `one_engine_live_turn` 1.0:
≤ 8). Mutation checks: dropping the crab, symmetric turn factors and a flipped orbit side each fail the file. Recorded in DECISIONS.md (Phase 12, built in t7).
