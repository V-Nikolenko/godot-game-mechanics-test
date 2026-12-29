# Swarm Drone — small explosive rammer

**Role:** Cheap contact drone. Corkscrews in, spirals close, winds up visibly, rams where the player
is *going*, and on a miss curves round for exactly one more pass. Replaces the old Kamikaze Drone, and the old Open Space
PatrolDrone in the hub's ambient patrol — see "Spawn notes" below.
**Fantasy / threat:** A hornet that circles, tenses (yellow light), then lunges (a white flash, then red) — dodge
the lunge and it swings back once for a second try. Harmless to touch unless its red light is on.

---

## Stats

| Property | Value |
|---|---|
| HP | 30 |
| Damage | 30 contact (only while armed) + 15 blast within 48 px (on contact, or when shot while armed) |
| Speed | 220 cruise / 480 burst / 320 exit (Assault) |
| Sprite | `assault/assets/sprites/enemies/swarm_drone.png`, 32×32, dedicated top-down art (four-prong caltrop, dark hull, blue edge highlight, red/maroon faction stripe) |
| Scene | `swarm_drone.tscn` |
| Config | `swarm_drone_config.tres` |

---

## Behaviour & Movement

- **Movement:** brain/mover architecture. `SwarmDroneBrain` requests, the sibling `EnemyMover`
  (`constraint_mode = AUTO`: the Assault corridor applies, Open Space has none) moves, through
  `BaseEnemy`'s shared tick. `swarm_drone.gd` defines no `_physics_process`; it copies the config onto
  the health, contact hitbox, contact profile, mover and brain in `_ready()` (the `.tres` wins).
- **Attack:** no projectiles. An EXPLOSIVE `ContactProfile`: the `ContactHitBox` is live only while
  armed (BURST, or for as long as a route flies it). A touch deals `collision_damage`, detonates a
  `ContactBlast` (48 px, 15 damage) and kills the drone. Shot down while armed, it also detonates.
- **Light:** `StateLight` — yellow (CHARGING) in WINDUP; white (COMMIT) as the BURST starts, the tick its direction freezes, and
  red (ARMED) from `BURST_COMMIT_LIGHT` 0.12 s on (an EMP in the white drops it to red); red on a route until a `dash` cue
  changes it; off otherwise.
- **Death / scoring:** 10 points. A contact death is scored as a kill (`was_killed`), like the
  Kamikaze. Leaving the arena in Assault is an escape.
- **Squad:** `squad` (a `SquadController`) may be set before `add_child`; the drone joins it in
  `_ready()` and reads `role_of(self)` every tick (never cached: the board recomputes on every join
  and leave). Without a squad it is a squad of one and its own LEAD.
  - **LEAD** — CLOSE_IN, then rams. Its BURST opens `squad.attack_window_open`; its REJOIN
    `release_lead()`s (with a mate), so the closest mate leads next and it drops to REAR.
  - **FLANK_LEFT / FLANK_RIGHT** — hold a `formation_slot` 200 px from the player at ±70° off its
    heading (right = clockwise in y-down). Each answers an open window **once** with its own
    WINDUP → the pincer. Side claims keep two attackers off the same sector and offset each aim by a
    hull width toward it.
  - **REAR** — circles on the 260 px ring (0.55 rad/s), evenly spaced by `rear_index`, plus its own
    `phase_offset` (±0.35 rad, from `rng`). Never attacks. The ring angle lives on the board
    (`rear_ring_angle`, advanced by rear 0 only) and is never reset, so a drone that becomes REAR
    later may cross the ring to its slot. In Assault the ring centre is kept inside the corridor.
  - A role change during WINDUP/BURST/OVERSHOOT takes effect after that pass. The board closes the
    window whenever the lead changes (death, hand-over, a closer join), so after a kill that moves
    the lead the flanks wait for the new lead's burst — expected, not a bug.
  - Flocking (separation/alignment/cohesion) + an evade within 90 px of the player, as one nudge
    capped at 0.35 × `max_speed`, in APPROACH / CLOSE_IN / FORM / IDLE / RETURNING.
