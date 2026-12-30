# Swarm Drone — small explosive rammer

**Status:** Implemented

The Swarm Drone is a cheap contact drone: it corkscrews in, spirals close, winds up where you can see it, rams the point you are heading for, and on a miss curves round for exactly one more pass. A yellow light means a lunge is coming and a white flash then red means it has locked on, so dodge the lunge and again the second pass; it is harmless to touch unless its red light is on.

**Concepts:** [squads](../../../../docs/game/systems/squads.md) · [encounters](../../../../docs/game/systems/encounters.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The Swarm Drone fights in passes. It corkscrews toward you, closes to a ring round you, holds still to wind up, lunges at where you are going and then, if it missed, curves back for one more wind-up and lunge. In Assault it leaves the corridor after a few seconds; in Open Space it stays for as long as you are near.

- **The lunge.** It aims at where you will be a moment from now, further ahead the further away you are, and it freezes that aim for the last part of the wind-up. A touch while it is armed hurts you and blows the drone up with a small blast. Shot down while armed, it blows up too. Touching it at any other time does nothing.
- **The second pass.** After the lunge it never stops: it turns toward you in a real curve and winds up once more. After the second pass it rejoins its squad, or in Assault it leaves.
- **Squads.** Drones fight in squads ([squads](../../../../docs/game/systems/squads.md)). Only the lead and the two flanks attack. The lead closes in and lunges first, the flanks answer its lunge once each from the two sides, and every other drone circles you on a wide ring and never attacks. A drone alone is its own lead. A role that changes in the middle of a pass takes effect after that pass, and the squad closes its attack window whenever the lead changes, so after a kill that moves the lead the flanks wait for the new lead's lunge.
- **Flocking.** Drones keep apart, drift the same way and stay together, and each steps aside from you when you come very close.
- **In the hub.** A squad drifts round one shared post on a ring, each drone at its own place on it. When any one of them notices you, all of them blink, turn their noses on you and start the ordinary approach, and nobody goes home alone: the squad returns together once all have lost you. A squad that has launched from a Carrier's hangar flies round the Carrier instead of a post and keeps to the escort rules on [squads](../../../../docs/game/systems/squads.md#waiting-as-a-group). The shared rules of waiting, leash, search and return are on [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) and [encounters](../../../../docs/game/systems/encounters.md).
- **Your boost.** A squad drone that sees you boost leads its approach further ahead of you for a few seconds, so boosting away straight does not shake it ([squads](../../../../docs/game/systems/squads.md#what-each-message-does)). One drone lunging at you tells its squad; a Sniper that hears it settles where it stands.
- **Screening its Carrier.** In Open Space a drone launched from a Carrier's port hangar does not attack at first. It places itself between the Carrier and you and takes your fire for a while, a shield made of bodies, and only then attacks. How it works is under [Screening its Carrier](#screening-its-carrier).

### Telegraphs

The light is yellow while it winds up, white for the first moment of the lunge, from the instant its aim freezes, and red for the rest of the lunge and while it is armed ([attack warnings](../../../../docs/game/systems/attack_warnings.md#colours)). It is off otherwise, and off while the drone screens a Carrier, because it is not attacking and its contact is harmless. An EMP in the white moment drops the light to red. On a drawn route a drone is armed and red from the start until a dash cue changes it.

### Counterplay

Dodge the lunge sideways when the light turns white: the aim is frozen from then, so it cannot follow. Then dodge the second pass, which comes from the side it curved round to. In a squad, watch the flanks: they lunge only after the lead has. Shoot it before it winds up (it dies in one or two hits) but not while it is armed and near you, because the blast reaches you. Boosting away makes it lead you further, so turn across its line instead.

### Assault and Open Space

- **Open Space:** a squad idles round its post, notices you as a group, fights until you are far away, then goes home together. A drone out of a Carrier's hangar screens the Carrier first. It has no camera, so a lunge can start from outside the view with no warning.
- **Assault:** a drone that flies a drawn route has its brain suspended, is armed and red, and lunges only on a dash cue ([enemy routes](../../../../docs/game/systems/enemy_routes.md)). A drone with no route (a Space Fortress hangar drone, or a spawn that owns its motion) keeps to the corridor, starts a lunge only with time left to finish it so a yellow light is always followed by a lunge, and leaves after a few seconds. The Carrier screen never happens in Assault.

### Difficulty

The level changes how long the wind-up lasts, how far ahead of you the lunge is aimed, how far ahead it leads you after your boost, and how long it takes to notice you. Its hull, damage, speeds, radii and the times it stays in Assault never move, and a drone on a route plays as Normal. How long it screens a Carrier is the Carrier's setting. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

> The numbers of the per-level table are judgement values and were not play-tested.

## Design checklist

**Combat verb:** Can you dodge the lunge twice?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A four-prong caltrop with a blue edge light and red stripe, drawn 26 × 26 (class 24–36 px, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | A 200 px ring before the lunge (`flank_distance` 200); REARs wait on 260 px (`rear_orbit_radius`). |
| 3 | Movement signature? | Corkscrew in (`corkscrew_amplitude` 120), spiral close, stop, lunge, curve back once (`EnemyMover`, `test_swarm_drone.gd`). Out of a Carrier's hangar it first holds the line between the Carrier and you (`test_carrier_hangars.gd`). |
| 4 | How does it attack? | Rams: a `ContactProfile` EXPLOSIVE, 30 contact (`collision_damage`) plus a 15 blast within 48 px (`blast_radius`). No projectiles. |
| 5 | Player approaches from behind? | No facing rule: the lunge aims at where the player is going; it evades a player within 90 px (`evade_radius`). |
| 6 | Player boosts away? | In the hub a squad drone reads `PLAYER_BOOSTING` and leads it for 3 s in APPROACH (`SwarmDroneBrain._read_comms()`); it drops the chase beyond `lose_radius` 620. |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: the corridor constraint keeps it on screen until it disengages at `engage_seconds` 5.5. |
| 8 | Retreat or reposition? | After a miss it curves round (`overshoot_turn_rate` 2.4) for one more pass (`second_passes` 1); in Assault it then leaves. |
| 9 | Distinct telegraph? | `StateLight` yellow for `windup_seconds` 0.4, white as the burst's direction freezes, red 0.12 s later (`test_swarm_drone.gd`). |
| 10 | Does killing it change the encounter? | Yes: a fallen LEAD hands the lead to the next drone, and a kill while armed detonates it (`test_the_lead_freed_mid_burst_hands_over_and_the_flank_is_refilled`, `test_an_armed_drone_shot_within_blast_radius_hurts_the_player_by_blast_damage` in `test_swarm_drone.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: `TargetInfo` and a world-space `patrol_anchor` (`test_patrol_anchor_defaults_to_the_spawn_position` in `test_swarm_drone.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain under the corridor (`test_mode_compatibility.gd`); on a route a `dash` cue (`swarm_drone_route_actions.gd`, `test_route_actions_dash.gd`). The Carrier screen is Open Space only (`test_assault_drones_never_guard`). |
| 13 | Does its sprite communicate its state? | Only the `StateLight` (yellow, white, red; off while it screens a Carrier); the sprite itself does not change. |
| 14 | Armour, shields, weak points? | None: `max_health` 30, one `HurtBox`. |
| 15 | Works alone? | Yes: a lone drone is its own LEAD (`test_a_sole_squad_member_claims_releases_and_keeps_its_lead` in `test_swarm_drone.gd`). |
| 16 | Better combined with? | Its own squad: two FLANKs follow the LEAD (`flank_angle_deg` 70, `test_flanks_wind_up_only_after_the_leads_burst` in `test_swarm_drone.gd`), and the dynamic encounters `swarm_sniper` and `gunship_swarm` (`test_encounter_dynamic.gd`), and a Carrier it screens (`test_carrier_hangars.gd`). |
| 17 | Deterministic tests? | `test_swarm_drone.gd`, `test_route_actions_dash.gd`, `test_mode_compatibility.gd`, the screen rows of `test_carrier_hangars.gd`. |

**Known gaps:** state shows on the light only, never the hull (accepted: a 26 px drone); no rule for a player behind it (accepted: the lunge aims at the predicted point from any side); the hull never looks damaged (accepted: under 40 HP it dies in one or two hits, so it does not smoke). An Open Space attack can start outside the view with no warning (accepted: there is no off-screen marker). A drone screening its Carrier shows no light (on purpose: it is not attacking and its contact is unarmed). A guarding LEAD opens no attack window, so a squad mate that already left the screen holds its flank until the lead's guard ends; nothing in the screen was play-tested.

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | 30 | `max_health` |
| Contact damage (only while armed) | 30 | `collision_damage` |
| Blast radius / damage (on contact, or when shot while armed) | 48 px / 15 | `blast_radius` / `blast_damage` |
| Cruise and overshoot speed | 220 px/s | `max_speed` |
| Burst speed / burst length | 480 px/s / 0.45 s | `burst_speed` / `burst_seconds` |
| Exit speed (Assault) | 320 px/s | `exit_speed` |
| Acceleration / braking | 600 / 900 px/s² (braking high enough for the overshoot to curve at least 60°) | `acceleration` / `braking` |
| Turn cap | 10 rad/s | `max_turn_rate` |
| Approach swing (a corkscrew) | 120 px/s at 0.6 Hz, about 32 px wide | `corkscrew_amplitude` / `corkscrew_frequency` |
| Wind-up (yellow light) | 0.4 s | `windup_seconds` |
| White before red in a lunge | 0.12 s | `BURST_COMMIT_LIGHT` in `swarm_drone_brain.gd` |
| Lunge aim prediction, clamped | 0.4–0.8 s | `lead_time_min` / `lead_time_max` |
| Boost lead (how far ahead of a boosting player it aims) | 0.6 s | `boost_lead` |
| How long a boost message is read | 3.0 s of channel time | `BOOST_REACT_SECONDS` in `swarm_drone_brain.gd` |
| Miss curve: length / turn rate / extra passes | 0.8 s / 2.4 rad/s / 1 | `overshoot_seconds` / `overshoot_turn_rate` / `second_passes` |
| Assault stay (every phase but a REAR waiting) | 5.5 s | `engage_seconds` |
| Assault stay of a REAR in APPROACH or FORM | 5.5 s (at most `engage_seconds`) | `rear_engage_seconds` |
| Time a lunge needs before the budget ends | wind-up + burst + shedding the excess speed + 0.15 s (1.289 s at Normal) | `ATTACK_GATE_MARGIN` in `swarm_drone_brain.gd` |
| Edge it seeks when it leaves | 64 px past the nearest edge of the projectile world rectangle | `EXIT_OVERSHOOT` in `swarm_drone_brain.gd` |
| LEAD's CLOSE_IN ring: shrink speed / anchor speed / longest | 120 px/s / 130 px/s / 2.5 s | `CLOSE_IN_SHRINK_SPEED`, `CLOSE_IN_TANGENT_SPEED`, `CLOSE_IN_MAX_SECONDS` in `swarm_drone_brain.gd` |
| REAR ring radius / speed | 260 px / 0.55 rad/s | `rear_orbit_radius` / `rear_orbit_speed` |
| REAR ring phase offset | up to ±0.35 rad, drawn from `rng` | `MAX_PHASE_OFFSET` in `swarm_drone_brain.gd` |
| APPROACH hands over / falls back from the ring | radius + 100 (360 px) / radius + 200 (460 px) | `APPROACH_EXIT_MARGIN` / `APPROACH_REENTER_MARGIN` in `swarm_drone_brain.gd` |
| FLANK slot distance / angle (also the LEAD's ring) | 200 px / ±70° off the heading | `flank_distance` / `flank_angle_deg` |
| Flocking: separation radius / nudge cap / evade radius | 30 px / 0.35 × `max_speed` (0 = off) / 90 px | `separation_radius` / `flock_nudge_cap` / `evade_radius` |
| Perceive / lose radius | 380 / 620 px | `perceive_radius` / `lose_radius` |
| Notice time (NOTICING beat) | 0.35 s | `notice_time` |
| Hub patrol ring radius / speed | 140 px / 0.6 rad/s | `idle_radius` / `idle_speed` |
| Carrier hangar child's escort radius | 220 px | `escort_radius` |
| Screen: distance from the Carrier / spacing across the line / break radius | 230 px / 28 px / 200 px | `GUARD_DISTANCE`, `GUARD_SPACING`, `GUARD_BREAK_RADIUS` in `swarm_drone_brain.gd` |
| Route dash: telegraph / speed / flight / lead | 0.3 s / 520 px/s / 1.6 s / 0.4 s | `route_dash_telegraph`, `route_dash_speed`, `route_dash_seconds`, `route_dash_lead` |
| White before red on a route dash | 0.15 s | `RouteDash.COMMIT_LIGHT_SECONDS` ([attack warnings](../../../../docs/game/systems/attack_warnings.md#stats)) |
| Hurtbox, body and contact circle | radius 13 px | `swarm_drone.tscn` |
| Sprite | 32 × 32, dedicated top-down art (four-prong caltrop, dark hull, blue edge highlight, red and maroon faction stripe) | `assault/assets/sprites/enemies/swarm_drone.png` |
| Hazard profile: avoidance / margin / resistance | 1.0 / 12 px / 0.0 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Wreck chance / size | 0 / 0 (it leaves none) | `wreck_chance`, `wreck_size` |
| Threat cost | 1 | `threat_cost` |

Points are on [scoring](../../../../docs/game/systems/scoring.md#base-points).

### Per level

The shipped values are Normal; the others are what the difficulty maps produce from them (judgement values, not play-tested).

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Wind-up (s) | 0.52 | 0.4 | 0.34 | 0.32 | `windup_seconds` |
| Lunge prediction (s) | 0.24–0.48 | 0.4–0.8 | 0.48–0.96 | 0.48–0.96 | `lead_time_min`, `lead_time_max` |
| Boost lead (s) | 0.36 | 0.6 | 0.72 | 0.72 | `boost_lead` |
| Notice time (s) | 0.49 | 0.35 | 0.28 | 0.245 | `notice_time` |

Health, damage, speeds, radii and the engagement deadlines never move. How long it screens a Carrier is the Carrier's setting, on [the Carrier's page](../carrier/ENEMY.md). Gate: `test_difficulty_small_craft.gd`.

## Implementation

### Scene

`SwarmDrone` root (a `BaseEnemy`, `swarm_drone.tscn`), `Sprite2D`, one shared circle (body, `HurtBox` and `ContactHitBox`), `Health`, `HitFlashAnimationPlayer`, `ContactProfile` (EXPLOSIVE, with its `ContactBlast`), `EnemyMover` (`constraint_mode = AUTO`: the Assault corridor applies, Open Space has none), `Brain` (`SwarmDroneBrain`) and `StateLight`. The brain requests, the sibling `EnemyMover` moves, through `BaseEnemy`'s shared tick; `swarm_drone.gd` defines no `_physics_process`. It copies the config (`swarm_drone_config.tres`, `SwarmDroneConfig`) onto the health, contact hitbox, contact profile, mover and brain in `_ready()` (the `.tres` wins), so `boost_lead` on the brain is the scaled config value; `SWARM_BOOST_LEAD` 0.6 is only the brain's Normal default.

The `ContactHitBox` is live only while armed (BURST, or for as long as a route flies it). A touch deals `collision_damage`, detonates a `ContactBlast` and kills the drone; shot down while armed it also detonates. The damage is authored on the node and re-applied from the config ([contact damage](../../../../docs/architecture/modules/assault.md)). A contact death is scored as a kill (`was_killed`); leaving the arena in Assault is an escape. Armour and contact rules: [health and armour](../../../../docs/game/systems/health_and_armour.md).

`StateLight`: yellow (CHARGING) in WINDUP; white (COMMIT) as the BURST starts, the tick its direction freezes, and red (ARMED) from `BURST_COMMIT_LIGHT` 0.12 s on (an EMP in the white drops it to red); red on a route until a `dash` cue changes it; off otherwise.

### Brain and phases

`SwarmDroneBrain` extends `EnemyBrain`. Phases are an `enum` in `swarm_drone_brain.gd` (no `states/` folder); every transition goes through `enter_phase()` and emits `phase_changed(new_phase)`. The enum is append-only: GUARD, the screen phase, came last.

```text
            ┌─ LEAD ──▶ CLOSE_IN ──on the 200 px ring (or 2.5 s)──┐
APPROACH ≤360 px                                                  ▼
            └─ other ─▶ FORM ──FLANK: window open, not answered──▶ WINDUP ──0.4 s──▶ BURST
                         ▲  (REAR never leaves FORM to attack)       ▲               │ boost ends
                         │                                           │ passes_left,  ▼
   >460 px back to APPROACH from CLOSE_IN / FORM / REJOIN            │ same role   OVERSHOOT (0.8 s curve)
                         └──── REJOIN (→ CLOSE_IN if LEAD) ◀── no passes left / role changed

 any phase but BURST ──budget expired (Assault only)──▶ DISENGAGE ──outside world rect──▶ freed
 (a REAR in APPROACH/FORM expires at rear_engage_seconds; everyone else at engage_seconds)

 Open Space only, cold start:
 IDLE ──perceives (or a squad mate does)──▶ NOTICING ──notice_time──▶ APPROACH (current velocity)
   ▲                                                                        │
   └──arrives at patrol_anchor────────────────── RETURNING ◀──beyond lose_radius, nobody engaged──┘
      (any phase but BURST)

 Open Space only, out of a Carrier's hangar:
 launch ──guard()──▶ GUARD ──6 s / hurt / player within 200 px / host wants none──▶ APPROACH
```

- **APPROACH** — `Steering.corkscrew` at the player, phase drawn from `rng`.
- **CLOSE_IN** (LEAD only) — `Steering.spiral` on a ring shrinking at 120 px/s to `flank_distance` 200 px, anchor moving 130 px/s.
- **WINDUP** — hold at the stopping point, face the prediction `clamp(dist / 480, 0.4, 0.8)` s ahead (re-evaluated every tick, locked on the last). Entered only if the Assault budget has at least 1.29 s left (`can_start_attack()`), so a burst never straddles the exit. A LEAD posts `BEGIN_ATTACK` here.
- **BURST** — `mover.boost()` at 480 px/s for 0.45 s, armed.
- **OVERSHOOT** — each tick `Steering.turn_toward(current velocity, player, 2.4 rad/s)` × 220: a real curve (about 76° over 0.8 s), never stopping. Then one more WINDUP (`second_passes` 1), then REJOIN.
- **FORM** — by role: a FLANK holds its slot (and answers the window), a REAR circles the ring. A LEAD in FORM goes to CLOSE_IN; a non-LEAD in CLOSE_IN goes to FORM.
- **REJOIN** — resets the passes; after a pass made as LEAD by a drone that still leads, hands the lead on (only with a mate; a sole member closes its own window instead). Then CLOSE_IN (LEAD) or FORM.
- **DISENGAGE** (Assault) — after `engage_seconds` 5.5: release the corridor, seek 64 px past the nearest edge of `projectile_world_rect()`, free once strictly outside it.
- **Routes** — a `RouteFollower` suspends the brain (`on_suspended()`); the contact profile is armed and the light red.
- **IDLE** (Open Space only) — `Steering.orbit` around `patrol_anchor` at `idle_radius` 140 px.
- **NOTICING** — blink the light once, `face_toward` the player for `notice_time` 0.35 s.
- **RETURNING** — `mover.arrive` at `patrol_anchor`; reaches IDLE within the ring, or NOTICING again if the player re-enters `perceive_radius` first.
- **GUARD** (Open Space, a launcher's order) — see [Screening its Carrier](#screening-its-carrier).

**Squad roles.** `squad` (a `SquadController`) may be set before `add_child`; the drone joins it in `_ready()` and reads `role_of(self)` every tick (never cached: the board recomputes on every join and leave). Without a squad it is a squad of one and its own LEAD.

- **LEAD** — CLOSE_IN, then rams. Its BURST opens `squad.attack_window_open`; its REJOIN `release_lead()`s (with a mate), so the closest mate leads next and it drops to REAR.
- **FLANK_LEFT / FLANK_RIGHT** — hold a `formation_slot` 200 px from the player at ±70° off its heading (right = clockwise in y-down). Each answers an open window **once** with its own WINDUP → the pincer. Side claims keep two attackers off the same sector and offset each aim by a hull width toward it.
- **REAR** — circles on the 260 px ring (0.55 rad/s), evenly spaced by `rear_index`, plus its own `phase_offset` (±0.35 rad, from `rng`). Never attacks. The ring angle lives on the board (`rear_ring_angle`, advanced by rear 0 only) and is never reset, so a drone that becomes REAR later may cross the ring to its slot. In Assault the ring centre is kept inside the corridor.
- A role change during WINDUP/BURST/OVERSHOOT takes effect after that pass. The board closes the window whenever the lead changes (death, hand-over, a closer join), so after a kill that moves the lead the flanks wait for the new lead's burst — expected, not a bug.
- Flocking (separation/alignment/cohesion) + an evade within 90 px of the player, as one nudge capped at 0.35 × `max_speed`, in APPROACH / CLOSE_IN / FORM / IDLE / RETURNING.

**Hub idle.** Open Space only, a squad-wide patrol handover on top of the ram cycle: each drone owns an `AnchorIdle` (`global/enemy_ai/anchor_idle.gd`) around an exported `patrol_anchor` (`Vector2.INF` = "unset", defaulted to the spawn position in `_start()`; a real squad spawner sets the SAME anchor on every member before `add_child`, so they share one ring). Assault never builds one: `EngagementBudget.active` alone decides combat-from-spawn there. `start_engaged` is a test-only seam that makes an Open Space drone skip idle too.

- **IDLE** — a slow ring orbit (`idle_radius` 140 px, `idle_speed` 0.6 rad/s) around `patrol_anchor`, angle = `phase_offset + join_index × TAU / squad_size + idle_speed × t`, plus the flocking nudge. `SquadController.member_index()` / `member_count()` give the whole-squad join order (unlike `rear_index()` / `rear_count()`, which only count REARs).
- A member that perceives the player (`perceive_radius` 380 px) calls `squad.set_engaged(self, true)` and enters **NOTICING**: the light blinks once, it faces the player for `notice_time` (0.35 s), then hands over to APPROACH from its *current* velocity — no `halt()`, no `boost()`, so the mover's own accel/turn-rate caps bound the handover.
- Any member in IDLE/RETURNING that sees `squad.is_engaged()` calls `force_notice()` too, so the whole squad is out of IDLE within one physics tick of the first perceiver. While any member is engaged, every member's `hold_combat` stays true, so nobody returns alone; a member drops its own `engaged` flag once it is beyond `lose_radius` (620 px) of the player, and once none are engaged, hold_combat clears and every member enters **RETURNING** (`arrive` at `patrol_anchor`) together, reaching IDLE once within the ring.

#### Screening its Carrier

A Carrier's port hangar drones shield it from your fire before they attack. `guard(host, seconds)` is called on the drone by `CarrierHangars` as it comes out, only while `Carrier.guard_wanted()` (Open Space, the Carrier in SCREEN with its missile bank not yet armed). The seconds are the Carrier's `guard_seconds` ([the Carrier's page](../carrier/ENEMY.md#stats)). The brain asks its host `guard_wanted()` and `guard_index(child)` duck-typed and names no Carrier class. A drone nobody told to guard behaves exactly as before.

- **Where:** on the line from the host's centre to the player, `GUARD_DISTANCE` 230 px out, facing the player. Across the line, by its place among the drones guarding now: 0, +28, −28, +56 ... px (`GUARD_SPACING`). The hurtbox radius is 13, so the first covers the line itself and neighbours leave no gap a bullet fits; when the first dies the next closes the centre. The launch boost runs first, then `mover.arrive` at `max_speed`.
- **It is a shield made of bodies:** no nudge, no attack, no squad window, contact unarmed, light off. A player bullet that meets it is spent on it.
- **Enemy rockets do not go round it:** a Missile Corvette rocket led into a guarding drone hurts it (`test_escort_bait.gd`).
- **Ends, for that drone alone:** `seconds` after the launch, on any health lost, with the player within `GUARD_BREAK_RADIUS` 200 px of it, or with the host gone or wanting no guard. Then APPROACH and the ordinary attack.
- While it lasts `AnchorIdle.hold_combat` is true and the idle's answer moves no phase (a drone at its carrier is often farther from the player than its `lose_radius`); leaving hands both back.
- With the player closer to the Carrier than about 510 px there is almost no screen: the launch boost carries the drone inside 200 px of them.
- Gate: the screen rows of `tests/integration/test_carrier_hangars.gd`.

### Weapons

None: the Swarm Drone fires nothing. Its only weapon is the explosive contact described under *Scene*.

### Route actions

A route Swarm Drone is flown by a `RouteFollower`, which suspends the brain (`on_suspended()` only lights it ARMED and leaves the squad). It acts only on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)), through `swarm_drone_route_actions.gd` (found by the `<root script basename>_route_actions.gd` rule; the file declares no class). Action: **dash**.

- `dash(telegraph, speed, seconds, lead)`, the shared `RouteDash` (`assault/scenes/systems/routes/route_dash.gd`) with the drone's own numbers: 0.3 s, 520 px/s, 1.6 s, lead 0.4 s (config group *Route dash*, judgement values). The drone keeps its route and turns toward the aim at the follower's `face_turn_rate` during the telegraph (CHARGING). It then **locks** (light COMMIT for 0.15 s, then ARMED) `dir = (aim_point(lead) - position).normalized()` and flies straight along it for `seconds`, whatever the player does after, then hands back to the follower's end rule along `dir` (`finish_route(dir, speed)`); no later cue fires.
- A missing or non-positive param means the config value; an EMP before the lock drops the dash, after the lock it hands back at once. `describe()` is static and shows the shipped `.tres` ([code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)).

### Encounter use

In the Open Space hub the drone is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. The tether, track grace, search, leash and regroup slot are the shared rules of [encounters](../../../../docs/game/systems/encounters.md); with `tether == null` (Assault, any test that builds the brain alone) it behaves as without them. Its patrol is `swarm` (4 Swarm Drones, threat cost 1 each), on the hub map ([open space](../../../../docs/architecture/modules/open_space.md)); it also joins the dynamic encounters `scout`, `convoy`, `carrier_escort`, `strike_group`, `swarm_sniper` and `gunship_swarm` ([encounters](../../../../docs/game/systems/encounters.md)).

| Message | Posts / reads | What the drone does |
|---|---|---|
| `BEGIN_ATTACK` | posts, when a LEAD (or a lone drone) enters WINDUP | a Sniper that hears it settles where it stands ([squads](../../../../docs/game/systems/squads.md#what-each-message-does)) |
| `PLAYER_BOOSTING` | reads, every tick in every phase | see *Boost reaction* below |

**Boost reaction.** Open Space only; with `comms == null` (Assault, a scene-placed drone) the brain is bit-identical. `_read_comms()` drains the inbox every tick in every phase and records the `posted_at` of the newest `PLAYER_BOOSTING` message: the window is about the player's boost, not the drone's phase, so a drone that read it in CLOSE_IN and drops to APPROACH inside the window still leads. For `BOOST_REACT_SECONDS` 3.0 s of channel time after the message, a drone in **APPROACH** centres its corkscrew on `target.predicted_position(boost_lead)` instead of `target.position`; `boost_lead` is the brain's exported value, copied from the (difficulty-scaled) config. `approach_aim` holds the aim used this tick (read by tests). The APPROACH exit test, CLOSE_IN, FORM, WINDUP and BURST are unchanged. One `note_reaction` per window per drone.

**Carrier hangar child idle.** A hub Swarm Drone keeps its own signature idle (the shared ring + flocking). **A Carrier's hangar child** (`idle_host` set by the director's `_adopt()`) instead follows the carrier at the top of its tick (`follow_idle_host()`) and, in IDLE, circles it on **ESCORT** (`escort_radius` 220 from the config, copied to the brain; slot = its squad's `member_index()`; flocking nudges still on top) with a dock leg every 3-5 laps into a live hangar's `Mouth`, one child per carrier at a time. Nothing is freed and no cap or launch count changes; after the carrier's death it circles the last position. Gate `tests/integration/test_idle_escort.gd`. Nothing in it was play-tested.

### Spawning

- `b.drone()` (`WaveBuilder.DRONE`). Level 1's drones are route spawns of `level_1_layout.tscn`: each flies a drawn route with its brain suspended and lunges only on a `dash` cue. The brain above flies it in the Open Space hub, and in Assault for a spawn with no route (an `OWN`-motion spawn, a Space Fortress hangar drone). Formations are one squad; loose lines in one wave share `.squad(&"w<n>")`.

### Tests

- `tests/integration/test_swarm_drone.gd`: the dual-mode behaviour spec (roles, the pincer, hand-over, blast, idle, the patrol anchor).
- `tests/integration/test_carrier_hangars.gd`: the screen rows, and `test_escort_bait.gd`: a rocket against a guarding drone.
- `tests/integration/test_route_actions_dash.gd`: the `dash` cue; `test_mode_compatibility.gd`: the same brain under the corridor.
- `tests/integration/test_idle_escort.gd`, `test_encounter_lifecycle_brains.gd`, `test_encounter_dynamic.gd`: the hangar child's escort, the tether, the dynamic encounters.
- `tests/integration/test_difficulty_small_craft.gd`: the difficulty maps.
- The contact-damage, contact-geometry, hurtbox-geometry, config-isolation, sprite-transparency and single-writer gates also cover it.

### Files

```text
swarm_drone/
├── ENEMY.md                      ← this file
├── swarm_drone.tscn
├── swarm_drone.gd                (SwarmDrone extends BaseEnemy)
├── swarm_drone_brain.gd          (SwarmDroneBrain extends EnemyBrain)
├── swarm_drone_route_actions.gd  (the `dash` cue, over RouteDash)
└── swarm_drone_config.gd / .tres
```
