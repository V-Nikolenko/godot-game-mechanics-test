# Laser Tender — the controller ship that launches a moving laser wall

**Role:** A slow carrier with two Twin-Laser Drones docked in visible cradles. It holds at range, its cradles glow for a moment, and it launches both
drones in a V toward two points either side of where the player is going. They land as a `|---|` wall across that route, warn, and advance through it
as one wall of fixed length (IDEAS §6.10, Attack B: the "controller ship").
**Fantasy / threat:** Not a gun but a trap-setter: it cuts off the escape route instead of shooting at you. The real danger is the wall it puts out; the
tender itself is a priority target because killing it ends the supply of walls.

> **Build state (Phase 8, t13).** Built: the scene and shell, the flat config, `LaserTenderBrain` (the full append-only `Phase` enum; APPROACH / HOLD /
> LAUNCH / WAIT / REARM / DISENGAGE played), the `launch_pair(points)` seam, the Attack B points (Open Space prediction, Assault vertical / horizontal
> walls), the rig's LAUNCHED phase and fixed launched frame, one live pair, rearm, docking of a lone returning drone, the Assault variant (one launch per
> life, the cradle-telegraph deferral), `WaveBuilder.laser_tender()`. **Hub idle and measured exit (t14):** IDLE / NOTICING / RETURNING, the recall of
> a launched pair, the one rearm clock, and the Assault exit measured over `corridor_starts()` (below). **Art:** done in t16 (`laser_tender.png`, `laser_tender_cradle_drone.png`). **Hub placement (t18):** draw 16 of `SectorHub._spawn_patrol()`, anchor 112.5 deg on the 2600 ring. **Level 1 (t19):** one in Planet Approach's 2.0 s wave, now a route spawn. Plan: `docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md` §2.13; task plan `docs/plans/cmvqw0vnz018nqs2xv56q6a0a/3-plan.md`. The drones and the rig
> are `../twin_laser_drone/` ([ENEMY.md](../twin_laser_drone/ENEMY.md)).

---

## Stats