- **Hub idle (Open Space only)** — a squad-wide patrol handover, on top of the ram cycle above:
  each drone owns an `AnchorIdle` (`global/enemy_ai/anchor_idle.gd`) around an exported
  `patrol_anchor` (`Vector2.INF` = "unset", defaulted to the spawn position in `_start()`; a real
  squad spawner sets the SAME anchor on every member before `add_child`, so they share one ring).
  Assault never builds one — `EngagementBudget.active` alone decides combat-from-spawn there, and
  `start_engaged` is a test-only seam that makes an Open Space drone skip idle too, for every test
  written before this behaviour existed.
  - **IDLE** — a slow ring orbit (`idle_radius` 140 px, `idle_speed` 0.6 rad/s) around
    `patrol_anchor`, angle = `phase_offset + join_index × TAU / squad_size + idle_speed × t`, plus
    the flocking nudge. `SquadController.member_index()` / `member_count()` give the whole-squad
    join order (unlike `rear_index()` / `rear_count()`, which only count REARs).
  - A member that perceives the player (`perceive_radius` 380 px) calls
    `squad.set_engaged(self, true)` and enters **NOTICING**: the light blinks once, it faces the
    player for `notice_time` (0.35 s), then hands over to APPROACH from its *current* velocity — no
    `halt()`, no `boost()`, so the mover's own accel/turn-rate caps bound the handover.
  - Any member in IDLE/RETURNING that sees `squad.is_engaged()` calls `force_notice()` too, so the
    whole squad is out of IDLE within one physics tick of the first perceiver. While any member is
    engaged, every member's `hold_combat` stays true, so nobody returns alone; a member drops its own
    `engaged` flag once it is beyond `lose_radius` (620 px) of the player, and once none are engaged,
    hold_combat clears and every member enters **RETURNING** (`arrive` at `patrol_anchor`) together,
    reaching IDLE once within the ring.

---

## State Graph

