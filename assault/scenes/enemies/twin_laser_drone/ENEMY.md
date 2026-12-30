# Twin-Laser Drone — the two ends of a moving laser

**Status:** Implemented

Two small drones act as one large weapon: they fly to opposite sides of the player, hold a laser of fixed length between them, show it as a warning line, then fly the whole line through where the player was and past it. Go round one end of the line, or shoot one drone down: the line is only as strong as its weaker end.

**Concepts:** [beams](../../projectiles/enemy_beams/BEAMS.md) · [the Laser Tender](../laser_tender/ENEMY.md) · [encounters](../../../../docs/game/systems/encounters.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [hazards](../../../../docs/game/systems/hazards.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [projectiles](../../../../docs/game/systems/projectiles.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The pair works in cycles. Both drones first take up their places on either side of the player, a fixed distance apart and across the player's bearing, with the line between them at a distance in front. When both are in place the line is shown, then both fly it forward through where the player was and a little past it. After that they break apart and, in the hub, wait a while before the next cycle.

- **Forming.** The line is built from the player's bearing, taken afresh at the start of every cycle and then turned only at a limited rate. Each drone flies to its place, adding the player's own motion so that a moving player does not slip out of the frame, and faces its partner. If they cannot get both in place in time, they break off and retry later.
- **The shown line is the line that comes.** Once the line is shown, its place is fixed to where the player stood. A player who moves while it is shown does not move the line; the advance crosses the old place. The drones cannot be towed while it is shown or advancing.
- **The advance.** Both drones fly the line forward together at one speed, so it keeps its length and sweeps across the fixed place. It becomes lethal a moment after it lights.
- **Strain and collapse.** If the two drones drift out of the line's length, for example because one is pulled by a gravity well or stopped by a wreck, the line strains: it flickers and cannot hurt. If it stays strained for a moment it collapses, and the survivors break off and form again.
- **Losing one drone.** When either drone dies, the pair is broken at once and the line goes out in the same moment. The survivor is lone: it can never light the line again. In the hub it goes to its controller if one is alive, otherwise it circles its post; a Laser Tender takes it back in. In Assault it leaves.
- **Hub idle.** Before it notices you a standalone pair circles its post on opposite sides, with the line off. When the player comes near, both drones stop, face the player and blink once, then begin to form. When the player goes far enough away, the pair stands down and returns to its ring, but never in the middle of an attack: a shown or advancing line finishes first. A pair launched by a Laser Tender has no post of its own; it follows the tender, flies back to it when the tender idles, and is taken in. If the tender dies, it fights on alone.
- **A pair's own rules.** The pair keeps its own rules in every group it belongs to; see [encounters](../../../../docs/game/systems/encounters.md#ships-that-keep-their-own-rules).

### The wall launched by a tender

A [Laser Tender](../laser_tender/ENEMY.md) launches the pair instead of the pair forming itself. Each drone flies straight from the tender's bays to a point the tender chose on either side of the player's expected route, and stops dead on it. The line between those two points is the wall: its place is chosen by the tender, not rebuilt from the player's bearing. When the wall is lit, the pair latches the player's place and advances as in an ordinary cycle, with the direction turned to face the player and the length of the advance capped by the room it has. After that first attack the pair runs ordinary cycles until it is killed.

### Telegraphs

The line is shown as a warning line on its exact path, and both drones' lenses glow yellow while it warns and red while it is lethal; see [attack warnings](../../../../docs/game/systems/attack_warnings.md#colours) and [beams](../../projectiles/enemy_beams/BEAMS.md) for the beam's own warning and who it can hurt. A drone blinks its lens once when it notices the player. The hull never changes colour.

### Counterplay

- **Move round an end.** The wall is slower than the player, and the player can reach an end before it arrives.
- **Destroy one drone.** A drone is fragile; the line goes out in the same moment.
- **Bait into terrain or a gravity well.** A well's drift applies while the drones advance and a wreck stops a drone's body; either strains the line and collapses it ([hazards](../../../../docs/game/systems/hazards.md), [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)).
- **Use the beam on the formation.** The beam hurts every enemy on its line except its own pair and its tender.

### Assault and Open Space

- **Open Space:** the frame is built in the world from the player's bearing, without the camera; the pair repeats its cycle for as long as the player is near.
- **Assault:** the frame is planned inside the corridor, so that the whole line, and both drones, stay inside the view: a horizontal line above the player advancing downward, or, when there is no room above, a vertical line beside the player advancing across. If neither fits, the pair breaks and retries. The pair makes one attack in its life, and then both drones leave; a time limit that runs out in the middle of an attack lets that attack finish first. A mission's pair flies two drawn routes and lights its line on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)).
- **EMP:** an EMP on either drone releases it from the pair and the line goes out. After the window the drone carries on alone: in Assault it leaves, in the hub it is lone ([jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md)).

### Difficulty

The level changes how long the pair waits between attacks in the hub and how fast it notices the player. The beam's warning and values are the same at every level, and a mission's pair plays as Normal. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

> Hull and wreck: the drone has no armour and no weak point and leaves no wreck; enemies avoid hazards as set under Stats ([hazards](../../../../docs/game/systems/hazards.md#how-enemies-avoid-hazards)); the drones are the well-bait.

## Design checklist

**Combat verb:** Which end of the beam can you reach?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | Two identical 22 × 22 magenta drones (`twin_laser_drone.png`, class 22–36 px, `test_sprite_readability.gd`) joined by the beam. |
| 2 | Preferred combat distance? | The line forms `standoff` 260 px from the player. |
| 3 | Movement signature? | Paired and mirrored: both slide into slots `rig_length` 420 apart, then advance together at `advance_speed` 240 (`test_attack_a_keeps_its_length_on_every_telegraph_and_advance_tick`). |
| 4 | How does it attack? | A held twin beam swept through the player's latched position (`test_a_stub_moving_during_telegraph_does_not_move_the_line_and_the_advance_crosses_the_latched_point`). |
| 5 | Player approaches from behind? | No rear: FORM rebuilds the line from the player's bearing (`test_twin_laser_drones.gd`). |
| 6 | Player boosts away? | FORM follows until `form_timeout` 3 s, then BREAK and retry; a latched line never re-aims. Open Space drops the player past `lose_radius` 1500. |
| 7 | Fights off-screen? | Open Space: yes, the frame is world-space. Assault: frames are planned inside the corridor (`test_assault_rig_stays_inside_inner_rect_with_the_player_by_a_side_edge`). |
| 8 | Retreat or reposition? | BREAK and a `attack_period_min`–`max` 4–6 s wait (Open Space); one attack, then DISENGAGE (Assault, `test_one_advance_per_assault_life_then_disengage_but_open_space_repeats`). |
| 9 | Distinct telegraph? | The beam's 0.8 s warning line on the exact path with both lenses yellow, red when lethal (`telegraph_seconds`). |
| 10 | Does killing it change the encounter? | Yes: killing either drone ends the beam (`test_killing_drone_a_mid_advance_ends_the_beam_at_once_and_frees_it_with_a`). |
| 11 | Works in Open Space without camera coordinates? | Yes: `test_the_idle_rig_orbits_its_anchor_within_idle_radius_for_30_s_with_the_beam_off`. |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the corridor-planned brain (`test_twin_laser_drones.gd`); on a route `beam_on` / `beam_off` cues (`twin_laser_drone_route_actions.gd`, `test_route_actions_twin.gd`). |
| 13 | Does its sprite communicate its state? | The `StateLight` on the dark lens: yellow, red, off. The hull never changes. |
| 14 | Armour, shields, weak points? | None: `max_health` 30; fragility is the counterplay. |
| 15 | Works alone? | No, by design: a lone drone is SOLO and cannot attack (`test_a_lone_drone_in_open_space_circles_its_anchor`). |
| 16 | Better combined with? | The Laser Tender launches pairs (`test_laser_tender.gd`); the beam also hurts other enemies on its line (`test_the_beam_hurts_an_enemy_on_its_line_but_never_its_drones_or_controller`). |
| 17 | Deterministic tests? | `test_twin_laser_drones.gd`, `test_route_actions_twin.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** all magenta, with no red faction accent (accepted: it matches its beam); a lone survivor is harmless and lone drones never re-pair (accepted); the hull never looks damaged (accepted: under 40 HP it dies in one or two hits, so it does not smoke); the values are judgement, not play-tested.

## Variants

None.

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | 30: one Standard or Sniper shot, two Spread pellets, three Gatling rounds | `max_health` (`twin_laser_drone_config.tres`; scene `Health`) |
| Contact damage | 8 (collision, always hurts) | `ContactHitBox.damage`, `ContactProfile` mode COLLISION (`twin_laser_drone.tscn`) |
| Beam damage | 12 per hit, re-hit 0.55 s (the beam's own, not the drone's) | `damage`, `rehit_interval` (`twin_beam.tscn`) |
| Beam warning and fade | 0.8 s warning, 0.1 s grace before lethal, 0.15 s fade | `telegraph_seconds`, `ignite_grace`, `fade_seconds` (`twin_beam.tscn`) |
| Speed | 300 | `max_speed` |
| Acceleration | 900 | `acceleration` |
| Advance speed | 240 (a boost) | `advance_speed` |
| Break speed | 260 | `break_speed` |
| Exit speed (DISENGAGE) | 420 | `exit_speed` |
| Body | one circle of radius 13 shared by the body (layer 1 / mask 1, so it stops on a wreck), the `HurtBox` (512 / 65) and the `ContactHitBox` (256 / 0) | `CircleShape2D_tld` (`twin_laser_drone.tscn`) |
| Lens | `StateLight` at (0, 10), on the baked lens of the nose-down hull: CHARGING while the beam warns, ARMED while it burns, OFF otherwise | `StateLight` (`twin_laser_drone.tscn`) |
| Sprite | `twin_laser_drone.png` (32 px canvas, 22 px hull, nose-down, a dark baked lens at (0, 10)); the `StateLight` lights the lens red while the beam is up; the hit flash animates `Sprite2D:self_modulate`; state never recolours the hull | `Sprite2D` (`twin_laser_drone.tscn`) |
| Hazard avoidance | 0.6, margin 16, resistance 0.1 (the drones are the well-bait) | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Wreck | none | `wreck_chance` 0 |
| Counts as an escape | yes, and towards wave clear | `counts_as_escape`, `counts_toward_wave_clear` |
| Threat cost | 3 (the pair's own cost is on [encounters](../../../../docs/game/systems/encounters.md#threat-costs)) | `threat_cost` |
| Line length | 420 | `rig_length` |
| Length tolerance | 16 | `length_tolerance` |
| Strain before collapse | 0.15 s | `strain_seconds` |
| Standoff | 260 | `standoff` |
| Overshoot | 200 | `overshoot` |
| Slot tolerance | 24 | `slot_tolerance` |
| Form timeout | 3.0 s | `form_timeout` |
| Break time | 1.2 s | `break_seconds` |
| Time between attacks (Open Space) | 4.0 to 6.0 s | `attack_period_min`, `attack_period_max` |
| Time limit (Assault) | 8.0 s, one attack per life | `engage_seconds` |
| Notice range | 650 | `perceive_radius` |
| Lose range | 1500 | `lose_radius` |
| Notice time | 0.35 s | `notice_time` |
| Idle ring | radius 140, 0.5 rad/s | `idle_radius`, `idle_speed` |

The Twin-Laser Drone's frame turns at most 90° per second (`TwinLaserPair.FRAME_TURN_RATE`). Every value is a judgement starting value, not play-tested.

By difficulty (`TwinLaserDroneConfig.DIFFICULTY_LEVERS`, applied to the private copy; a route pair plays as Normal; the pair is tuned by drone A's copy):

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Time between attacks (s) | 5.2–7.8 | 4.0–6.0 | 3.2–4.8 | 3.0–4.5 | `attack_period_min`, `attack_period_max` |
| Notice time (s) | 0.49 | 0.35 | 0.28 | 0.245 | `notice_time` |

The beam's warning and numbers (`twin_beam.tscn`) are the same at every level. The factors are on [difficulty](../../../../docs/game/systems/difficulty.md).

## Implementation

### Scene

`twin_laser_drone.tscn`: `TwinLaserDrone` (a `BaseEnemy` shell, `CharacterBody2D`) with `Sprite2D`, `CollisionShape2D`, `HurtBox`, `Health`, `HitFlashAnimationPlayer`, `ContactHitBox`, `ContactProfile`, `EnemyMover`, `Brain` (`TwinLaserDroneBrain`) and `StateLight`. Its config is `twin_laser_drone_config.tres` (a flat `TwinLaserDroneConfig`). The beam is `twin_beam.tscn` ([beams](../../projectiles/enemy_beams/BEAMS.md)); it is a child of drone A, created by the rig.

### The rig

`TwinLaserPair` is a `RefCounted` board both brains hold (the `SquadController` precedent). `TwinLaserPair.bind(a, b, controller = null)`:
- puts both drones (and the controller, if any) in `owner_group` = `&"twin_pair_<rig instance id>"`, so the beam never hurts its own pair or its tender ([beams](../../projectiles/enemy_beams/BEAMS.md#the-owner-contract), [projectiles](../../../../docs/game/systems/projectiles.md));
- instantiates `twin_beam.tscn` as `TwinBeam`, a **child of drone A**, `setup(A, owner_group)`: one owner at every instant, so A's death frees it with A;
- sets each brain's `pair` (duck-typed through the `Brain` child: the rig never names the drone or brain classes) and connects each drone's `died` and `tree_exiting`.

**Frame:** `centre`, `axis` u (unit, A → B), `normal` n (unit, from the player toward the line; the line advances along −n). `slot_of(A) = centre − u·L/2`, `slot_of(B) = centre + u·L/2`. `separation_error() = | |A − B| − L |`.

**One clock:** `tick(delta, caller)` is a no-op unless `caller == leader()` (A while it lives, else B), so **phase transitions happen only in the leader's tick**; each brain mirrors the rig phase and applies its own motion. `TwinLaserPair.Phase { FORM, TELEGRAPH, ADVANCE, BREAK, COLLAPSED, WAIT, LAUNCHED, IDLE }` (append-only; WAIT lets both drones re-FORM on the same tick). `tick_beam(delta, caller)` (drone A only, every phase) feeds the beam its endpoints and strain and ticks it, so a cancelled beam always fades out.

### Brain and phases

`TwinLaserDroneBrain.Phase { FORM, TELEGRAPH, ADVANCE, BREAK, WAIT, SOLO, DISENGAGE, LAUNCHED, IDLE, NOTICING, RETURNING }` (append-only). The brain mirrors the rig phase.

- **FORM** — Open Space: n = (mid(A, B) − P).normalized(), taken outright on the first frame of every FORM (after an advance the drones are past the player) and then turned at most 90°/s (`FRAME_TURN_RATE`); `centre = P + n·standoff`; u = ±n.orthogonal(), signed so A takes the nearer slot (kept unless the drones are clearly crossed, by more than `slot_tolerance`). Each drone `arrive`s at its slot at `max_speed` plus the player's velocity as feed-forward (`add_nudge`), facing its partner. Both within `slot_tolerance` of their slots and `separation_error() ≤ length_tolerance` → TELEGRAPH; after `form_timeout` → BREAK (retry later).
- **TELEGRAPH** (refuses a tow) — the frame is **latched** (the shown line is the line that advances, `latched_player` = P); the drones hold their slots; the beam telegraphs for its `telegraph_seconds` 0.8 (yellow line on the exact path, lenses CHARGING). The rig moves on when the beam itself goes ACTIVE (one clock).
- **ADVANCE** (committed, refuses a tow) — both drones `mover.boost(−n, advance_speed, delta)` every tick (renewed per step, so a phase change stops it the next step; boost skips avoidance but keeps hazard drift and the corridor) for `advance_distance / advance_speed` = (260 + 200) / 240 = 1.92 s; the beam is lethal from its `ignite_grace` 0.1 s on and sweeps through the latched point.
- **BREAK** — beam `cancel()`; the drones separate along ±u at `break_speed` for `break_seconds`; then **WAIT** (Open Space) for a fresh period drawn from the leader's `rng` in `attack_period_min..max`, holding where BREAK left it, then FORM again. In Assault BREAK is only reached before the life's one attack (a FORM timeout or no corridor fit) and is followed by FORM.
- **Strain and collapse** — in TELEGRAPH and ADVANCE, `separation_error() > length_tolerance` strains the beam (`set_strained(true)`: never lethal, flickering); strained continuously for `strain_seconds` → COLLAPSED (`collapsed(true)`), then the survivors BREAK and re-FORM. Back inside the tolerance sooner → unstrained.
- **Kill one drone** — its `died` (or `tree_exiting`) breaks the pair for good **in the same call**: the beam is cancelled at once (A's death frees it with A; B's death leaves A to fade it), `collapsed(false)`. The survivor is **SOLO**: it can never relight the beam. Open Space: it `arrive`s at the controller if one is live, else it circles `patrol_anchor` alone on its `idle_radius` ring. A tender takes it back (`LaserTender.dock()`) once it is within `dock_radius`. Assault: DISENGAGE.
- **Routes** — `on_suspended()` releases the drone from the rig (the pair breaks; a suspended drone A frees the beam, since nobody would tick its fade).
- **EMP** — `on_emp_started()` releases the drone from the rig the same way (an EMP-disrupted drone A frees the beam too: its skipped tick is the only clock the beam has). After the window it carries on alone (Assault DISENGAGE, Open Space SOLO).
- **LAUNCHED** (rig `Phase.LAUNCHED`, brain `Phase.LAUNCHED`; refuses a tow) — `LaserTender.launch_pair(points)` binds the pair with the tender as `controller` and calls `TwinLaserPair.launch(point_a, point_b, speed, max_seconds)`: each drone boosts straight from its cradle toward its own point at `launch_speed` for `min(|Q - start| / launch_speed, launch_max_seconds)`, renewed one step per tick; the last, partial step lands it on the point, the next tick stops it dead (a zero-speed boost: a boost keeps its speed), and the rig leaves LAUNCHED `LAUNCH_SETTLE_TICKS` 2 ticks after the longer boost. No strain check. The launch values are on [the Laser Tender](../laser_tender/ENEMY.md#stats).
- **Fixed frame** (`frame_fixed`) — `centre = mid(points)`, `u` from A's point to B's, `n` signed toward the line from the player. FORM keeps the frame (no player feed-forward); at the latch `n` is re-signed toward the latched player and the advance is `min((centre - P) · n, standoff) + overshoot` (Assault: also capped by the room in `inner_rect()` inset by `slot_tolerance`), so every advance is at most 1.92 s. `frame_fixed` is cleared on BREAK / COLLAPSED: the pair then runs ordinary cycles.

**Assault frames** are planned inside the corridor, never clamped drone by drone: `TwinLaserPair.assault_frame(p, rect, …)` (pure) plans on the leader's `mover.constraint.inner_rect()` **inset by `slot_tolerance`**, so a drone within tolerance of a slot is inside `inner_rect()` and the constraint is the identity on both ends for the whole attack. Horizontal (preferred): the line `standoff` above the player, advancing down (n = UP), centre clamped along x so the whole line is inside. When the room above the player is < `standoff` (with `slot_tolerance` hysteresis once vertical): a vertical line beside the player on the roomier side, advancing across (n = ±RIGHT). The overshoot is clamped to the room past the player. Neither fits (or the rect is shorter than L along the line) → BREAK.

**One attack per life:** the `EngagementBudget` (`engage_seconds` 8.0, counted from the drone's spawn) and `advances_started` decide; once an ADVANCE has started (finished or collapsed), or the budget runs out, both drones DISENGAGE — **except in TELEGRAPH or ADVANCE**: a budget expiring there lets the attack finish (deferral bound: DISENGAGE starts no later than `engage_seconds + telegraph_seconds + max_advance_seconds + 2 ticks` after spawn).

**DISENGAGE:** `pair.release()`, `mover.release_constraint()`, `mover.max_speed = exit_speed`, exit along −n (the way the line was going; with no frame, the heading); freed outside `EnemyWorld.projectile_world_rect()` (strict compares). One drone disengaging breaks the pair, so the other follows on its own tick. DISENGAGE reads the player nowhere. **Measured exit:** `tests/helpers/ph8_exit_keys.gd::drone_exit()` runs `SpecialistExitProbe.worst_disengage()` over `corridor_starts()` (1083 runs at 10 px/s): worst **5.37 s** (from (−720, −720) heading down-right), plus `drone_reversal_seconds()` 0.463 s for a framed drone carrying `max_speed` against its exit = **5.83 s** (`drone_exit_bound()`), under 10 s.

### Weapons

The beam is `twin_beam.tscn`, an endpoint beam: the rig sets its two endpoints every tick and holds it ACTIVE, and it registers a laser wall as a hazard. Its damage, warning, grace, fade, strain flicker, who it can hurt and its fairness row are on [beams](../../projectiles/enemy_beams/BEAMS.md); this page keeps only what the pair does with it. The fairness row (the wall at 240 px/s is slower than the player at 360 px/s, so the player can reach an end before the wall arrives) is the twin row of `test_enemy_beams.gd`: `(L/2)/v_c + R = 0.83 s ≤ telegraph + standoff/advance_speed = 1.88 s`, with `v_c` the player's speed and `R` its radius.

### Route actions

A route pair is two drones on two drawn paths (A, and B usually its mirror); the brain is suspended and the rig's own `tick()` never runs (its `is_intact()` is false for a suspended drone). `twin_laser_drone_route_actions.gd` (it declares no class) accepts two actions, which drive the beam from drone **A**'s cues; the shared rule is on [enemy routes](../../../../docs/game/systems/enemy_routes.md) and the cue mechanism in [assault routes](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions).
- `beam_on(partner)`: `partner` = B's full spawn name (the `WaveManager.live_spawn()` key; a tender-launched A cues it with no `partner` and uses the rig it was launched with). The first one binds `TwinLaserPair.bind(A, B)`; the beam starts with the scene's 0.8 s telegraph and stays ACTIVE **until `beam_off`** (`start(-1, 0)`). Refused for a missing / dead partner, a drone in another rig, drone B of a rig, a broken rig, a lit beam, either drone out of the view or EMP'd.
- `beam_off()`: TELEGRAPH -> OFF, ACTIVE -> FADE (0.15 s).
- A's action tick is the beam's only clock (`TwinLaserPair.tick_beam(delta, A)`: live endpoints every tick). Only the instance that lit the beam touches it, so B's actions own nothing. A drone's death or leaving the tree collapses it through the rig's own hooks (A's death frees it); a drone leaving the view fades it; an EMP on either drone, or A's route end, turns it OFF at once. Both lights CHARGING / ARMED / OFF follow it.

### Encounter use

The pair keeps its own rules in every group ([encounters](../../../../docs/game/systems/encounters.md#ships-that-keep-their-own-rules)); the hub patrol is on the [hub map](../../../../docs/architecture/modules/open_space.md#patrols). The pair is in `UNIT_NOTICE_EXEMPT_SCENES`: a member going NOTICING calls `force_notice()` on every calm mate, but only a pair's leader updates its own `AnchorIdle`, so a `force_notice()` on the follower would leave it NOTICING for good. The director adopts the launched drones through orphan capture (`EventBus.enemy_spawned_orphan`, [open space](../../../../docs/architecture/modules/open_space.md)). The drone sends no squad messages ([squads](../../../../docs/game/systems/squads.md)).

**Hub idle** — Open Space only, and only when the brain is not `start_engaged` (behaviour rows set it to fight at once). Each brain of a standalone pair (no controller) builds an `AnchorIdle` (config group "Idle": `perceive_radius` 650, `lose_radius` 1500, `notice_time` 0.35; `home_radius` = `idle_radius` + `slot_tolerance`) round its `patrol_anchor`, which `TwinLaserPairSpawn` sets to its own position for both drones; **only the leader of an intact pair updates it**, once a tick before the rig's tick (one clock).
- **IDLE** (rig `TwinLaserPair.Phase.IDLE`): no frame, no strain, beam OFF. Both drones `orbit` the rig's `idle_anchor` at `idle_radius` 140 on opposite points (`idle_slot_angle()`: B at `idle_angle`, A at `+ PI`), the ring turning at `idle_speed` 0.5 rad/s.
- **NOTICING:** the leader within `perceive_radius` of the player: both drones stop, face it and blink their lens once (`StateLight.blink_once()`); after `notice_time` the rig `engage()`s -> FORM.
- **RETURNING:** the player past `lose_radius`: `stand_down(anchor)` (beam cancelled, frame unfixed), **never in a busy phase** (`is_busy()`: TELEGRAPH, ADVANCE, BREAK, COLLAPSED, LAUNCHED), so an attack already shown runs to the end of its BREAK first; the drones fly back to their ring points, then IDLE.
- **A launched pair** (a Laser Tender's) builds no `AnchorIdle`: its leader reads the controller's duck-typed `recalls_drones()` (true while the tender idles) and stands the rig down at the tender; both brains are RETURNING and `arrive` at it, and the tender docks them. A dead tender (or `recalls_drones()` false) re-engages the rig. A lone drone with no live controller circles its own anchor (SOLO).
- **The radius inequality** (asserted from config): the cycle's farthest drone–player distance `standoff + overshoot + L/2 + break_speed · break_seconds` = 260 + 200 + 210 + 312 = 982 ≤ `lose_radius` 1500, so a pair mid-attack never loses its player.

### Spawning

`TwinLaserPairSpawn` (`twin_laser_pair_spawn.tscn`; not an enemy, never scored: `counts_toward_wave_clear` / `counts_as_escape` false, `score_value` 0) defers `spawn_pair()` (public and idempotent): two drones as siblings in its parent (A first, so A leads on real physics) at ∓`rig_length / 2` along its local X, brains seeded `rng_seed` / `rng_seed + 1` when non-zero, bound with `TwinLaserPair.bind()`, announced with `EventBus.enemy_spawned_orphan`, then it frees itself. Spawn with `b.twin_laser_pair().at(x, y)` (the pair's midpoint, camera-relative). **Never in an `ENEMIES_CLEARED` section** (a pair outlives being killed; layout lint L8 `clears_in_time` fails it).

**Hub:** a standalone `TwinLaserPairSpawn` is draw 17 of `SectorHub._spawn_patrol()` (anchor −157.5° on the 2600 ring; drone A draw 17, B draw 17 + 1; `spawn_pair()` is called at once so both drones exist on frame 0); the hub map is on [open space](../../../../docs/architecture/modules/open_space.md#patrols).

**Level 1:** one pair in Deep Space's 29.0 s wave of `level_1_layout.tscn`: `TwinLaserDroneA` and `TwinLaserDroneB` are two `twin_laser_drone.tscn` spawns (midpoint ∓210, one template body translated) that fly drawn routes, and A's `beam_on` / `beam_off` cues, added by hand, drive the beam ([assault levels](../../../../docs/architecture/modules/assault_levels.md)).

### Tests

`tests/integration/test_twin_laser_drones.gd` (both harnesses): structure, config, the enum pins, the spawner, a source sweep proving the rig and spawner write no motion (the single-writer gate's matchers through any receiver); Attack A keeps its length on every TELEGRAPH / ADVANCE tick against a standing and a 200 px/s stub, the latch, killing A / killing B, the well strain with its no-well control (and the survivors' motion the tick after a kill or a collapse: out of the boost), friendly fire, the leader clock, the death hook (`_gone`), a route taking over either drone; the Assault frame planner, the inner-rect and vertical-rig rows, one attack per life (Open Space repeats), the budget deferral and its FORM-expiry boundary, `form_timeout` -> BREAK with no beam, a strain collapse in TELEGRAPH that BREAKs and re-FORMs without spending the attack; the wreck row on real physics at 8× (read at the collapse) and its no-wreck control; the `WaveBuilder` row through a real `WaveManager`. Also: the twin / moving-wall fairness row in `test_enemy_beams.gd`; the drone is in the rosters of `test_enemy_hurtbox_geometry.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_contact_damage.gd` and `test_wreck.gd` (`_SHIP_SCENES`); `test_base_enemy.gd` (roster 19, authored COLLISION, the tow table: TELEGRAPH / ADVANCE / LAUNCHED); `test_enemy_dual_mode.gd` (`test_twin_laser_drones_form_and_telegraph_in_both_modes`, the hazard-profile row); `test_route_actions_twin.gd` (the route actions); `test_difficulty_specialists_b.gd` (the difficulty maps).

Hub idle (`test_twin_laser_drones.gd`): the Idle config and the radius inequality (with a failing boundary), idle vs Assault vs `start_engaged`, a 30 s orbit within `idle_radius + 8` with the beam OFF, notice at 649 / not at 651, RETURNING beyond 1500 (not at 1499), an attack in ADVANCE finishing before the stand-down, a lone drone circling its anchor. The measured exit is `test_laser_tender.gd`'s (printed and < 10 s, memoised once, the stub trick, the reversal term).

**Writing a row.** A hand-ticked drone test clears the drone body's `collision_mask`: no physics step runs between hand ticks, so the broadphase still holds stale bodies. Build an exit probe only through `tests/helpers/ph8_exit_keys.gd` (`drone_exit()`); [the Laser Tender](../laser_tender/ENEMY.md#tests) has the rule.

### Files

```text
twin_laser_drone/
├── ENEMY.md                           this file
├── twin_laser_drone.tscn / .gd        TwinLaserDrone (BaseEnemy shell)
├── twin_laser_drone_brain.gd          TwinLaserDroneBrain
├── twin_laser_pair.gd                 TwinLaserPair (the rig, RefCounted)
├── twin_laser_pair_spawn.tscn / .gd   TwinLaserPairSpawn (wave / hub spawner)
├── twin_laser_drone_route_actions.gd  the route actions beam_on and beam_off
└── twin_laser_drone_config.gd / .tres TwinLaserDroneConfig (flat)
```
