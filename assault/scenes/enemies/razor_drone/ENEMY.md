# Razor Drone — blade-like orbiting duellist

**Status:** Implemented

The Razor Drone is a self-managed pursuit drone that circles you, reverses, fakes dashes, and makes a telegraphed real dash that it survives; after a missed dash it fires one pulse shot and curves back round. Treat it as a fencer: the white flash is the one moment to dodge, and a yellow light alone may be a bluff.

**Concepts:** [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [encounters](../../../../docs/game/systems/encounters.md) · [squads](../../../../docs/game/systems/squads.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [projectiles](../../../../docs/game/systems/projectiles.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The Razor Drone fights in rounds. It circles you on a ring, and at the end of each short spell on the ring it rolls what to do: reverse its circling, make a feint, or make a real dash. After a real dash it curves back toward you, fires one pulse if it missed, returns to the ring and starts again.

- **Circling.** It keeps to a ring round you and follows your position, not the way you face. Boosting away leaves it behind, because its correction speed is limited.
- **The reversal.** It slows its circling through a stop and runs the other way. Once a reversal has been chosen the drone attacks before it can reverse again.
- **The feint.** It winds up for longer than for a real dash, lunges past you without ever coming near enough to touch and brakes. It then flips the way it circles and goes straight into the wind-up of a real dash. A feint never arms the drone, so touching it hurts nothing, and it never shows white.
- **The real dash.** It winds up where it stands, freezes its aim at the point where you will be a moment from now, and dashes through that point and a little beyond. Only the dash is dangerous: touching the drone at any other time does nothing. A hit does not kill it.
- **The pulse.** If the dash ended without touching you, the drone fires one pulse round at you as it begins to curve back. A dash that hit fires nothing.
- **The curve back.** It turns toward you in a wide curve and never stops, then flies back onto the ring.
- **A player who turned back.** In Open Space, if you boosted away and then turn back toward it within a few seconds, it strikes only from the point behind you, and waits for that angle until the window ends ([squads](../../../../docs/game/systems/squads.md#what-each-message-does)).
- **Its hurtbox.** The area that a shot has to reach is wider than its body, so a shot at a wing counts. Flown into a still wreck it takes the wreck's contact damage once ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)).
- **In the hub.** It idles in a slow ring round a post, with a leg of braking, reversing or a short boost every few seconds. When you come close it blinks, turns its nose on you and starts to circle, and it goes home once you are far away. It never goes home in the middle of a dash. The shared rules of waiting, leash, search and return are on [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) and [encounters](../../../../docs/game/systems/encounters.md).

### Telegraphs

The light is yellow during both wind-ups, the feint's and the real one. It turns white only for the last moment before a real dash, from the instant its aim freezes, and a feint never shows white. It is red while the drone dashes and off otherwise, including during the feint's lunge and brake ([attack warnings](../../../../docs/game/systems/attack_warnings.md#colours)). On a drawn route the lock also shows white.

### Counterplay

Yellow alone may be a bluff: wait for the white flash, then step out of the line, because the aim is frozen from that moment. After a dash that missed, mind the pulse. It has no weak side, but it is slow to catch you if you keep boosting, and in Open Space, if you boost away and turn back, it can only strike from behind you, so you can pick the angle. It dies in one or two hits.

### Assault and Open Space

- **Open Space:** it idles round a post until you come close, fights for as long as you stay and goes home when you are far away. It has no camera, so an attack can start from outside the view with no warning.
- **Assault:** a Razor without a route keeps to the corridor and begins an attack only from a lane on either side of you, not from straight above or below. It leaves after some seconds. A mission's Razors fly a drawn route with the brain suspended, and dash and fire a pulse only on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)).

### Difficulty

The level changes how long the wind-up lasts, how far ahead of you the dash is aimed, how accurately the pulse is aimed, how long it takes to notice you, and how often it feints or reverses: it feints and reverses most on Very Hard. Its hull, damage and speeds stay the same, and a drone on a route plays as Normal. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

**Combat verb:** Is this dash a bluff or real?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | Two crescent blades with a pale-cyan edge round a slim body, drawn 40 × 46 (class 40–56), hurtbox r 18 against a body of r 12.5 (`test_razor_drone.gd`). |
| 2 | Preferred combat distance? | A 130 px orbit (`orbit_radius`). |
| 3 | Movement signature? | Orbits, reverses (`reverse_chance` 0.35), feints past (`fake_chance` 0.35), dashes, curves back. |
| 4 | How does it attack? | A contact dash (30, RAMMING profile, `dash_speed` 480) and, after a miss, one Pulse Round (`pulse_damage` 10, `pulse_speed` 250). |
| 5 | Player approaches from behind? | It keeps orbiting: the ring (`orbit_radius` 130) follows the player's position, not its facing (`test_orbit_holds_the_radius` in `test_razor_drone.gd`). |
| 6 | Player boosts away? | Weak: its orbit correction tops out at 260 (`orbit_correct_speed`), so a boost leaves it behind; in the hub a player who turns back within 4 s is struck from the rear (`_waits_for_rear_sector()`). |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: corridor-constrained, with the orbit centre clamped inside `inner_rect()` (`test_the_orbit_centre_stays_inside_the_shrunk_inner_rect` in `test_razor_drone.gd`). |
| 8 | Retreat or reposition? | RETURN flies back onto the ring after every dash (`overshoot_speed` 200); DISENGAGE at `engage_seconds` 9 (`test_the_assault_budget_exit` in `test_razor_drone.gd`). |
| 9 | Distinct telegraph? | Yellow for both wind-ups; white only for the last `commit_flash_seconds` 0.12 of a real dash, never in a feint (`test_razor_drone.gd`). |
| 10 | Does killing it change the encounter? | Weak: it removes one harasser and its pulse (`pulse_damage` 10); no squad role or ally changes (`RazorDroneBrain` owns only its `BulletPool`). |
| 11 | Works in Open Space without camera coordinates? | Yes: `TargetInfo` and a world-space `patrol_anchor` (`test_patrol_anchor_defaults_to_the_spawn_position` in `test_razor_drone.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain keeps to 30–75° side lanes in Assault (`side_lane_min_deg` / `max`); on a route `dash` and `pulse` cues (`test_route_actions_dash.gd`), where the lock also shows white. |
| 13 | Does its sprite communicate its state? | Only the `StateLight`; the sprite does not change. |
| 14 | Armour, shields, weak points? | None: `max_health` 25; its own `HurtBox` circle is wider than the body (the only geometry exception). |
| 15 | Works alone? | Yes: it needs no ally; the orbit, dash and pulse rows of `test_razor_drone.gd` each run one drone. |
| 16 | Better combined with? | Swarm Drones: the `scout` and `strike_group` encounters (`EncounterCatalog.hub_dynamic()`, `test_encounter_dynamic.gd`). |
| 17 | Deterministic tests? | `test_razor_drone.gd`, `test_route_actions_dash.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** no sprite state beyond the light (accepted); killing it changes little (accepted: a lone harasser by design); a boosting player leaves its orbit behind (accepted: boosting away is how the player breaks off from it); flown into a still wreck it takes 10 damage once (accepted: its hurtbox is wider than its body, so it can touch a wreck its body clears, and a still wreck's contact damage applies); no smoke when nearly dead (accepted: under 40 HP it dies in one or two hits). An Open Space attack can start outside the view with no warning (accepted: there is no off-screen marker).

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | 25 | `max_health` |
| Contact damage (only while dashing, RAMMING profile) | 30 | `collision_damage` |
| Pulse damage / speed | 10 / 250 px/s | `pulse_damage` / `pulse_speed` |
| Orbit ring radius / anchor angular speed | 130 px / 1.8 rad/s | `orbit_radius` / `orbit_speed` |
| Approach and return speed (ENTER, RETURN) | 200 px/s | `approach_speed` |
| Orbit correction cap (at least `orbit_speed × orbit_radius`, pinned) | 260 px/s | `orbit_correct_speed` |
| Acceleration / braking / turn cap | 900 / 700 px/s² / 6 rad/s | `acceleration` / `braking` / `max_turn_rate` |
| Sprite turn smoothing | 7 | `turn_lerp` on the `EnemyMover` node in `razor_drone.tscn` |
| Reversal: odds / time to pass through zero | 0.35 / 0.25 s | `reverse_chance` / `reverse_seconds` |
| Feint: odds / wind-up scale (wind-up = `windup_seconds` × scale) | 0.35 / 1.5 | `fake_chance` / `fake_windup_scale` |
| Feint lunge: speed / length / clearance beside the player | 360 px/s / 0.45 s / 70 px | `feint_lunge_speed` / `feint_lunge_seconds` / `feint_clearance_px` |
| Wind-up (yellow) / white before the dash | 0.5 s / 0.12 s | `windup_seconds` / `commit_flash_seconds` |
| Dash: speed / aim prediction | 480 px/s / 0.2 s | `dash_speed` / `dash_prediction_time` |
| Dash length past the locked point / cap | 120 px / 0.9 s | `overshoot_px` / `max_dash_seconds` |
| Curve back: speed / turn rate / longest | 200 px/s / 3.0 rad/s / 1.2 s | `overshoot_speed` / `overshoot_turn_rate` / `overshoot_max_seconds` (pinned: `rate × speed ≤ acceleration`, and at least 60° after shedding the dash speed) |
| Pulse aim error | 0.0 at Normal | `pulse_accuracy` |
| Assault stay / exit speed | 9.0 s / 320 px/s | `engage_seconds` / `exit_speed` |
| Assault side lane, off the vertical axis | 30°–75° | `side_lane_min_deg` / `side_lane_max_deg` |
| Open Space patrol ring radius, redrawn ± jitter every leg | 160 ± 40 px | `idle_radius` / `idle_radius_jitter` |
| Open Space patrol ring angular speed, redrawn ± jitter every leg | 0.5 ± 0.2 rad/s | `idle_speed` / `idle_speed_jitter` |
| Idle brake hold / idle boost length and speed | 0.6 s / 0.4 s at 1.8 × the leg's tangential speed | `IDLE_BOOST_SECONDS`, `IDLE_BOOST_MULT` in `razor_drone_brain.gd` |
| Perceive / lose radius (`lose_radius` must exceed `perceive_radius`) | 450 / 700 px | `perceive_radius` / `lose_radius` |
| Notice time (NOTICING beat) | 0.35 s | `notice_time` |
| Rear-strike window after a boost ends | 4.0 s | `RAZOR_BLIND_WINDOW` in `razor_drone_brain.gd` |
| Rear-strike: player speed that counts as turned back / rear sector | 60 px/s / 60° either side of the rear | `TURN_BACK_MIN_SPEED` / `REAR_SECTOR_DEG` in `razor_drone_brain.gd` |
| Route pulse: count / spread | 3 / 12° | `PULSE_COUNT` / `PULSE_SPREAD_DEG` in `razor_drone_route_actions.gd` |
| Route white before red | 0.15 s | `RouteDash.COMMIT_LIGHT_SECONDS` ([attack warnings](../../../../docs/game/systems/attack_warnings.md#stats)) |
| Hurtbox | circle, radius 18 px | `razor_drone.tscn` (its own shape) |
| Body and contact | circle, radius 12.5 px (the shared 10 px shape × 1.25) | `razor_drone.tscn` |
| Sprite | 48 × 48 canvas, drawn 40 × 46 (size class 40–56): two crescent blades with a pale-cyan edge round a slim dark gunmetal body with two red dots, steel rim; strict top-down, nose-up | `assault/assets/sprites/enemies/razor_drone.png`, `sprite_forward_angle = -PI/2` |
| Still wreck contact (its hurtbox reaches it) | 10, once | [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) |
| Hazard profile: avoidance / margin / resistance | 1.0 / 16 px / 0.0 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Wreck chance / size | 0 / 0 (it leaves none) | `wreck_chance`, `wreck_size` |
| Threat cost | 2 | `threat_cost` |

Points are on [scoring](../../../../docs/game/systems/scoring.md#base-points).

### Per level

The shipped values are Normal; the others are what the difficulty maps produce from them (judgement values, not play-tested).

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Wind-up (s) | 0.65 | 0.5 | 0.425 | 0.4 | `windup_seconds` |
| Dash aim prediction (s) | 0.12 | 0.2 | 0.24 | 0.24 | `dash_prediction_time` |
| Pulse aim error | 0.0 | 0.0 | 0.15 | 0.15 | `pulse_accuracy` |
| Notice time (s) | 0.49 | 0.35 | 0.28 | 0.245 | `notice_time` |
| Feint odds | 0.15 | 0.35 | 0.45 | 0.6 | `fake_chance` |
| Reversal odds | 0.2 | 0.35 | 0.45 | 0.5 | `reverse_chance` |

`fake_chance` and `reverse_chance` are absolute per-level values (`DIFFICULTY_VALUES` in `razor_drone_config.gd`); the others are factors of the shipped value. Gate: `tests/integration/test_difficulty_small_craft.gd`.

## Implementation

### Scene

`RazorDrone` root (a `BaseEnemy`, `razor_drone.tscn`: a `CharacterBody2D`), `Sprite2D`, a body circle, a `HurtBox` of its own wider circle, `Health`, `HitFlashAnimationPlayer`, `EnemyMover`, `Brain` (`RazorDroneBrain`), `ContactHitBox`, `ContactProfile` (RAMMING), `StateLight`, `BulletPool` (4 × `rounds/pulse_round.tscn`, the magenta-red Pulse Round) and `AttackController`. `razor_drone.gd` copies the config (`razor_drone_config.tres`, `RazorDroneConfig`) onto the mover, the pattern and the brain's matching exports in `_ready()`, and routes `contact_made` to the brain; it has no `_physics_process`. `RazorDroneBrain` decides, and the sibling `EnemyMover` moves the drone through `BaseEnemy`'s shared tick. The corridor is **on** (`constraint_mode = AUTO`). In Assault it keeps to the corridor and its orbit centre is clamped into `inner_rect()` shrunk by `orbit_radius`.

- **Hurtbox and body.** The hurtbox is a circle of radius **18 px** (its own shape), so a shot at a wing counts: a player bullet's centre hits within 20.36 px of the drone's. The body and contact circle is radius **12.5 px** (the shared shape, 10 × 1.25): what it takes to be rammed, dodged or blocked is unchanged. It is the one ship whose hurtbox is wider than its body, so flown into a **still** wreck it takes the wreck's contact damage (10) once ([global hazards](../../../../docs/architecture/modules/global_hazards.md)).
- **Contact.** A scene-authored `ContactProfile` in **RAMMING** mode. The `ContactHitBox` (damage = `collision_damage`) is live **only during DASH**, and touching it at any other time deals 0. A registered touch marks the dash as a hit; it does **not** kill the drone. Armour and contact rules: [health and armour](../../../../docs/game/systems/health_and_armour.md).
- **Telegraph.** A `StateLight` at the nose: CHARGING (yellow) during both wind-ups; COMMIT (white) only in the 0.12 s before a real dash, from the tick its aim freezes (a feint never shows white); ARMED (red) while dashing; OFF otherwise, including during the feint's lunge and brake. On a route a `RouteFollower` suspends the brain (`BaseEnemy.suspend_ai()`, which arms the RAMMING profile and shows the light red).
- **Assault exit.** An `EngagementBudget` of `engage_seconds` (9 s). Expiry waits for any boost to end, then the drone goes to DISENGAGE: it releases the corridor, seeks the nearest edge of `projectile_world_rect()`, and is freed once strictly outside it, which counts as an escape. Open Space never disengages.

### Brain and phases

```text
ENTER ──≤ orbit_radius──▶ ORBIT ◀──────────────────────────────────────────────┐
                            │ window (1–2 s) ends → roll                          │
          ┌─────────────────┼──────────────────────┐                              │
     reverse_chance    fake_chance             otherwise                          │
          ▼                 ▼                      │                              │
       REVERSE        FEINT_WINDUP (0.75 s)        │                              │
     (ω ramps through  → FEINT_LUNGE (70 px        │                              │
      0, 0.25 s)          beside the player)       │                              │
          │            → FEINT_BRAKE (< 40 px/s)   │                              │
          ▼                 │ flip orbit_dir       ▼                              │
        ORBIT               └──────────────▶ WINDUP (0.5 s yellow, 0.12 s white)  │
                                                   ▼                              │
                                             DASH (armed, red)                    │
                                                   ▼                              │
                                             OVERSHOOT (pulse if missed; turn_toward curve)
                                                   ▼                              │
                                             RETURN (arrive on ring) ─────────────┘
Assault only: any phase ──budget expired, not boosting──▶ DISENGAGE ──outside world rect──▶ freed

Open Space only, cold start:
IDLE_ORBIT ──2-4s leg ends, roll──▶ IDLE_BRAKE / IDLE_REVERSE / IDLE_BOOST ──▶ IDLE_ORBIT (fresh leg)
   │
   ├──perceives (perceive_radius)──▶ NOTICING ──notice_time──▶ ENTER (current velocity)
   ▲                                                                  │
   └──arrives at patrol_anchor──────────── RETURNING ◀──beyond lose_radius (never mid-DASH)──┘
```

Phases are an `enum` in `razor_drone_brain.gd` (there is no `states/` folder); the enum is append-only (ENTER, ORBIT and DASH hold the first three values, the rest follow). `phase_changed(new_phase: int)` fires on every transition, and `enter_phase()` is the one transition path (and the test seam). `force_next_choice(&"real" | &"fake" | &"reverse")` forces the next combat roll; `force_next_idle_leg(&"brake" | &"reverse" | &"boost")` forces the next idle-leg roll.

- **ORBIT:** `Steering.orbit` round `orbit_centre` at `orbit_correct_speed` 260, which is at least `orbit_speed × orbit_radius`, so it holds about 119 px. It re-anchors where it arrives (never on the far side).
  - A reversal is barred from its end until the next attack begins.
  - **Side lane (Assault only):** an attack starts only when the point the *real* dash will start from is 30°–75° off the vertical axis about the player, with a 3° inner margin. That point is the WINDUP hold point for a real attack, or the predicted far-side stop for a feint; the lunge side is chosen so it lands in a lane. Otherwise ORBIT waits, for at most 2 s.
- **FEINT:** the lunge aims `feint_clearance_px` beside the player, so the closest approach is about 62 px against a 44 px hull + player hurtbox. It sweeps about 128° round (measured from the lunge start), brakes, flips `orbit_dir`, and enters WINDUP at once, with no orbit leg. The profile is never armed and the light never goes white.
- **WINDUP:** holds at its stopping point (`hold_position(…, 4, orbit_correct_speed)`). It locks the dash point on the first white tick: `TargetInfo.predicted_position(dash_prediction_time)`. It posts `BEGIN_ATTACK` on entry.
- **DASH:** `boost` for `min((distance + overshoot_px) / dash_speed, max_dash_seconds)`, facing along the velocity.
- **OVERSHOOT:** each tick requests `Steering.turn_toward(actor.velocity, to_player, 3.0 rad/s) × 200`, rebuilt from the current velocity. It turns about 145° in 1.2 s and never stops. It ends within 20° of the bearing, or after `overshoot_max_seconds`.
- **RETURN:** `arrive` back on the ring at `approach_speed`, within 20 px or after 2 s, then ORBIT with a new window.
- **IDLE_ORBIT** (Open Space only) — `Steering.orbit` around `patrol_anchor` at `idle_radius` ± `idle_radius_jitter`, angular speed `idle_speed` ± `idle_speed_jitter`, both redrawn every 2–4 s leg; re-anchors on entry (from a fresh spawn, a brake, a reversal, a boost or a return), so it never snaps to the far side of the ring. Each leg ends in one of, equally likely: IDLE_BRAKE, IDLE_REVERSE or IDLE_BOOST.
- **IDLE_BRAKE** — holds (zero velocity request) for 0.6 s, then a fresh IDLE_ORBIT leg.
- **IDLE_REVERSE** — the ring's angular speed ramps through zero to the opposite sense over `reverse_seconds` (shared with combat's REVERSE), flips `orbit_dir`, then a fresh IDLE_ORBIT leg.
- **IDLE_BOOST** — a brief boost (0.4 s) at 1.8× the leg's tangential speed along the current heading, then a fresh IDLE_ORBIT leg.
- **NOTICING** — blink the light once, `face_toward` the player for `notice_time` 0.35 s, then hand over to ENTER from the *current* velocity: no `halt()`, no `boost()`, so the mover's own accel/turn-rate caps bound the handover.
- **RETURNING** — `mover.arrive` at `patrol_anchor`; reaches IDLE_ORBIT within the ring, or NOTICING again if the player re-enters `perceive_radius` first. Never interrupts a live DASH: a contact-armed pass always finishes first. The drone drops back to patrol only beyond `lose_radius` (700 px), never before, so there is no flicker at the boundary.

**Hub idle.** Open Space only: the drone owns an `AnchorIdle` (`global/enemy_ai/anchor_idle.gd`) around an exported `patrol_anchor` (`Vector2.INF` = "unset", defaulted to the spawn position in `_start()`). Assault never builds one: `EngagementBudget.active` alone decides combat-from-spawn there. `start_engaged` is a test-only seam that makes an Open Space drone skip idle too.

### Weapons

A `BulletPool` of 4 × `rounds/pulse_round.tscn` (the Pulse Round of [rounds](../../projectiles/enemy_bullet/ROUNDS.md); its speed and damage are the drone's config, the round's own 8 s / 1400 px lifetime) and a scene-authored `AttackController` (`driven_by_brain`, `enabled = false`). After a *missed* dash (the boost ended with no `contact_made`), the brain calls `fire_now()` once at OVERSHOOT entry with an `AimedAttackPattern` built per instance in `razor_drone.gd` (`pulse_damage`, `pulse_speed`, `pulse_accuracy`). The bullet flies in the drone's container. A hit fires nothing. Who can hit whom: [projectiles](../../../../docs/game/systems/projectiles.md).

### Route actions

A route Razor Drone is flown by a `RouteFollower`, which suspends the brain. It acts only on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)), through `razor_drone_route_actions.gd` (found by the `<root script basename>_route_actions.gd` rule; the file declares no class). Actions: **dash**, **pulse**.

- `dash` is the shared `RouteDash` (`assault/scenes/systems/routes/route_dash.gd`) with `windup_seconds`, `dash_speed`, `max_dash_seconds` and `dash_prediction_time` as the lead. It locks its direction at the telegraph's end (light COMMIT for 0.15 s, then ARMED) and flies it out. A dash fires its pulse right after the flight ends (`pulse_count` param, 0 = none; an EMP-cut dash fires none).
- `pulse(count 3, spread 12 deg)` is a fixed fan from its `BulletPool` at the player (`pulse_damage`, `pulse_speed`), released only while the hull is inside the shake-free view.
- A missing or non-positive param means the config value. `describe()` is static ([code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)).

### Encounter use

In the Open Space hub the drone is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. The tether, track grace, search, leash and regroup slot are the shared rules of [encounters](../../../../docs/game/systems/encounters.md); with `tether == null` (Assault, any test that builds the brain alone) it behaves as without them. Its patrol is `razor` (one Razor Drone at 1300, whose first ring clears its 450 px sight; threat cost 2), on the hub map ([open space](../../../../docs/architecture/modules/open_space.md)); it also joins the dynamic encounters `scout` and `strike_group` ([encounters](../../../../docs/game/systems/encounters.md)).

| Message | Posts / reads | What the drone does |
|---|---|---|
| `BEGIN_ATTACK` | posts, on entering WINDUP | read by a Sniper, which settles where it stands ([squads](../../../../docs/game/systems/squads.md#what-each-message-does)) |
| boost state | reads only whether you have just stopped boosting, never the inbox | waits for your rear sector, see below |

**A player who turned back is struck from behind.** Open Space only (Assault keeps its lane rule). Within `RAZOR_BLIND_WINDOW` 4.0 s after `comms.boost_ended_at`, with the player's velocity (>= `TURN_BACK_MIN_SPEED` 60 px/s) against `comms.boost_direction`, `_try_start_attack()` accepts a pending attack only when its stop point lies within `REAR_SECTOR_DEG` 60 of the player's rear (-velocity), and otherwise waits like the Assault lane wait until the window ends, then the ordinary rule (`_waits_for_rear_sector()`). It reads channel state, never the inbox, and velocity, never the player's facing (the ship's facing follows the mouse). A WINDUP or DASH in progress is never changed. With `comms == null` the brain is bit-identical.

### Spawning

- `b.razor_drone()` ([enemy roster](../../../../docs/enemy-roster.md)). Level 1's Razors are route spawns of `level_1_layout.tscn`: brain suspended, acting on `dash` / `pulse` cues. An unrouted above-screen spawn enters through the corridor's entry rule.

### Tests

- `tests/integration/test_razor_drone.gd`: the behaviour spec, most cases in both harnesses.
- `tests/integration/test_enemy_dual_mode.gd`: the Razor cases in both modes.
- `tests/integration/test_route_actions_dash.gd`: the `dash` and `pulse` cues.
- `tests/integration/test_mode_compatibility.gd`, `test_encounter_lifecycle_brains.gd`, `test_encounter_dynamic.gd`: the same brain under the corridor, the tether, the dynamic encounters.
- `tests/integration/test_difficulty_small_craft.gd`: the difficulty maps.

### Files

```text
razor_drone/
├── ENEMY.md                ← this file
├── razor_drone.tscn        ← CharacterBody2D + EnemyMover + Brain + ContactProfile (RAMMING) + StateLight
│                             + BulletPool + AttackController
├── razor_drone.gd          ← config copy, per-instance pulse pattern, contact_made → brain
├── razor_drone_brain.gd    ← the phase machine (EnemyBrain)
├── razor_drone_route_actions.gd ← the `dash` and `pulse` cues
└── razor_drone_config.gd / .tres
```