```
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

Phases are an `enum` in `swarm_drone_brain.gd` (no `states/` folder); every transition goes through
`enter_phase()` and emits `phase_changed(new_phase)`.

- **APPROACH** — `Steering.corkscrew` at the player, phase drawn from `rng`.
- **CLOSE_IN** (LEAD only) — `Steering.spiral` on a ring shrinking at 120 px/s to `flank_distance` 200 px, anchor moving 130 px/s.
- **WINDUP** — hold at the stopping point, face the prediction `clamp(dist / 480, 0.4, 0.8)` s ahead
  (re-evaluated every tick, locked on the last). Entered only if the Assault budget has ≥ 1.29 s left,
  so a burst never straddles the exit.
- **BURST** — `mover.boost()` at 480 px/s for 0.45 s, armed.
- **OVERSHOOT** — each tick `Steering.turn_toward(current velocity, player, 2.4 rad/s)` × 220: a real
  curve (~76° over 0.8 s), never stopping. Then one more WINDUP (`second_passes` 1), then REJOIN.
- **FORM** — by role: a FLANK holds its slot (and answers the window), a REAR circles the ring.
  A LEAD in FORM goes to CLOSE_IN; a non-LEAD in CLOSE_IN goes to FORM.
- **REJOIN** — resets the passes; after a pass made as LEAD by a drone that still leads, hands the
  lead on (only with a mate; a sole member closes its own window instead). Then CLOSE_IN (LEAD) or
  FORM.
- **DISENGAGE** (Assault) — after `engage_seconds` 5.5: release the corridor, seek 64 px past the
  nearest edge of `projectile_world_rect()`, free once strictly outside it.
- **Routes** — a `RouteFollower` suspends the brain (`on_suspended()`); the contact profile is armed and the light red.
- **IDLE** (Open Space only) — `Steering.orbit` around `patrol_anchor` at `idle_radius` 140 px.
- **NOTICING** — blink the light once, `face_toward` the player for `notice_time` 0.35 s.
- **RETURNING** — `mover.arrive` at `patrol_anchor`; reaches IDLE within the ring, or NOTICING again
  if the player re-enters `perceive_radius` first.
- **GUARD** (Open Space, a launcher's order; Phase 19 §2.15; appended to the enum) — see *Screening its Carrier* below.

## Screening its Carrier (Phase 19 §2.15)

A Carrier's port hangar drones shield it from your fire before they attack. `guard(host, seconds)` is called on the drone by `CarrierHangars` as it
comes out (`guard_seconds` 6.0 on Normal; 3 / 6 / 7 / 8 by difficulty, `CarrierConfig`), only while `Carrier.guard_wanted()` (Open Space, the
Carrier in SCREEN with its missile bank not yet armed); the brain asks its host `guard_wanted()` and `guard_index(child)` duck-typed and
names no Carrier class. A drone nobody told to guard behaves exactly as before.

- **Where:** on the line from the host's centre to the player, `GUARD_DISTANCE` 230 px out, facing the player. Across the line, by its place among
  the drones guarding now: 0, +28, −28, +56 ... px (`GUARD_SPACING`). The hurtbox radius is 13, so the first covers the line itself and neighbours leave
  no gap a bullet fits; when the first dies the next closes the centre. The launch boost runs first, then `mover.arrive` at `max_speed`.
- **It is a shield made of bodies:** no nudge, no attack, no squad window, contact unarmed, light off. A player bullet that meets it is spent on it.
- **Enemy rockets do not go round it:** a Missile Corvette rocket led into a guarding drone hurts it (Phase 20; `test_escort_bait.gd`).
- **Ends, for that drone alone:** `seconds` after the launch, on any health lost, with the player within `GUARD_BREAK_RADIUS` 200 px of it, or with the
  host gone or wanting no guard. Then APPROACH and the ordinary attack.
- While it lasts `AnchorIdle.hold_combat` is true and the idle's answer moves no phase (a drone at its carrier is often farther from the player
  than its `lose_radius`); leaving hands both back.
- With the player closer to the Carrier than about 510 px there is almost no screen: the launch boost carries the drone inside 200 px of them.
- Gate: the screen rows of `tests/integration/test_carrier_hangars.gd`.

---

## Config exports (`swarm_drone_config.gd` / `.tres`)

| Export | Value | Meaning |
|---|---|---|
| `max_health` / `collision_damage` / `score_value` | 30 / 30 / 10 | Kamikaze parity |
| `max_speed` | 220 | cruise and overshoot speed (px/s) |
| `acceleration` / `braking` | 600 / 900 | mover limits (px/s²); braking high enough for the overshoot to curve ≥ 60° |
| `max_turn_rate` | 10 | sprite turn cap (rad/s) |
| `corkscrew_amplitude` / `corkscrew_frequency` | 120 px/s / 0.6 Hz | approach swing ≈ 32 px |
| `windup_seconds` | 0.4 | telegraph |
| `burst_speed` / `burst_seconds` | 480 / 0.45 | the ram |
| `lead_time_min` / `lead_time_max` | 0.4 / 0.8 | prediction clamp |
| `boost_lead` | 0.6 | seconds a boosting player is led by (*Squad reactions*) |
| `overshoot_seconds` / `overshoot_turn_rate` / `second_passes` | 0.8 / 2.4 / 1 | the miss curve |
| `blast_radius` / `blast_damage` | 48 / 15 | EXPLOSIVE blast |
| `engage_seconds` / `exit_speed` | 5.5 / 320 | Assault exit |
| `rear_orbit_radius` / `rear_orbit_speed` | 260 / 0.55 | REAR ring; APPROACH hands over at radius + 100, falls back beyond radius + 200 |
| `flank_distance` / `flank_angle_deg` | 200 / 70 | FLANK slots; also the LEAD's CLOSE_IN ring |
| `separation_radius` / `flock_nudge_cap` / `evade_radius` | 30 / 0.35 / 90 | the nudge (cap 0 = off) |
| `rear_engage_seconds` | 5.5 | Assault: a REAR leaves after this; ≤ `engage_seconds` (t15 lever) |
| `perceive_radius` / `lose_radius` / `notice_time` | 380 / 620 / 0.35 | Open Space idle: enter / drop combat, and the NOTICING beat |
| `idle_radius` / `idle_speed` | 140 / 0.6 | Open Space patrol ring radius (px) and angular speed (rad/s) |
| `escort_radius` | 220 | a Carrier's hangar child circles its carrier here while idle |
| `route_dash_telegraph` / `_speed` / `_seconds` / `_lead` | 0.3 / 520 / 1.6 / 0.4 | the route `dash` cue (*Route dash*) |

## Difficulty (Phase 16 t4)

`SwarmDroneConfig`'s map, applied to the private copy (route drones stay Normal). Judgement numbers, not play-tested.

| Field | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| `windup_seconds` (s) | 0.52 | 0.4 | 0.34 | 0.32 |
| `lead_time_min` – `lead_time_max` (s) | 0.24–0.48 | 0.4–0.8 | 0.48–0.96 | 0.48–0.96 |
| `boost_lead` (s) | 0.36 | 0.6 | 0.72 | 0.72 |
| `notice_time` (s) | 0.49 | 0.35 | 0.28 | 0.245 |

HP, damage, speeds, radii and the engagement deadlines never move. How long it screens a Carrier is the Carrier's lever
(*Screening its Carrier*). Gate `test_difficulty_small_craft.gd`.

---

## Spawn notes

- `b.drone()` (`WaveBuilder.DRONE`). Level 1's drones are route spawns of `level_1_layout.tscn`: each flies a drawn route with
  its brain suspended and lunges only on a `dash` cue (*Route dash* below). The brain above flies it in the Open Space hub, and
  in Assault for a spawn with no route (an `OWN`-motion spawn, a Space Fortress hangar drone). Formations are one squad; loose
  lines in one wave share `.squad(&"w<n>")`.

---

## Tests

`tests/integration/test_swarm_drone.gd` (dual-mode spec), plus the contact-damage, contact-geometry,
hurtbox-geometry, config-isolation, sprite-transparency and single-writer gates.

---

## Files

```
swarm_drone/
├── ENEMY.md                  ← this file
├── swarm_drone.tscn
├── swarm_drone.gd            (SwarmDrone extends BaseEnemy)
├── swarm_drone_brain.gd      (SwarmDroneBrain extends EnemyBrain)
├── swarm_drone_route_actions.gd (SwarmDroneRouteActions, the `dash` cue)
└── swarm_drone_config.gd / .tres
```

## Design checklist (IDEAS §43)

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
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain under the corridor (`test_mode_compatibility.gd`); on a route a `dash` cue (`SwarmDroneRouteActions`, `test_route_actions_dash.gd`). The Carrier screen is Open Space only (`test_assault_drones_never_guard`). |
| 13 | Does its sprite communicate its state? | Only the `StateLight` (yellow, white, red; off while it screens a Carrier); the sprite itself does not change. |
| 14 | Armour, shields, weak points? | None: `max_health` 30, one `HurtBox`. |
| 15 | Works alone? | Yes: a lone drone is its own LEAD (`test_a_sole_squad_member_claims_releases_and_keeps_its_lead` in `test_swarm_drone.gd`). |
| 16 | Better combined with? | Its own squad: two FLANKs follow the LEAD (`flank_angle_deg` 70, `test_flanks_wind_up_only_after_the_leads_burst` in `test_swarm_drone.gd`), and the dynamic encounters `swarm_sniper` and `gunship_swarm` (`test_encounter_dynamic.gd`), and a Carrier it screens (`test_carrier_hangars.gd`). |
| 17 | Deterministic tests? | `test_swarm_drone.gd`, `test_route_actions_dash.gd`, `test_mode_compatibility.gd`, the screen rows of `test_carrier_hangars.gd`. |

**Known gaps:** state shows on the light only, never the hull (accepted: a 26 px drone); no rule for a player behind it (accepted: the lunge aims at the predicted point from any side); the hull never looks damaged (accepted: under 40 HP it dies in one or two hits, so it does not smoke). An open space attack can start outside the view with no warning (accepted: no off-screen marker is in phase 17's scope). A drone screening its Carrier shows no light (on purpose: it is not attacking and its contact is unarmed). A guarding LEAD opens no attack window, so a squad mate that already left the screen holds its flank until the lead's guard ends; nothing in the screen was play-tested.

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Squad reactions (Phase 14 t5, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.5)

Open Space only; with `comms == null` (Assault, a scene-placed drone) the brain is bit-identical. `_read_comms()` drains the inbox every tick in every phase and
records the `posted_at` of the newest `PLAYER_BOOSTING` message: the window is about the player's boost, not the drone's phase, so a drone that read it in
CLOSE_IN and drops to APPROACH inside the window still leads. For `BOOST_REACT_SECONDS` 3.0 s of channel time after the message, a drone in **APPROACH**
centres its corkscrew on `target.predicted_position(SWARM_BOOST_LEAD)` (0.6 s) instead of `target.position`; `approach_aim` holds the aim used this tick (read by
tests). The APPROACH exit test, CLOSE_IN, FORM, WINDUP and BURST are unchanged. One `note_reaction` per window per drone.

## Carrier hangar child idle (Phase 14 t13, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.12 / §2.13)

A hub Swarm Drone keeps its own signature idle (the shared ring + flocking). **A Carrier's hangar child** (`idle_host` set by the director's `_adopt()`) instead follows the carrier at the top of its tick (`follow_idle_host()`) and, in IDLE, circles it on **ESCORT** (`escort_radius` 220 from the config, copied to the brain; slot = its squad's `member_index()`; flocking nudges still on top) with a dock leg every 3-5 laps into a live hangar's `Mouth`, one child per carrier at a time. Nothing is freed and no cap or launch count changes; after the carrier's death it circles the last position. Gate `tests/integration/test_idle_escort.gd`. Nothing in it was play-tested.

## Route dash (Phase 15 t12)

A route Swarm Drone (a `RouteFollower` owns its motion and suspends the brain; `on_suspended()` only lights it ARMED and leaves the squad) acts through `SwarmDroneRouteActions` (`swarm_drone_route_actions.gd`): `dash(telegraph, speed, seconds, lead)`, the shared `RouteDash` (`assault/scenes/systems/routes/route_dash.gd`). Telegraph (CHARGING; it keeps its route and turns toward the aim at the follower's `face_turn_rate`), then it **locks** (light COMMIT for 0.15 s, then ARMED) `dir = (aim_point(lead) - position).normalized()` and flies straight along it for `seconds`, whatever the player does after, then hands back to the follower's end rule along `dir` (`finish_route(dir, speed)`); no later cue fires. Numbers (config group *Route dash*, *judgement*): 0.3 s, 520 px/s, 1.6 s, lead 0.4 s. A missing / non-positive param means the config value; an EMP before the lock drops the dash, after the lock it hands back at once. Gate `tests/integration/test_route_actions_dash.gd`.

## Assault: route actions (Phase 15)

In an Assault level this ship flies an authored route with its brain suspended (`RouteFollower`); it acts only through cues. Actions: **dash**. `SwarmDroneRouteActions` over `RouteDash`.
Actions draw no RNG, aim when they fire and release rounds only with the hull inside the shake-free `EnemyWorld.view_rect()`. Parameters and durations come from `describe()`; see [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md) -> *Cues and route actions*. Open Space is unchanged (the brain).
