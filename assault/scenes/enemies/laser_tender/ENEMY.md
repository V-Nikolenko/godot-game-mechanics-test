# Laser Tender — the controller ship that launches a moving laser wall

**Status:** Implemented

A slow carrier with two Twin-Laser Drones docked in visible bays: it holds at range, its bays glow for a moment, and it launches both drones in a V toward two points either side of where the player is going. Change direction when the bays glow, go round an end of the wall, or kill the tender, because it is the supply of walls.

**Concepts:** [the Twin-Laser Drone](../twin_laser_drone/ENEMY.md) · [beams](../../projectiles/enemy_beams/BEAMS.md) · [encounters](../../../../docs/game/systems/encounters.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [squads](../../../../docs/game/systems/squads.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [hazards](../../../../docs/game/systems/hazards.md) · [projectiles](../../../../docs/game/systems/projectiles.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The tender is not a gun but a trap-setter: it cuts off the escape route instead of shooting. It keeps its distance and, when it has a full pair and can see the player, launches the pair. It never closes in.

- **Approach and hold.** In the hub it flies to its preferred range from the player, facing it, and then moves on a broad slow arc. In a mission it comes in from the top and holds in the upper band of the view, above the player.
- **Launch.** A launch needs both bays full, no live pair of its own and a clear line of sight. The bay light glows for a moment, then both drones leave on a V toward two points, one either side of where the player is expected to be. The tender cannot be towed while the light shows.
- **The wall.** The two drones land on their points and become one wall across the route, which warns and advances through it; the wall itself, its place, its warning and its advance are told on the [Twin-Laser Drone](../twin_laser_drone/ENEMY.md#the-wall-launched-by-a-tender). The V never crosses: the left bay takes the point that makes the shorter flight. How wide it opens depends on the geometry: a wall broadside to the tender opens wide, a wall end-on to it only narrowly.
- **One pair at a time.** While the pair is intact it waits; when it has lost both drones it rearms with empty bays for a while, then refills them and holds again. A lone drone that survives flies home and docks, and the bay it left refills.
- **Where the points are.** In the hub the points lie across the player's heading, ahead of where the player will be when the drones arrive; for a standing player, ahead of where it faces, across the tender's bearing. In a mission a strafing player gets a vertical wall ahead of it along its run; a still one gets a horizontal wall above it. Every point is kept inside the corridor.
- **Prediction horizon.** The prediction covers the drones' flight, not their forming or the wall's warning, so a player who holds one constant velocity is already past the wall when it lights and the wall chases from behind; a player who turns back or slows meets it.
- **Hub idle.** Before it notices you the tender circles its post with its pair docked and never launches. It notices you with a blink of its bay light and then approaches. When you go far enough away it flies back to its post, and a launched pair stands down once its attack ends and flies home to dock. Rearming goes on while it idles, so a tender that lost its drones is not stuck. The shared rules are on [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md#open-space).
- **EMP.** An EMP drops a launch in progress; afterwards a launch needs the full warning again, and an Assault tender whose last act that launch was leaves instead ([jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md)). A pair already launched has its own EMP answer ([the drone](../twin_laser_drone/ENEMY.md#assault-and-open-space)).
- **In a group.** In the hub the tender belongs to an encounter and follows its rules for leashes, searching and going home ([encounters](../../../../docs/game/systems/encounters.md)). The drones it launches belong to its group and keep following the pair's own rules.

### Telegraphs

Two warnings, one after the other. First the bay light between the two bays glows yellow while the launch is prepared, and the drones are seen to leave on their V; then the wall shows its own warning line, with both drones' lenses yellow ([attack warnings](../../../../docs/game/systems/attack_warnings.md#colours), [beams](../../projectiles/enemy_beams/BEAMS.md)). A docked drone is shown in each bay while the bay is full and hidden after launch, so an empty bay reads empty. The tender blinks its light once when it notices the player. The hull never changes colour, and its own beam never hurts it.

### Counterplay

- Read the bay glow and the V: the wall lands across your route, so change direction; it cannot re-aim once it shows its line.
- Go round an end before it arrives, or kill one drone to delete the wall.
- Lure a drone into a wreck or a gravity well: the line strains and collapses ([the drone](../twin_laser_drone/ENEMY.md#counterplay)).
- Kill the tender: no more walls. It rearms between pairs, and a lone survivor flies home to dock, which shows you it is out of drones.
- Hold a constant velocity and the wall lands behind you; turn back or slow down and it meets you.

### Assault and Open Space

- **Open Space:** the points are in the world, the tender keeps its range from the player and it launches whenever it has a full pair and sees the player; it can be anywhere in the hub.
- **Assault:** the tender holds in the upper band of the view and launches only from inside it, once. After the launch, or when its time runs out before it begins one, it leaves, taking the nearest edge. A time limit that runs out during the bay warning lets that launch finish first; the pair then makes its one attack and leaves. A player who hugs the top of the corridor can push the hold point above the view and so hold off the launch until the time is up. A mission's tender flies a drawn route and launches on a cue; it has no rearm there ([enemy routes](../../../../docs/game/systems/enemy_routes.md)).

### Difficulty

The level changes how long the bay warning lasts, how long the tender rearms, how far ahead it predicts a moving player and how fast it notices. The launched drones take the level themselves. A route tender plays as Normal. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

> Hull and wreck: the tender has no armour and no weak point; it leaves a medium wreck now and then ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)); enemies avoid hazards as set under Stats ([hazards](../../../../docs/game/systems/hazards.md#how-enemies-avoid-hazards)).

## Design checklist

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

**Known gaps:** it has no threat of its own once its cradles are empty (accepted: the rearm window is the reward); a player holding a constant velocity outruns the wall (accepted: turning back or slowing is what it punishes); the values are judgement, not play-tested.

## Variants

None. Its drones are the [Twin-Laser Drone](../twin_laser_drone/ENEMY.md).

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | 160 | `max_health` (`laser_tender_config.tres`; scene `Health`) |
| Contact damage | 15 (collision, always hurts). No gun: the damage is its pair's beam, whose values are on [the drone](../twin_laser_drone/ENEMY.md#stats) | `ContactHitBox.damage`, `ContactProfile` mode COLLISION (`laser_tender.tscn`) |
| Speed | 200 | `max_speed` |
| Acceleration | 400 | `acceleration` |
| Exit speed (DISENGAGE) | 380 | `exit_speed` |
| Body | one circle of radius 40 shared by the body (layer 1 / mask 1), the `HurtBox` (512 / 65) and the `ContactHitBox` (256 / 0) | `CircleShape2D_lt` (`laser_tender.tscn`) |
| Cradles | `CradleL` (−24, −15) and `CradleR` (24, −15), `Marker2D`s on the two round bays of the hull art, each with a `DockedDrone` (`Sprite2D`, `laser_tender_cradle_drone.png`, 28 px) shown while that cradle holds a drone and hidden after launch, so the bay reads empty (the bay is baked into the hull) | `CradleL`, `CradleR` (`laser_tender.tscn`) |
| Light | `StateLight` at (0, 10), scale 1.5, between the cradles: CHARGING through the cradle telegraph (LAUNCH), OFF otherwise | `StateLight` (`laser_tender.tscn`) |
| Sprite | `laser_tender.png` (96 px canvas, a nose-down shield hull with two round empty bays); the hit flash animates `Sprite2D:self_modulate`; a steel-blue edge light on the outline (`scripts/rim-sprite.sh`) so it reads against space | `Sprite2D` (`laser_tender.tscn`) |
| Hazard avoidance | 0.8, margin 24, resistance 0.3 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Wreck | chance 0.35, size 1 (medium, the Mine Layer's), no explosive wreck | `wreck_chance`, `wreck_size`, `explosive_wreck_chance` |
| Counts as an escape | yes, and towards wave clear | `counts_as_escape`, `counts_toward_wave_clear` |
| Threat cost | 4 (the patrol's own cost is on [encounters](../../../../docs/game/systems/encounters.md#threat-costs)) | `threat_cost` |
| Preferred range | 650, tolerance 80 | `preferred_range`, `range_tolerance` |
| Arc rate | 0.12 rad/s | `arc_rate` |
| Cradle telegraph | 0.6 s | `launch_telegraph` |
| Launch speed | 520, at most 1.4 s of flight | `launch_speed`, `launch_max_seconds` |
| Prediction | at most 1.5 s ahead; a standing player 120 ahead of its facing | `lead_time_max`, `standing_lead` |
| Rearm | 7.0 s | `rearm_seconds` |
| Assault wall lead | 180 ahead of a strafing player; a strafe counts from 60 px/s | `assault_wall_lead`, `strafe_speed_min` |
| Assault hold depth | 140 below the top of the view | `assault_hold_depth` |
| Dock radius | 72 | `dock_radius` |
| Time limit (Assault) | 10.0 s, one launch per life | `engage_seconds` |
| Notice range | 700 | `perceive_radius` |
| Lose range | 1600 | `lose_radius` |
| Notice time | 0.35 s | `notice_time` |
| Idle ring | radius 160, 0.5 rad/s | `idle_radius`, `idle_speed` |

Every value is a judgement starting value, not play-tested.

By difficulty (`LaserTenderConfig.DIFFICULTY_LEVERS`, applied to the private copy; a route tender plays as Normal; the launched drones take the level themselves, through their own maps):

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Cradle telegraph (s) | 0.78 | 0.6 | 0.51 | 0.48 | `launch_telegraph` |
| Rearm (s) | 9.1 | 7.0 | 5.6 | 5.25 | `rearm_seconds` |
| Longest prediction (s) | 0.9 | 1.5 | 1.8 | 1.8 | `lead_time_max` |
| Notice time (s) | 0.49 | 0.35 | 0.28 | 0.245 | `notice_time` |

The factors are on [difficulty](../../../../docs/game/systems/difficulty.md).

## Implementation

### Scene

`laser_tender.tscn`: `LaserTender` (a `BaseEnemy` shell, `CharacterBody2D`; `launch_pair` / `dock` / `rearm_cradles`) with `Sprite2D`, `CollisionShape2D`, `HurtBox`, `Health`, `HitFlashAnimationPlayer`, `ContactHitBox`, `ContactProfile`, `EnemyMover`, `Brain` (`LaserTenderBrain`), `StateLight`, and the cradles `CradleL` / `CradleR` each with a `DockedDrone` child. Its config is `laser_tender_config.tres` (a flat `LaserTenderConfig`). The drones and the rig are on [the Twin-Laser Drone](../twin_laser_drone/ENEMY.md).

### Brain and phases

`LaserTenderBrain.Phase { APPROACH, HOLD, LAUNCH, WAIT, REARM, DISENGAGE, IDLE, NOTICING, RETURNING }` (append-only), `signal phase_changed(new_phase: int)`, `signal launched(pair: TwinLaserPair)`. Transitions cascade inside one tick (APPROACH -> HOLD -> LAUNCH; REARM -> HOLD -> LAUNCH).

- **APPROACH / HOLD.** Open Space: `arrive` at `preferred_range` 650 from the player, facing it; within `range_tolerance` 80 -> HOLD, a broad arc (`mover.orbit`, `arc_rate` 0.12 rad/s, direction from the brain's rng). Assault: see below.
- **LAUNCH** (needs both cradles full, no live pair of its own, line of sight on the physics step; sight is the shared rule of [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)): the cradle light CHARGING for `launch_telegraph` 0.6 s, then `launch_pair(attack_b_points())`. Refuses a tow (`accepts_tow()` false only here).
- **EMP:** `on_emp_started()` drops a LAUNCH in progress (the cradle light leaves CHARGING on the call): back to HOLD, or DISENGAGE when a spent Assault budget had made that launch its last act. The brain is not ticked for the window; afterwards a launch needs the full `launch_telegraph` again. A pair already launched is two drones with their own EMP answer.
- **WAIT** while its pair is intact; then **REARM** for `rearm_seconds` 7.0 with empty cradles; then `rearm_cradles()` and HOLD again. **At most one live pair.**
- **Docking** (Open Space, every phase but DISENGAGE): a drone it launched (any rig) whose brain is SOLO (its partner died; it flies to its live controller) or RETURNING (recalled) within `dock_radius` 72 is taken back with `dock()`: freed without dying, one cradle refilled.
- **Assault:** the tender enters from the top and holds in the **upper band** of the visible corridor: the hold point is `(clamp(P.x), view.top + assault_hold_depth 140)`, kept `2R + 40` px above the player, `2R` inside `inner_rect()`. APPROACH -> HOLD on reaching the band (its y within `HOLD_REACH` 24 of the hold point's, inside the view), not the point: the point tracks a strafing player's x and the tender never catches one at 360 px/s.
- **One launch per life**, only from inside the view. After it, or once `engage_seconds` 10.0 runs out before LAUNCH starts, DISENGAGE: `release_constraint()`, `max_speed = exit_speed`, straight out toward the nearest edge of the projectile world rect, freed once strictly outside it. DISENGAGE reads the player nowhere. A budget that expires during the cradle telegraph lets that launch finish, so a pair is launched no later than `spawn + engage_seconds + launch_telegraph + _TICK_SLACK`; the tender's life is at most that plus its exit. A player hugging the top of the corridor can push the hold point above the view and so hold off the launch until the budget ends (accepted). The pair does its one attack and DISENGAGEs; every advance is at most `(standoff + overshoot) / advance_speed` = 1.92 s.
- **Measured exit:** `tests/helpers/ph8_exit_keys.gd::tender_exit()` runs `SpecialistExitProbe.worst_disengage()` over `corridor_starts()` at `[exit_speed, 10]` (2166 runs): worst **3.82 s** (from (−80, 0) heading right at 380 px/s), under 10 s.

**Hub idle:** Open Space, not `start_engaged`: an `AnchorIdle` round `patrol_anchor` (config group "Idle": `perceive_radius` 700, `lose_radius` 1600, `notice_time` 0.35; `home_radius` = `idle_radius` 160) runs ahead of the transitions each tick (the Mine Layer's shape); it never interrupts LAUNCH or DISENGAGE.
- **IDLE:** `orbit` of the anchor at `idle_radius` at `idle_speed` 0.5 rad/s with its pair docked; it never launches.
- **NOTICING:** stop, face the player, blink the cradle light once; after `notice_time` -> APPROACH.
- **RETURNING:** past `lose_radius`: `arrive` at the anchor, then IDLE. `LaserTender.recalls_drones()` is true in all three idle phases, so a launched pair stands down (once its attack and BREAK end) and flies back to dock.
- **One rearm clock:** zeroed while the cradles are full or a pair lives; it runs in REARM and in the idle phases (where it refills the cradles at `rearm_seconds`), carrying REARM's time into the idle and back. APPROACH / HOLD with empty cradles goes to WAIT while a pair lives, else to REARM seeded with that clock, so a re-engaged empty tender is never stuck in HOLD.
- **The radius inequality** (asserted from config): `preferred_range + launch_speed · launch_max_seconds` = 650 + 728 = 1378 ≤ `lose_radius` 1600.

### Weapons

The tender has no gun. Its weapon is the pair it launches, and the wall they make is told on [the Twin-Laser Drone](../twin_laser_drone/ENEMY.md#brain-and-phases) (the rig's LAUNCHED phase and fixed frame) and [beams](../../projectiles/enemy_beams/BEAMS.md). The tender joins its pair's owner group, so its own pair's beam never hurts it ([projectiles](../../../../docs/game/systems/projectiles.md)).

**`launch_pair(points: PackedVector2Array) -> TwinLaserPair`** instantiates two drones from `drone_scene` at `CradleL` / `CradleR`, seeds each brain from the tender brain's rng, adds a mutual collision exception with the tender (they start inside its body and dock back into it), adds both as siblings in the tender's parent (A first, so A leads on real physics), binds them with `TwinLaserPair.bind(a, b, self)`, puts the rig in LAUNCHED toward `points[0]` (A) / `points[1]` (B), empties the cradles and announces both with `EventBus.enemy_spawned_orphan`. **The caller orders the points.** The drones are added **synchronously**: call it on the physics step or from idle code, never from a physics callback, where a caller must `call_deferred` it. Null with fewer than two points, no parent or no drone scene.

**Attack points** (`attack_b_points()`, pure statics `open_space_points()` / `assault_points()` / `order_for_cradles()`): `L`, `standoff` and `slot_tolerance` are the launched drone's own (a probe of `drone_scene`, so a swapped drone is planned with its numbers).
- **Open Space.** `t = min(lead_time_max 1.5, |P - tender| / launch_speed 520)`. Moving (>= 20 px/s): centre `P + v * t`, axis across the heading. Standing: centre `P + facing * standing_lead` 120, axis across the tender's bearing. `Q± = centre ± u * L/2`.
- **Assault** (inside the corridor's `inner_rect()` inset by `slot_tolerance`). `|v.x| >= strafe_speed_min` 60: a vertical wall at `x = P.x + sign(v.x) * assault_wall_lead` 180, centred on `P.y`; otherwise a horizontal wall `standoff` 260 above the player. Both clamped.
- **The V never crosses:** the left cradle takes the point that gives the shorter total leg length. The V's opening angle is geometry: a wall broadside to the tender opens 35°–90°, an end-on one (a player crossing the tender's bearing) only ≈ 10°–20° (the rows assert "diverging, never crossing" there).
- **Launched legs:** a capped leg ends `launch_speed * launch_max_seconds` = 728 px out and `arrive`s the rest.

### Route actions

`laser_tender_route_actions.gd` (it declares no class) accepts one action: `launch_pair(route_a, route_b, beam_on 1.0, beam_off 4.0)` (the defaults are judgement). The shared rule is on [enemy routes](../../../../docs/game/systems/enemy_routes.md). `route_a` / `route_b` name two `RouteLaunchPath` children of the tender's spawn (points relative to the launch point). Drone A (`CradleL`) flies `route_a`, B (`CradleR`) `route_b`, each from its cradle's world position at launch (`RouteFollower.origin_override`), through `LaserTender.launch_route_pair(followers, seeds)` (the `launch_pair()` seam: the followers are added before the drones enter the tree, so both are route-driven before the bind; seeds `WaveManager.member_seed(tender seed, 0 / 1)`, none for seed 0; the tender is the rig's controller, so the beam never hurts it; no LAUNCHED phase). A flies a private copy of `route_a` with `beam_on` / `beam_off` cues at those seconds after launch (negative = no cue). Refused for a missing route, the tender out of view or EMP'd, or empty cradles (one launch: nothing rearms on a route). Lint L8's tail is the longer launch route's total (`cue_tail()`, without the drones' exit overrun). Lint L15 `launch_outlives_ship` does not apply to the tender: its drones outlive it and are not checked ([assault levels](../../../../docs/architecture/modules/assault_levels.md)). Gate `tests/integration/test_route_actions_twin.gd`.

**`laser_tender.gd` names neither `RouteFollower` nor `WaveManager`.** Either name closes a script cycle with the route actions that leaks at exit. The actions build the followers and hand them over.

### Encounter use

In the Open Space hub the tender is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`; the leash, search, track grace and regroup that follow from an `EncounterTether` are the shared rules of [encounters](../../../../docs/game/systems/encounters.md), and the hub map is on [open space](../../../../docs/architecture/modules/open_space.md#patrols). With `tether == null` (Assault, any test that builds the brain alone) it behaves as it does without a tether. The tender sends no squad messages ([squads](../../../../docs/game/systems/squads.md)). The drones it launches are adopted by the director into the tender's group through orphan capture. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`.

### Spawning

- `b.laser_tender().at(x, y)` (`WaveBuilder.LASER_TENDER`), camera-relative like every ship spawn. See [the enemy roster](../../../../docs/enemy-roster.md).
- **Never in an `ENEMIES_CLEARED` section** (its pair outlives being killed; layout lint L8 `clears_in_time` fails it).
- **Hub:** patrol draw 16 (`laser_tender_ring_radius` 2600, `laser_tender_anchor_bearing_deg` 112.5, anchor about (−995, 2402); `test_sector_hub_patrol.gd`; the hub map is on [open space](../../../../docs/architecture/modules/open_space.md#patrols)).
- **Level 1:** one in Planet Approach's 2.0 s wave of `level_1_layout.tscn`, flying a drawn route with one `launch_pair` cue and two symmetric `RouteLaunchPath`s `LaunchA` / `LaunchB`, added by hand (`test_layout_lint.gd`; [assault levels](../../../../docs/architecture/modules/assault_levels.md)).

### Tests

`tests/integration/test_laser_tender.gd` (both harnesses): structure, config, the enum pins; the cradle telegraph and the V (never crossing, straight legs, on the point a tick after the boost, capped legs, `L` at the latch) over five geometries; the Open Space points (on the predicted path, across the heading, the standing rule, the prediction horizon); Attack B keeps its length on every TELEGRAPH / ADVANCE tick with a latched frame, the sign rule and the advance length; the wall hits a standing stub and misses one that runs round an end; the tender is never hit by its own pair's beam (a victim beside it is); one live pair and rearm timing; a lone survivor docks (at once, and after a rearm); the Assault vertical / horizontal walls inside `inner_rect()`, the band approach from above against a 360 px/s strafer, one launch per life then DISENGAGE, the cradle-telegraph deferral and its before-LAUNCH boundary; the launch on real physics at 8× (collision exceptions, straight legs); the `WaveBuilder` row. Also: the rosters of `test_enemy_hurtbox_geometry.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_contact_damage.gd`, `test_wreck.gd`; `test_base_enemy.gd` (roster 20, authored COLLISION, the tow table: LAUNCH); `test_enemy_dual_mode.gd` (`test_laser_tender_launches_a_pair_in_both_modes`, the hazard-profile row); `test_difficulty_specialists_b.gd` (the difficulty maps); the no-motion source sweep in `test_twin_laser_drones.gd` covers `laser_tender.gd` and `laser_tender_brain.gd`.

Hub idle (same file): the Idle config and the radius inequality (with a failing boundary), idle vs Assault vs `start_engaged` with the docked pair, a 30 s orbit within `idle_radius + 8` without a launch, notice at 699 / not at 701, home beyond 1600 (not at 1599), a launched pair recalled and docked, the rearm clock across idle and re-engagement, a recalled pair whose tender dies re-engaging; and the measured exits (printed and < 10 s; `ph8_exit_keys.gd` measures once per process, with a source sweep that no other test builds a Ph8 probe call; the player-stub trick leaves the exit unchanged; the drone's reversal term bounds a framed exit).

**The exit probes.** Build an exit-probe call for the tender or its drones only through `tests/helpers/ph8_exit_keys.gd` (`drone_exit()`, `tender_exit()`); a source sweep in `test_laser_tender.gd` fails a hand-built one. Its `prepare` hook is the static `prepare_probe`, never a lambda: the memo keys on the `Callable`, and two identical lambdas are not equal.

### Files

```text
laser_tender/
├── ENEMY.md                          this file
├── laser_tender.tscn / .gd           LaserTender (BaseEnemy shell, launch_pair / dock / rearm_cradles)
├── laser_tender_brain.gd             LaserTenderBrain
├── laser_tender_route_actions.gd     the route action launch_pair
└── laser_tender_config.gd / .tres    LaserTenderConfig (flat)
```