| Property | Value |
|---|---|
| HP | 160 (`laser_tender_config.tres`) |
| Damage | 15 contact (`ContactHitBox`, `ContactProfile` COLLISION). No gun: the damage is its pair's beam (`twin_beam.tscn`) |
| Speed | `max_speed` 200, `acceleration` 400; DISENGAGE `exit_speed` 380 |
| Body | one `CircleShape2D` r 40 shared by the body (layer 1 / mask 1), the `HurtBox` (512 / 65) and the `ContactHitBox` (256 / 0) |
| Cradles | `CradleL` (-24, -15) and `CradleR` (24, -15), `Marker2D`s on the two round bays of the hull art, each with a `DockedDrone` (`Sprite2D`, `laser_tender_cradle_drone.png`, 28 px) shown while that cradle holds a drone and hidden after launch, so the bay reads empty (the bay is baked into the hull) |
| Light | `StateLight` at (0, 10), between the cradles: CHARGING through the 0.6 s cradle telegraph (LAUNCH), OFF otherwise |
| Sprite | `Sprite2D` `laser_tender.png` (96 px, a nose-down shield hull with two round empty bays); hit flash animates `Sprite2D:self_modulate`; steel-blue edge light on the outline (`scripts/rim-sprite.sh`, Phase 17) so it reads against space |
| Scene / config | `laser_tender.tscn` / `laser_tender_config.tres` (flat `LaserTenderConfig`) |
| Hazards | `hazard_avoidance` 0.8, `hazard_margin` 24, `hazard_resistance` 0.3; `wreck_chance` 0.35, `wreck_size` 1 (medium, the Mine Layer's); score 120; `counts_as_escape` true |

Every value is a plan §2.21 *starting value* (judgement, not play-tested).

---

## Behaviour

`LaserTenderBrain.Phase { APPROACH, HOLD, LAUNCH, WAIT, REARM, DISENGAGE, IDLE, NOTICING, RETURNING }` (append-only), `signal phase_changed(new_phase: int)`,
`signal launched(pair: TwinLaserPair)`. Transitions cascade inside one tick (APPROACH -> HOLD -> LAUNCH; REARM -> HOLD -> LAUNCH).

- **APPROACH / HOLD.** Open Space: `arrive` at `preferred_range` 650 from the player, facing it; within `range_tolerance` 80 -> HOLD, a broad arc
  (`mover.orbit`, `arc_rate` 0.12 rad/s, direction from the brain's rng). Assault: see below.
- **LAUNCH** (needs both cradles full, no live pair of its own, line of sight on the physics step): the cradle light CHARGING for `launch_telegraph` 0.6 s,
  then `launch_pair(attack_b_points())`. Refuses a tow (`accepts_tow()` false only here).
- **EMP (Phase 9 t5):** `on_emp_started()` drops a LAUNCH in progress (the cradle light leaves CHARGING on the call): back to HOLD, or DISENGAGE when a spent Assault budget had made that launch its last act. The brain is not ticked for the window; afterwards a launch needs the full `launch_telegraph` again. A pair already launched is two drones with their own EMP answer.
- **WAIT** while its pair is intact; then **REARM** for `rearm_seconds` 7.0 with empty cradles; then `rearm_cradles()` and HOLD again. **At most one live pair.**
- **Docking** (Open Space, every phase but DISENGAGE): a drone it launched (any rig) whose brain is SOLO (its partner died; t12 sends it to its live
  controller) or RETURNING (recalled, t14) within `dock_radius` 72 is taken back with `dock()`: freed without dying, one cradle refilled.

### Hub idle (t14; plan §2.14)

Open Space, not `start_engaged`: an `AnchorIdle` round `patrol_anchor` (config group "Idle": `perceive_radius` 700, `lose_radius` 1600, `notice_time` 0.35;
`home_radius` = `idle_radius` 160) runs ahead of the transitions each tick (the Mine Layer's shape); it never interrupts LAUNCH or DISENGAGE.
- **IDLE:** `orbit` of the anchor at `idle_radius` at `idle_speed` 0.5 rad/s with its pair docked; it never launches.
- **NOTICING:** stop, face the player, blink the cradle light once; after `notice_time` -> APPROACH.
- **RETURNING:** past `lose_radius`: `arrive` at the anchor, then IDLE. `LaserTender.recalls_drones()` is true in all three idle phases, so a launched pair
  stands down (once its attack and BREAK end) and flies back to dock.
- **One rearm clock:** zeroed while the cradles are full or a pair lives; it runs in REARM and in the idle phases (where it refills the cradles at
  `rearm_seconds`), carrying REARM's time into the idle and back. APPROACH / HOLD with empty cradles goes to WAIT while a pair lives, else to REARM seeded
  with that clock, so a re-engaged empty tender is never stuck in HOLD.
- **The radius inequality** (asserted from config): `preferred_range + launch_speed · launch_max_seconds` = 650 + 728 = 1378 ≤ `lose_radius` 1600.

### `launch_pair(points: PackedVector2Array) -> TwinLaserPair` (the Ph10 / Ph11 seam)

Instantiates two drones from `drone_scene` at `CradleL` / `CradleR`, seeds each brain from the tender brain's rng, adds a mutual collision exception
with the tender (they start inside its body and dock back into it), adds both as siblings in the tender's parent (A first, so A leads on real physics),
binds them with `TwinLaserPair.bind(a, b, self)` (the tender joins the owner group, so its own pair's beam never hurts it), puts the rig in LAUNCHED
toward `points[0]` (A) / `points[1]` (B), empties the cradles and announces both with `EventBus.enemy_spawned_orphan`. **The caller orders the points.**
The drones are added **synchronously** (a logged deviation from §2.13's "deferred"): call it on the physics step or from idle code, never from a physics
callback, where a caller must `call_deferred` it. Null with fewer than two points, no parent or no drone scene.

### Attack B points (`attack_b_points()`, pure statics `open_space_points()` / `assault_points()` / `order_for_cradles()`)

`L`, `standoff` and `slot_tolerance` are the launched drone's own (a probe of `drone_scene`, so a swapped drone is planned with its numbers).
- **Open Space.** `t = min(lead_time_max 1.5, |P - tender| / launch_speed 520)`. Moving (>= 20 px/s): centre `P + v * t`, axis across the heading.
  Standing: centre `P + facing * standing_lead` 120, axis across the tender's bearing. `Q± = centre ± u * L/2`.
- **Assault** (inside the corridor's `inner_rect()` inset by `slot_tolerance`). `|v.x| >= strafe_speed_min` 60: a vertical wall at
  `x = P.x + sign(v.x) * assault_wall_lead` 180, centred on `P.y`; otherwise a horizontal wall `standoff` 260 above the player. Both clamped.
- **The V never crosses:** the left cradle takes the point that gives the shorter total leg length. The V's opening angle is geometry: a wall broadside to
  the tender opens 35°–90°, an end-on one (a player crossing the tender's bearing) only ≈ 10°–20° (logged; the rows assert "diverging, never crossing" there).

### The launched wall (in the rig, `twin_laser_pair.gd`)

- **LAUNCHED** (`TwinLaserPair.Phase.LAUNCHED`, appended): each drone boosts straight from its cradle to its point at `launch_speed` for
  `min(|Q - start| / launch_speed, launch_max_seconds 1.4)`; the last, partial step lands it on the point and the next tick stops it dead (a boost keeps
  its speed); the rig leaves LAUNCHED `LAUNCH_SETTLE_TICKS` 2 ticks after the longer boost. A capped leg ends `launch_speed * launch_max_seconds` = 728 px
  out and `arrive`s the rest.
- **Fixed frame:** `centre = mid(Q-, Q+)`, `u` from A's point to B's, `n` signed toward the line from the player. FORM keeps it (no player feed-forward);
  at the latch `n` is re-signed toward the latched player and the advance is `min((centre - P) · n, standoff) + overshoot` (Assault: also capped by the
  corridor's room). Then TELEGRAPH (latched) -> ADVANCE as one `|---|` wall, keeping its length (R8.24), then ordinary Attack A cycles until killed.
- **Consequence of §2.13's prediction horizon (logged):** the horizon covers the flight, not FORM or the 0.8 s telegraph, so a player who holds a constant
  velocity is already past the wall when it lights and it chases from behind; a player who turns back or slows meets it.

---

## Assault

- The tender enters from the top and holds in the **upper band** of the visible corridor: the hold point is `(clamp(P.x), view.top + assault_hold_depth 140)`,
  kept `2R + 40` px above the player, `2R` inside `inner_rect()`. APPROACH -> HOLD on reaching the band (its y within `HOLD_REACH` 24 of the hold point's,
  inside the view), not the point: the point tracks a strafing player's x and the tender never catches one at 360 px/s.
- **One launch per life**, only from inside the view. After it, or once `engage_seconds` 10.0 runs out before LAUNCH starts, DISENGAGE:
  `release_constraint()`, `max_speed = exit_speed`, straight out toward the nearest edge of the projectile world rect, freed once strictly outside it.
- **Launch-time bound:** a budget that expires during the cradle telegraph lets that launch finish, so a pair is launched no later than
  `spawn + engage_seconds + launch_telegraph + _TICK_SLACK`. The tender's life is at most that plus its exit.
- **Measured exit (t14):** `tests/helpers/ph8_exit_keys.gd::tender_exit()` runs `SpecialistExitProbe.worst_disengage()` over `corridor_starts()` at
  `[exit_speed, 10]` (2166 runs): worst **3.82 s** (from (−80, 0) heading right at 380 px/s), under 10 s. DISENGAGE reads the player nowhere.
- A player hugging the top of the corridor can push the hold point above the view and so hold off the launch until the budget ends (the §2.13 "budget
  runs out before LAUNCH" case, accepted).
- The pair does its one attack and DISENGAGEs (t12's rule; every advance is at most `(standoff + overshoot) / advance_speed` = 1.92 s).

---

## On an Assault route (Phase 15 t16)

`laser_tender_route_actions.gd`: `launch_pair(route_a, route_b, beam_on 1.0, beam_off 4.0)` (defaults *judgement*). `route_a` / `route_b` name two
`RouteLaunchPath` children of the tender's spawn (points relative to the launch point). Drone A (`CradleL`) flies `route_a`, B (`CradleR`)
`route_b`, each from its cradle's world position at launch (`RouteFollower.origin_override`), through `LaserTender.launch_route_pair(followers,
seeds)` (the `launch_pair()` seam: the followers are added before the drones enter the tree, so both are route-driven before the bind; seeds
`WaveManager.member_seed(tender seed, 0 / 1)`, none for seed 0; the tender is the rig's controller, so the beam never hurts it; no LAUNCHED phase).
A flies a private copy of `route_a` with `beam_on` / `beam_off` cues at those seconds after launch (negative = no cue). Refused for a missing route,
the tender out of view or EMP'd, or empty cradles (one launch: nothing rearms on a route). Lint L8's tail is the longer launch route's total
(`cue_tail()`, without the drones' exit overrun). Gate `tests/integration/test_route_actions_twin.gd`.

**`laser_tender.gd` names neither `RouteFollower` nor `WaveManager`.** Either name closes a script cycle with the route
actions that leaks at exit. The actions build the followers and hand them over.

## Spawning

- `b.laser_tender().at(x, y)` (`WaveBuilder.LASER_TENDER`), camera-relative like every ship spawn. See [`docs/enemy-roster.md`](../../../../docs/enemy-roster.md).
- **Never in an `ENEMIES_CLEARED` section** (its pair outlives being killed; layout lint L8 `clears_in_time` fails it). In the hub it is patrol draw 16 (`laser_tender_ring_radius` 2600, `laser_tender_anchor_bearing_deg` 112.5, anchor about (-995, 2402); `test_sector_hub_patrol.gd`). **Level 1:** one in Planet Approach's 2.0 s wave of `level_1_layout.tscn`, flying a drawn route with one `launch_pair` cue (`test_layout_lint.gd`).

---

## Counterplay (IDEAS §6.10)

- Read the cradle glow (0.6 s) and the V: the wall lands across your route, so change direction; it cannot re-aim once it shows its line.
- Go round an end before it arrives (a 360 px/s runner is never hit), or kill one drone (30 HP) to delete the wall.
- Lure a drone into a wreck or a well (t12's strain and collapse).
- Kill the tender: no more walls. It rearms for 7 s between pairs, and a lone survivor flies home to dock, which shows you it is out of drones.

## Design checklist (IDEAS §43)

**Combat verb:** Can you stop the launch, or slip through the wall?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A 76 × 92 shield hull with two drones docked in round bays (`laser_tender.png`, class 80–120 px, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | `preferred_range` 650 (Open Space); `assault_hold_depth` 140 below the top of the view (Assault). |
| 3 | Movement signature? | A slow, broad arc at range (`arc_rate` 0.12, `max_speed` 200); it never closes in. |
| 4 | How does it attack? | It launches both drones as a wall across the player's path (`test_the_wall_advances_at_a_standing_player_and_hits_it`); 15 contact damage, no gun. |
| 5 | Player approaches from behind? | No difference: launch points come from the player's position and velocity, and it faces the player while holding (`attack_b_points()`). |
| 6 | Player boosts away? | The prediction leads by at most `lead_time_max` 1.5 s; a player who keeps going is chased from behind. It gives up past `lose_radius` 1600. |
| 7 | Fights off-screen? | Open Space: yes, the points are world-space. Assault: it launches only from inside the view (`test_assault_tender_from_above_reaches_its_band_and_launches_against_a_strafing_player`). |
| 8 | Retreat or reposition? | WAIT and REARM (`rearm_seconds` 7) on its arc; in Assault it leaves after one launch (`test_assault_one_launch_per_life_then_disengage`). |
| 9 | Distinct telegraph? | A yellow cradle light for `launch_telegraph` 0.6 s, then the visible V, then the wall's 0.8 s line (`test_the_cradle_telegraph_shows_for_launch_telegraph_before_the_drones_leave_on_a_v_that_never_crosses`). |
| 10 | Does killing it change the encounter? | Yes: no more walls. A pair already out keeps attacking (`launch_pair()`). |
| 11 | Works in Open Space without camera coordinates? | Yes: `test_open_space_points_lie_on_the_predicted_path_across_the_heading`. |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: a hold band and clamped walls (`test_assault_vertical_wall_for_a_strafing_player_horizontal_for_a_still_one`); on a route a `launch_pair` cue (`test_route_actions_twin.gd`). |
| 13 | Does its sprite communicate its state? | Each docked drone is shown or hidden per cradle and the light warns; the hull itself never changes (`DockedDrone`, `StateLight`). It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | None: `max_health` 160. |
| 15 | Works alone? | Only while it has drones: empty, it waits and rearms (`test_no_launch_while_a_pair_lives_and_rearm_after_both_drones_die`). |
| 16 | Better combined with? | Ships that punish a player forced to change direction; its own pair never hurts it (`test_the_tender_is_never_hit_by_its_pairs_beam`). |
| 17 | Deterministic tests? | `test_laser_tender.gd`, `test_route_actions_twin.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** it has no threat of its own once its cradles are empty (accepted: the rearm window is the reward); a player holding a constant velocity outruns the wall (accepted: turning back or slowing is what it punishes).

## Gates

`tests/integration/test_laser_tender.gd` (INTENT, both harnesses): structure, config, the enum pins; the cradle telegraph and the V (never crossing, straight
legs, on the point a tick after the boost, capped legs, `L` at the latch) over five geometries; the Open Space points (on the predicted path, across the
heading, the standing rule, the prediction horizon); Attack B keeps its length on every TELEGRAPH / ADVANCE tick (R8.24) with a latched frame, the sign rule and
the advance length; the wall hits a standing stub and misses one that runs round an end; the tender is never hit by its own pair's beam (a victim beside
it is); one live pair and rearm timing; a lone survivor docks (at once, and after a rearm); the Assault vertical / horizontal walls inside `inner_rect()`,
the band approach from above against a 360 px/s strafer, one launch per life then DISENGAGE, the cradle-telegraph deferral and its before-LAUNCH boundary;
the launch on real physics at 8× (collision exceptions, straight legs); the `WaveBuilder` row. Also: the rosters of `test_enemy_hurtbox_geometry.gd`,
`test_contact_hitbox_geometry.gd`, `test_enemy_contact_damage.gd`, `test_wreck.gd`; `test_base_enemy.gd` (roster 20, authored COLLISION, the tow table: LAUNCH);
`test_enemy_dual_mode.gd` (`test_laser_tender_launches_a_pair_in_both_modes`, the hazard-profile row); the no-motion source sweep
in `test_twin_laser_drones.gd` covers `laser_tender.gd` and `laser_tender_brain.gd`.
t14 (same file): the Idle config and the radius inequality (with a failing boundary), idle vs Assault vs `start_engaged` with the docked pair, a 30 s orbit
within `idle_radius + 8` without a launch, notice at 699 / not at 701, home beyond 1600 (not at 1599), a launched pair recalled and docked, the rearm clock
across idle and re-engagement, a recalled pair whose tender dies re-engaging; and the measured exits (printed and < 10 s; `ph8_exit_keys.gd` measures once per
process, with a source sweep that no other test builds a Ph8 probe call; the player-stub trick leaves the exit unchanged; the drone's reversal term bounds a
framed exit).

**The exit probes.** Build an exit-probe call for the tender or its drones only through `tests/helpers/ph8_exit_keys.gd` (`drone_exit()`,
`tender_exit()`); a source sweep in `test_laser_tender.gd` fails a hand-built one. Its `prepare` hook is the static
`prepare_probe`, never a lambda: the memo keys on the `Callable`, and two identical lambdas are not equal.

## Files

```
laser_tender/
├── ENEMY.md                    ← this file
├── laser_tender.tscn / .gd     LaserTender (BaseEnemy shell, launch_pair / dock / rearm_cradles)
├── laser_tender_brain.gd       LaserTenderBrain
└── laser_tender_config.gd / .tres   LaserTenderConfig (flat)
```

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Assault: route actions (Phase 15)

In an Assault level this ship flies an authored route with its brain suspended (`RouteFollower`); it acts only through cues. Actions: **launch_pair**. `LaserTenderRouteActions`; launches the pair onto two `RouteLaunchPath`s.
Actions draw no RNG, aim when they fire and release rounds only with the hull inside the shake-free `EnemyWorld.view_rect()`. Parameters and durations come from `describe()`; see [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md) -> *Cues and route actions*. Open Space is unchanged (the brain).

## Difficulty (Phase 16 t6)

`LaserTenderConfig`'s maps, applied to the private copy (route tenders stay Normal). Judgement numbers, not play-tested.

| Field | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| `launch_telegraph` (s) | 0.78 | 0.6 | 0.51 | 0.48 |
| `rearm_seconds` (s) | 9.1 | 7.0 | 5.6 | 5.25 |
| `lead_time_max` (s) | 0.9 | 1.5 | 1.8 | 1.8 |
| `notice_time` (s) | 0.49 | 0.35 | 0.28 | 0.245 |

The launched drones take the level themselves (their own maps). Gate `test_difficulty_specialists_b.gd`.
