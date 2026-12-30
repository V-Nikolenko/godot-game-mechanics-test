# Gatling Interceptor — side-on suppression gunship

**Status:** Implemented

The Gatling Interceptor is a suppression gunship, not a chaser: it holds a side-on range on one flank of you, fires one readable stream there, goes quiet and swings round to the other flank for the next one. A yellow light means a stream is coming from the side, aimed at where you are going, so move across it or away from it and the pressure stops until it comes round again.

**Concepts:** [squads](../../../../docs/game/systems/squads.md) · [encounters](../../../../docs/game/systems/encounters.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [rounds](../../projectiles/enemy_bullet/ROUNDS.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The Gatling fights in windows. A window is a swing round to a point on one flank of you, a short spin-up, one stream of rounds, and a short quiet spell, after which it flips to the other flank and swings round again. It never charges at you and never flies across you.

- **The flank.** The point it wants is beside you, at the same distance each time, measured from where you will be a moment from now, and seen from the way you are heading. In the corridor of an Assault mission that point sits a little ahead of you and is kept inside the corridor.
- **Which side.** In Open Space the first window is on the side it is already on; in Assault it is the half of the corridor opposite you. Every later window is on the other side. In Assault there is one exception: if the other side would put it close to you horizontally while you hug a wall, it stays on the open side.
- **The swing.** It steps round you in a ring, a bit at a time. In Assault it goes round ahead of you, through the upper corridor, and goes round behind only when the corridor would push its path close to you while you are near the top. In Open Space it takes the short way.
- **The stream.** It turns its nose on you while it spins up, then fires one stream of rounds, each aimed at the point where you will be. It slides along the flank while it fires, so what keeps it side-on is its movement, not its gun.
- **No false warnings.** In Assault a window begins only with enough time left to finish, so a yellow light is always followed by a stream. A ship whose time runs out in the middle of a window still fires the whole stream, and leaves the moment it ends.
- **Two together.** Two Gatlings in one squad charge a window together and cross their streams at the point where you are likely to be next, from the same side, so the other side is open. The lead opens the window and a second ship that is close enough answers it, swings to a point round you from the lead's and waits for the lead's spin-up to end, so both streams start together. A ship that is far away, or already in its own window, skips it and keeps its own rhythm; a ship at the back never joins; a lone Gatling never converges ([squads](../../../../docs/game/systems/squads.md)).
- **In the hub.** A Gatling that has not noticed you flies a loop round its post, and a squad's second ship flies behind its lead. When you come close it blinks, turns its nose on you and attacks. It never breaks off a window to go home or to notice you: it waits for the quiet spell. The shared rules of waiting, leash, search and return are on [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) and [encounters](../../../../docs/game/systems/encounters.md); a Carrier's hangar child circles its carrier instead ([squads](../../../../docs/game/systems/squads.md#waiting-as-a-group)).

### Telegraphs

The light is yellow while it swings in and spins up, red while the stream leaves, and off between windows. It is never white: the brain keeps aiming while it fires, so there is no moment at which the aim is frozen ([attack warnings](../../../../docs/game/systems/attack_warnings.md#colours)). On a drawn route the stream fixes its direction at the first round and the light is yellow for the spin-up, then red, again with no white. The barrels do not spin, so the light and the hit flash are all its sprite says of its state; it begins to smoke when nearly dead.

### Counterplay

Leave the lane of the stream before it starts: move across it or away from it. The flank follows you, but it needs the swing and the spin-up to get there, and a window gives one stream and then the ship flips sides. Against a pair, stay out of the side they have chosen; the side they leave open is safe. Killing one of a pair removes the crossing; killing a lone one removes the side pressure. In Assault it usually gets one window before it leaves.

### Assault and Open Space

- **Open Space:** it idles round a post until you come close, fights in windows for as long as you stay, and goes home when you are far away. It has no camera and no corridor, so it can start a stream from outside the view with no warning.
- **Assault:** a Gatling without a route stays inside the corridor, defers any window it cannot finish, and leaves after a few seconds. A mission's Gatlings fly a drawn route with the brain suspended and fire only on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)); the flank, the swing and the pair rules never apply there.

### Difficulty

The level changes how long it spins up, how long it rests and repositions, how well it aims and how widely it scatters, how long a pair waits for each other, how long it takes to notice you and how far ahead of you it aims. Its hull, damage, speed, stream length and stream rate stay the same, and its pool grows with the shorter window period. A route Gatling plays as Normal. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

**Combat verb:** Can you leave its lane before the stream?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | Wide wing pods and a three-barrel cannon at the nose, drawn 49 × 59 (class 56–72, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | Side-on at `preferred_range` 380 px. |
| 3 | Movement signature? | Holds a flank (`preferred_range` 380), strafes at `stream_strafe_speed` 140 while firing, swings round to the other flank (`test_open_space_windows_alternate_sides` in `test_gatling_interceptor.gd`). |
| 4 | How does it attack? | A stream of 8–12 Gatling Stream rounds (`stream_interval` 0.09, `round_damage` 4) aimed at the predicted point (`accuracy` 0.8). |
| 5 | Player approaches from behind? | The flank point follows the player's heading, and the swing routes round a ring, never across the player (`test_gatling_interceptor.gd`). |
| 6 | Player boosts away? | The flank point and lead follow (`aim_lead_max` 0.8); phases cap at `reposition_cap` 5 s; in the hub it goes home beyond `lose_radius` 900. |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: corridor-constrained until its budget `engage_seconds` 7 ends. |
| 8 | Retreat or reposition? | Yes: REPOSITION (`reposition_min` 1.0 – `reposition_max` 1.5 s) flips flank after every window; DISENGAGE in Assault (`test_assault_later_windows_alternate_sides` in `test_gatling_interceptor.gd`). |
| 9 | Distinct telegraph? | Yellow through SWING_IN and the `spin_up_seconds` 0.25, red while streaming (`test_the_light_tells_the_window` in `test_gatling_interceptor.gd`). Never white: in the brain's stream the aim keeps updating while it fires. A route stream fixes its direction at the first round (`gatling_interceptor_route_actions.gd`, a fixed ±3° jitter) and shows red from then, with no white. |
| 10 | Does killing it change the encounter? | A pair loses its convergence partner (`test_gatling_convergence.gd`); a lone one removes the side pressure. |
| 11 | Works in Open Space without camera coordinates? | Yes: `TargetInfo`, a world-space patrol anchor (`test_open_space_cold_start_begins_idle_on_the_spawn_point` in `test_gatling_interceptor.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the same brain with the corridor; on a route a `stream` cue (`test_route_actions_guns.gd`). |
| 13 | Does its sprite communicate its state? | Only the `StateLight`; the barrels do not spin (the hull is one still `Sprite2D`). It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | None: `max_health` 70, one `HurtBox`. |
| 15 | Works alone? | Yes: the solo window rhythm is the baseline (`test_a_window_runs_the_whole_phase_sequence` in `test_gatling_interceptor.gd`). |
| 16 | Better combined with? | A second Gatling: they cross streams from one side (`convergence_bearing_offset_deg` 40, `test_gatling_convergence.gd`). No dynamic encounter lists it; the hub has an ambient pair (`test_sector_hub_patrol.gd`). |
| 17 | Deterministic tests? | `test_gatling_interceptor.gd`, `test_gatling_convergence.gd`, `test_route_actions_guns.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** a route stream has a fixed direction but shows red, never white (accepted: a white wind-up would change the attack timing); the barrels do not spin (accepted: the light carries the state); no dynamic encounter combines it with another family (accepted: the fire it adds is what `strike_group` already has from fighters); a third in one squad gets no hold rule (accepted, nothing places three); an open space attack can start outside the view with no warning (accepted: there is no off-screen marker). Nothing was play-tested.

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | 70 | `max_health` in `gatling_interceptor_config.tres` |
| Contact damage | 20 | `collision_damage` in the config; `GatlingInterceptor._apply_config()` writes it onto `ContactHitBox.damage` |
| Round | Gatling Stream: a thin red streak, 4 damage, 240 px/s, range 1400 px | `round_damage`, `round_speed`; the range is `gatling_stream_round.tscn` → `ProjectileLifetime.max_distance` ([rounds](../../projectiles/enemy_bullet/ROUNDS.md)) |
| Speed, acceleration, braking | 260, 600, 900 px/s (strafe while firing 140 px/s) | `max_speed`, `acceleration`, `braking`; `stream_strafe_speed` |
| Turn rate | 2.0 rad/s (pinned: `turn_rate × max_speed ≤ acceleration`) | `turn_rate` |
| Body | one circle of radius 14 scaled 1.8, shared by the body, `HurtBox` and `ContactHitBox` | `gatling_interceptor.tscn` `CircleShape2D` |
| Sprite | `interceptor.png`, 64×64 top-down, drawn nose-down (a `Sprite2D`, so no 180° flip); wide wing pods and a three-barrel rotary cannon at the nose; `StateLight` at (0, 14) on the hull; steel-blue edge light on the outline (`scripts/rim-sprite.sh`) so it reads against space | `gatling_interceptor.tscn`; `sprite_forward_angle` PI/2 (the `BaseEnemy` default) |
| Threat cost | 3 | `threat_cost` |
| Hazard avoidance / margin / resistance | 0.8 / 60 / 0.15 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Wreck chance / size | 0.2 / 0 (small) | `wreck_chance`, `wreck_size` |
| Flank | side-on distance 380 px; Assault wall exception 220 px; APPROACH closes to `preferred_range` + 250 px | `preferred_range`, `min_flank_range`, `approach_margin` |
| Hand-over | APPROACH and REPOSITION hand over once the flank point is 300 px away; the longest APPROACH-in-range or REPOSITION is 5.0 s | `swing_in_reach`, `reposition_cap` |
| Window | swing-in at most 1.5 s; spin-up 0.25 s; stream of 8–12 rounds 0.09 s apart; cooldown 0.4 s; reposition at least 1.0–1.5 s | `swing_in_max`, `spin_up_seconds`, `stream_rounds_min`, `stream_rounds_max`, `stream_interval`, `cooldown_seconds`, `reposition_min`, `reposition_max` |
| Aim | accuracy 0.8 (0 = direct aim, 1 = lead the intercept); jitter ±0.05 rad per round | `accuracy`, `stream_spread` |
| Prediction | a solo window leads the player by `distance / max_speed` clamped to 0.3–0.8 s; a pair's shared point by `distance / round_speed` clamped to 0.4–0.8 s | `aim_lead_min`, `aim_lead_max`, `convergence_lead_min`, `convergence_lead_max` |
| Convergence | joins within 1.5 × `preferred_range` (570 px); flank point 40° round from the lead's; aim error up to 3° drawn once per window; rendezvous waits at most 0.75 s | `convergence_join_range_factor`, `convergence_bearing_offset_deg`, `convergence_aim_error_deg`, `sync_wait_max` |
| Assault budget | 7.0 s; leaves at 520 px/s | `engage_seconds`, `exit_speed` |
| Hub idle | notices inside 560 px (at least `preferred_range`); loses you beyond 900 px; notice time 0.35 s; the loop stays near its post (radius 150 px, speed 0.5 rad/s); the shipped config sets LOOP | `perceive_radius`, `lose_radius`, `notice_time`, `idle_radius`, `idle_speed`, `idle_profile` |
| Carrier escort | circles its carrier at 220 px | `escort_radius` |
| Route stream | 10 rounds 0.06 s apart, spin-up 0.25 s, at the config's `round_speed`, aimed at the player; ±3° alternating jitter; muzzle 20 px ahead of the hull | `DEFAULTS`, `JITTER_DEG`, `MUZZLE` in `gatling_interceptor_route_actions.gd` |
| Shortest window period | 2.28 s: spin-up + 7 gaps + cooldown + the shortest reposition (0.25 + 0.63 + 0.4 + 1.0); it sizes the pool | `GatlingInterceptor.min_window_period_of()` |
| Worst window | solo 0.25 + 11 × 0.09 ≈ 1.24 s after the swing-in; with a pair at Normal 0.25 + 0.75 + 12 × 0.09 = 2.08 s; Easy 2.53 s | derived from the settings above |
| Typical rhythm | a window about every 5.8 s, ≈ 1.7 shots/s on average, measured earlier and not re-run | not a setting |
| Pool | 36 rounds | `pool_size` of `StreamPool` in `gatling_interceptor.tscn` |

Difficulty values (`GatlingInterceptorConfig.DIFFICULTY_LEVERS`; judgement numbers, not play-tested; the pool only grows):

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Spin-up (s) | 0.325 | 0.25 | 0.25 | 0.25 | `spin_up_seconds` |
| Cooldown (s) | 0.52 | 0.4 | 0.32 | 0.3 | `cooldown_seconds` |
| Reposition at least (s) | 1.3–1.95 | 1.0–1.5 | 0.8–1.2 | 0.75–1.125 | `reposition_min`, `reposition_max` |
| Accuracy | 0.4 | 0.8 | 0.95 | 0.95 | `accuracy` |
| Round jitter (rad) | 0.065 | 0.05 | 0.04 | 0.04 | `stream_spread` |
| Pair aim error (°) | 3.9 | 3.0 | 2.4 | 2.4 | `convergence_aim_error_deg` |
| Rendezvous wait (s) | 1.125 | 0.75 | 0.6 | 0.6 | `sync_wait_max` |
| Swing-in at most (s) | 2.25 | 1.5 | 1.2 | 1.2 | `swing_in_max` |
| Notice time (s) | 0.49 | 0.35 | 0.28 | 0.245 | `notice_time` |
| Solo prediction (s) | 0.18–0.48 | 0.3–0.8 | 0.36–0.96 | 0.36–0.96 | `aim_lead_min`, `aim_lead_max` |
| Pair prediction (s) | 0.24–0.48 | 0.4–0.8 | 0.48–0.96 | 0.48–0.96 | `convergence_lead_min`, `convergence_lead_max` |
| Shortest window period (s) | 2.775 | 2.28 | 2.0 | 1.93 | `GatlingInterceptor.min_window_period_of()` |
| Stream pool | 36 | 36 | 36 | 48 | `GatlingInterceptor.difficulty_pool_sizes()` |

Not tagged on purpose: `stream_interval`, the round counts (density and pool sizing) and `reposition_cap`. `spin_up_seconds` keeps the 0.25 s warning floor, so Hard and Very Hard leave it at the shipped 0.25. The Assault limit on how long a window may last (spin-up + rendezvous wait + the longest stream, 2.08 s) holds at Normal, Hard and Very Hard; the Easy window is longer (2.53 s), which is registered for Normal only because a Gatling in a mission is a route ship and always plays as Normal. The brain's constants of the same names as the leads (`LEAD_MIN`, `LEAD_MAX`, `CONVERGENCE_LEAD_MIN`, `CONVERGENCE_LEAD_MAX`) stay as the Normal defaults, and a test pins that they equal the config. Gate `tests/integration/test_difficulty_small_craft.gd`.

## Implementation

### Scene

`GatlingInterceptor` root (a `BaseEnemy`), `Sprite2D`, the shared body / `HurtBox` / `ContactHitBox` circle, `Health`, `HitFlashAnimationPlayer`, `EnemyMover` (`constraint_mode = AUTO`: the corridor in Assault), `Brain` (`GatlingInterceptorBrain`), `StateLight`, `StreamPool` (Gatling Stream, 36) and `Attack` (an `AttackController`, `driven_by_brain`, `enabled = false`). The root script is `gatling_interceptor.gd` and the config `gatling_interceptor_config.tres`; `_apply_config()` copies it onto the health, mover, contact hitbox, a `GatlingAttackPattern` built per instance with the brain's `rng` (a scene sub-resource would be shared by every Gatling) and the brain, so the `.tres` wins over the scene. `StreamPool` is a direct child of the root: `BulletPool` takes its `container` export, else the nearest ancestor in group `projectile_container`, and only then its grandparent, so where no ancestor is in the group (a bare test harness) a pool under the `AttackController` would put live rounds under the ship and they would move with it. The pool sizes come from `GatlingInterceptor.difficulty_pool_sizes()`, which reads the round's lifetime without instancing it and the shortest window period; `_on_difficulty_applied()` only grows the pool.

### Brain and phases

`GatlingInterceptorBrain` decides and `EnemyMover` moves; `BaseEnemy` ticks the brain, then the mover. The brain only requests motion (the single-writer gate). `phase_changed(new_phase: int)` fires on every transition; `enter_phase()` is the one transition path. `Phase`: `APPROACH, SWING_IN, SPIN_UP, STREAM, COOLDOWN, REPOSITION, DISENGAGE, IDLE, NOTICING, RETURNING` (the idle phases were appended, so the earlier values did not move).

| Phase | What it does | Light |
|---|---|---|
| APPROACH | Routes to the first flank point `F`. Hands over once `F` is within `swing_in_reach` (300 px). | off |
| SWING_IN | Routes to `F` and slows into it. Within 60 px, or after `swing_in_max` (1.5 s), it moves to SPIN_UP. | **yellow** |
| SPIN_UP | `spin_up_seconds` (0.25 s). Brakes into the strafe, nose on the player. No rounds. | **yellow** |
| STREAM | One stream of `rng` 8–12 rounds, 0.09 s apart, each aimed at the player's predicted position (`accuracy` 0.8, ±0.05 rad jitter). It slides along the flank while firing. | **red** |
| COOLDOWN | `cooldown_seconds` (0.4 s), still drifting. No rounds. | off |
| REPOSITION | Flips to the other flank, brakes and swings round (never across the player). It lasts at least 1.0–1.5 s, until the new `F` is in reach, capped at 5 s. | off |
| DISENGAGE | Assault only, on budget expiry: releases the corridor, curves out of the world rect and frees itself. | off |
| IDLE, NOTICING, RETURNING | Open Space only: the hub idle (see *Encounter use*). | off |

- **Flank point:** `F = P̂ + right(h) × side × 380`. `P̂` is the player 0.3–0.8 s ahead. `h` is the player's heading (`UP` in Assault).
  - In Assault, `F` sits 60 px ahead of the player and is clamped into the corridor.
  - "Side-on" means the bearing from the player stays within 90° ± 35° of `h` while the Gatling streams.
- **Sides:**
  - **First window.** Open Space: the side it is already on. Assault: the half of the corridor opposite the player's x.
  - **Every later window:** the other side.
  - **Assault exception:** if the other side's `F` would be within `min_flank_range` (220 px) horizontally of a player hugging a wall, it stays on the open side.
- **Swings:** the route steps round a 380 px ring, 50° at a time.
  - In Assault it goes round **ahead** of the player, through the upper corridor. It goes round behind only when the corridor clamp would pull the route within 220 px of a player near the top.
  - In Open Space it takes the short way.
- **Fire direction:** every round is **aimed at the player's predicted position**. What keeps it side-on is the *movement*, not the gun. The ship's nose faces the player while it spins up and fires.
- **No false telegraphs:** in Assault, a window starts only with at least `swing_in_max` of the engagement budget left, so a yellow light is always followed by a stream.
  - A budget that runs out mid-window lets the stream finish all its rounds, and DISENGAGE starts on the tick the stream ends.
  - The worst case solo is 0.25 + 11 × 0.09 ≈ 1.24 s. The bound with a convergence pair is 2.08 s.
- **Rhythm:** the shortest possible period is 2.28 s (`min_window_period()`), which sizes the pool. In Assault, at `engage_seconds` 7.0, a Gatling usually gets **one** window before it leaves.
- **Convergence fire** (a squad of two or more): two Gatlings charge together, cross their streams at the player's likely next position from the *same* side, and leave the other side open. A solo Gatling, or a squad of one, never converges.
  - The LEAD opens the window at its SWING_IN entry (`squad.attack_window_open`, `convergence_stage[lead] = 0`) and rewrites `squad.convergence_point` every tick until the window closes: the player predicted `clamp(d / round_speed, 0.4, 0.8)` s ahead. It opens no second window while one is open (it holds in REPOSITION).
  - A FLANK within `convergence_join_range_factor × preferred_range` (570 px) of the player answers **once**, on its next tick, only from APPROACH, COOLDOWN or REPOSITION: it takes the LEAD's *intended* `side` (not the half its hull is in — after a REPOSITION flip the LEAD has not crossed yet) and swings to a flank point rotated `convergence_bearing_offset_deg` (40°) toward the heading. Both lights go yellow within one tick. A far FLANK, or one in its own SWING_IN / SPIN_UP / STREAM, skips the window and keeps its own rhythm. A REAR never joins.
  - **Rendezvous:** each participant marks itself ready (`convergence_stage` 1) when its own spin-up is over and streams once every participant is ready, or after `sync_wait_max` (0.75 s) of waiting. Both streams then start within one tick.
  - **Aim:** every round is aimed at the shared point, rotated by a ±`convergence_aim_error_deg` (3°) error drawn once per window, plus the usual jitter. The pattern's `aim_point` is cleared on COOLDOWN.
  - **Close:** a finished stream marks the member done (stage 2); the LEAD closes the window (point and stages cleared) on the first tick every key is done, i.e. the *later* COOLDOWN. A member that leaves the board (dies, DISENGAGE, a route) is erased. If the LEAD dies or changes, the whole board is cleared and a FLANK mid-stream finishes all its rounds at its own predicted point.

### Weapons

One `StreamPool` of Gatling Stream rounds ([rounds](../../projectiles/enemy_bullet/ROUNDS.md)), fired by the `Attack` controller's `GatlingAttackPattern` on the brain's call (`fire_now()`), one round per `stream_interval` of the brain's `BurstClock`. Pattern fields come from the config: `round_damage`, `round_speed`, `stream_spread`, `accuracy`, aimed at the player. On a route the pool is fired by the route action instead.

### Route actions

`BaseEnemy.suspend_ai()` calls the brain's `on_suspended()`, which starts no fire. A route Gatling fires only on a cue ([enemy routes](../../../../docs/game/systems/enemy_routes.md)), through `gatling_interceptor_route_actions.gd` (found by the `<root script basename>_route_actions.gd` rule; the file declares no class). Action: **stream**.

- `stream(rounds 10, gap 0.06, spin_up 0.25, speed = config.round_speed, aimed true)`: the `StateLight` is CHARGING for `spin_up`, then ARMED while the `StreamPool` rounds leave. The aim direction is fixed at the first round (at the player when `aimed`, else the nose), and each round alternates a fixed +3° / −3° jitter (no RNG). A round is released only while the hull centre is inside the shake-free view; damage is `config.round_damage`; one stream at a time (a second cue is refused). The numbers are *(judgement)*. `describe()` is static: duration = spin-up + (rounds − 1) × gap, `fires` true. Gate `tests/integration/test_route_actions_guns.gd`. The cue code is in [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions).

### Encounter use

In the Open Space hub the Gatling is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. The tether, track grace, search, leash and regroup slot are the shared rules of [encounters](../../../../docs/game/systems/encounters.md); with `tether == null` (Assault, any test that builds the brain alone) it behaves as without them. The hub patrol `gatlings` (2 Gatling Interceptors, threat cost 3 each) is on the hub map ([encounters](../../../../docs/game/systems/encounters.md#patrols), [open_space.md](../../../../docs/architecture/modules/open_space.md)). Its brain declares the comms kind `gatling`, posts no message and answers none ([squads](../../../../docs/game/systems/squads.md)). Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `tests/unit/test_encounter.gd`.

#### Hub idle

Open Space only, the Fighter's shape ([fighter](../fighter/ENEMY.md#hub-idle)): `AnchorIdle` on `patrol_anchor`, **IDLE** (the idle profile, no shots), **NOTICING** (a blink, nose on the player) within `perceive_radius` 560 (≥ `preferred_range`), then APPROACH; **RETURNING** beyond `lose_radius` 900. IDLE, NOTICING and RETURNING never interrupt a *window* (SWING_IN, SPIN_UP or STREAM): a yellow light is always followed by its stream, so the change waits for COOLDOWN. Entering IDLE/RETURNING clears the latched side, so the next fight picks its first flank afresh. Assault skips idle; `start_engaged` is the test seam.

#### Idle profile

The shipped `gatling_interceptor_config.tres` sets `idle_profile` **LOOP**, so the hub patrol flies a loop, not a ring ([fighter](../fighter/ENEMY.md#idle-profile) describes the profile). A pair's LEAD (or a lone Gatling) loops and the other member flies **FORMATION** on it (measured within 20 px of its slot); a Carrier's hangar child flies **ESCORT** round its carrier at `escort_radius` 220 with dock legs ([squads](../../../../docs/game/systems/squads.md#waiting-as-a-group)). **RING** keeps the brain's own ring line (`mover.orbit`, radius `idle_radius` 150, `idle_speed` 0.5 rad/s); no shipped config uses it. Convergence fire is untouched (combat only). Gate `tests/integration/test_idle_escort.gd`. Nothing in it was play-tested.

### Spawning

- WaveBuilder method: `b.gatling_interceptor()`. See [enemy roster](../../../../docs/enemy-roster.md).
- A `.formation()` or a shared `.squad(&"<id>")` makes one squad. Two Gatlings in one squad converge; a third is not given the rear rule ("holds at `preferred_range + 200`, never fires"): it fires solo windows (not built; nothing places three in one squad).
- In Assault its window deferral makes it a bad fit for an `ENEMIES_CLEARED` section.
- Level 1's Gatlings are route spawns of `level_1_layout.tscn`: brain suspended, one stream per `stream` cue. The flank points, swings and convergence run in the Open Space hub and for an unrouted Assault spawn: the Dreadnought's Gatling escorts, whose bays have no route (the Space Fortress's Gatling escorts fly theirs). Gates: `tests/integration/test_layout_lint.gd` (density), `test_level1_layout_play.gd`.

### Tests

- `tests/integration/test_gatling_interceptor.gd`: scene and pool sizing, the window rhythm and cadence in both harnesses, the seed sweep (8 and 12), side-on streams, sides (first window, alternation, the wall exception and its boundary), the corridor-top routing and its boundary, the budget rule and the deferred DISENGAGE.
- `tests/integration/test_gatling_convergence.gd`: the pair's window, join range, rendezvous, aim and close.
- `tests/integration/test_enemy_dual_mode.gd`: an identical APPROACH mid-corridor, and DISENGAGE in Assault only.
- `tests/integration/test_route_actions_guns.gd`: the `stream` route action.
- `tests/integration/test_idle_escort.gd`, `test_encounter_lifecycle_brains.gd`, `test_sector_hub_patrol.gd`: the idle profile, the encounter tether and the hub pair.
- `tests/integration/test_difficulty_small_craft.gd`: the difficulty maps and pool growth.

### Files

```text
gatling_interceptor/
├── ENEMY.md                         ← this file
├── gatling_interceptor.tscn         (root, Sprite2D, shapes, HurtBox, Health, HitFlash, ContactHitBox,
│                                      EnemyMover, Brain, StateLight, StreamPool, Attack)
├── gatling_interceptor.gd           (config → mover / pattern / brain)
├── gatling_interceptor_brain.gd     (GatlingInterceptorBrain)
├── gatling_interceptor_route_actions.gd
└── gatling_interceptor_config.gd / .tres
```
