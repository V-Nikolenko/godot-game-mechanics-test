# Ram Corvette — armoured charger

**Role:** Heavy charger wearing three breakable armour plates. Bullets glance off it; rockets knock the plates off one at a time, and only then does the hull take damage.
**Fantasy / threat:** A battering ram you have to *open* before you can kill it. Touching it hurts and shoves you away.

> **Build state:** the armour and its ARMOR contact profile, the predicted-intercept charge, plate glow, stagger, faster
> exposed hull and Assault budget rules, the sprites, the hub idle and hub patrol are built. Level 1's rams fly routes and
> charge on cues.
> Plan: `docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md` §2.6; task plans `docs/plans/cmuyk2qq8008xoa2xxoq1frgn/3-plan.md`
> (armour) and `docs/plans/cmuyk2qqb0091oa2xy7yn9sxa/3-plan.md` (charge).
> Known gaps: see `docs/epics-done/cmufs7ele0015nm2xvag3vrwc/REPORT.md`.

---

## Stats

| Property | Value |
|---|---|
| Hull HP | 120 (`max_health`; takes damage only once all three plates are gone) |
| Plate HP | 50 each (`plate_health`): one rocket of either kind breaks one, two Sniper Shots (40) do |
| Contact | 50 armoured (`collision_damage`), any phase, with a 260 px/s shove (`armor_shove_speed`); 60 exposed (`exposed_collision_damage`), during CHARGE only, no shove |
| Speed | `cruise_speed` 280 (exposed 340), `acceleration` 500, `charge_speed` 620 (exposed 700), `exit_speed` 560 (Assault DISENGAGE; 500 until t22, raised as a pre-approved lever for Cloud Descent's deadline) |
| Body | `CircleShape2D` r 34, shared by the body, the root `HurtBox` (default `DefenseProfile`, mask 1121) and `ContactHitBox`; the plates reach 42 px (an 84 px ship) |
| Sprite | `ram_corvette.png` (84 x 84, nose-down, no plates painted on; `Sprite2D`, no rotation or scale). Each plate's `Sprite` shows `ram_plate_front.png` (front) or `ram_plate_side.png` (right; the left plate sets `flip_h`), tinted by `ArmorPlate.set_glow()`. Steel-blue edge light on the outline (`scripts/rim-sprite.sh`, Phase 17) so it reads against space |
| Scene / config | `ram_corvette.tscn` / `ram_corvette_config.tres` (flat `RamCorvetteConfig`) |

---

## Armour

Armour is a **deflection rule on a full-size hurtbox**, never a narrowed mask (the hurtbox-geometry gate; the space
station's precedent).

- **Plates:** `Plates/PlateFront` (on the nose, local +y), `Plates/PlateLeft` (the ship's left = local +x) and
  `Plates/PlateRight`, at 0° / ±100° from the nose, each an `ArmorPlate` (`global/components/armor_plate.gd`) with its
  own capsule `HurtBox` (layer 512, mask 96), `Health` and `Sprite`. A rocket (or a projectile that answers
  `is_high_impact()`, i.e. the Sniper Shot) damages a plate; anything else glances off (`deflected`, a flash). Each
  plate resolves a hit once (`ArmorPlate._resolve`), so a volley's later rockets pass a plate the first one broke.
- **Hull while any plate lives:** `is_armored()` / `deflects_hit()` are true, so every player projectile crossing it
  is *not* consumed (rockets fly on to a plate); `_on_received_damage` refuses every hit with a flash and
  `armor_deflected(damage)` — which also covers the direct emitters (beam, engine boost, nova, dash);
  `is_laser_blocking()` is true, so the beam stops at it.
- **Exposure is deferred** to the end of the physics step the last plate breaks in (`call_deferred("_expose")`), so a
  rocket that breaks the last plate while overlapping the hull cannot also land on it. Then `armor_broken` fires,
  contact damage becomes 60 and the shove stops.
- **Homing rockets** steer at `homing_point(from)`: the live plate nearest the rocket, else the hull centre. One
  homing volley (3 rockets) strips all three plates of a lone Corvette; a frontal warhead volley strips only the front
  plate (the side plates' inner edge, ~27 px, clears the outer warheads' 23 px reach).
- **Ship modules:** EMP skips it (`_IMMUNE_CLASSES`); engine boost is not on its immune list any more — the hull rule
  deflects the boost while armoured and takes it once exposed.

- **Debris Charge (Phase 6 t15):** each plate that breaks throws off a `DebrisFragment` (`assault/scenes/hazards/wreck/ram_fragment.tscn`:
  200 px/s outward from the hull, decelerating 120 px/s², spinning, 3.0 s life, contact 12, no LOS block) through
  `RamCorvette._throw_fragment()` and the deferred `spawn_into` into the `HazardContainer` (none: no fragment). Its
  `source` is the Ram and `source_clear_radius` the hull radius + the fragment's, so its contact box stays disarmed until
  it is clear of the hull and never hurts the Ram the third plate exposed. The plate breaks exactly as before.

Signals: `armor_deflected(damage: int)`, `plate_broken(plate_name: StringName)`, `armor_broken`.

---

## Behaviour

- **Brain:** `RamCorvetteBrain`, `Phase { APPROACH, LINE_UP, WIND_UP, CHARGE, WIDE_TURN, DISENGAGE, STAGGER, IDLE, NOTICING, RETURNING }`
  (STAGGER appended so t16's values hold; the hub phases go after it), `enter_phase()` seam,
  `phase_changed(new_phase: int)`.
  - **APPROACH** at `cruise_speed` until within `engage_range` (420). Open Space: an intercept 0.5 s ahead. Assault: the
    same intercept point offset `assault_side_offset` (240) beside the player (the side it is on; a centred spawn
    takes the roomier corridor half, then a seeded coin) and above/below it, so the charge is diagonal (above-screen
    spawns: 28-43° off vertical).
  - **Attack gate:** LINE_UP only with `budget.remaining() >= line_up_cap + ATTACK_GATE_MARGIN` (0.5 + 0.05 s; INF
    in Open Space), so a line-up always becomes a wind-up before the budget expires.
  - **Well station** (Phase 6 t16, both modes; `well_*` fields of `RamCorvetteConfig`): at the top of APPROACH, with a
    gravity well registered (`Hazards.count() > 0`) and no ticket, the Ram looks for the nearest `kind == &"gravity_well"`
    whose centre is within `well_use_range` (600) of the player and claims it (`HazardInfo.try_claim`; one Ram per
    well). In Assault it only tries while `budget.remaining() >= well_setup_max + line_up_cap` (so with the shipped
    4.0 s `engage_seconds` it never does there - a lever for a longer budget, not a bug). The station is
    `S = P + (P - W)^ * well_standoff` (300), corridor-clamped in Assault; a clamped `S` closer than
    `well_station_tolerance` to P, or off the well's line by more than `well_cone_deg` (30), is refused at once
    (`well_refused`, ticket released, APPROACH continues as without a well, `_choose_side()` unchanged). With a ticket
    APPROACH `seek`s `S` (recomputed each tick; the avoidance stage steers round the well) and enters LINE_UP only inside
    `engage_range` **and** within `well_station_tolerance` (90) of `S`. LINE_UP / WIND_UP / CHARGE are unchanged: the aim
    now points across the player at the well, and the ARMOR shove (owner -> target) drives the player toward it.
    The ticket is released on WIDE_TURN (which also clears `well_refused`), STAGGER, DISENGAGE and the hub idle phases,
    when the well leaves `well_use_range` or is freed, and after `well_setup_limit` in APPROACH without reaching `S`
    (then `well_refused`). The limit is `well_setup_max` (4.0 s) **plus the trip**: the straight-line distance to `S` at
    claim time over `cruise_speed`, because a Ram 900 px out on the far side of the well cannot cover its 1200 px
    detour in 4 s. No well: no lookup, no rng draw, no change (level 1 has none).
  - **LINE_UP** (≤ `line_up_cap` 0.5 s): brakes hard (`braking` 1600, written to the mover only in LINE_UP / WIND_UP
    / STAGGER) and turns its nose onto the aim, P̂ = the player `clamped_lead_time(d, charge speed, 0.15, 0.6)` ahead,
    clamped to the corridor. Ends early once within 8° and at a crawl.
  - **WIND_UP** (0.65 s): a 20 px/s creep along the aim, every live plate's glow ramps to 1, `StateLight` CHARGING.
    The aim tracks P̂ at ≤ 0.8 rad/s for the first 60 %, then freezes (`charge_dir`, `charge_point`) and the light turns COMMIT
    (white) for the rest of the wind-up and the charge.
  - **CHARGE:** `mover.boost` along the frozen aim to `overshoot` (220 px) past the point, never longer than
    `charge_max_time` (1.45 s). `StateLight` COMMIT. Never re-aimed.
  - **WIDE_TURN:** the heading turns toward the player at `wide_turn_rate` (1.4 rad/s) at cruise; the glow fades over
    0.3 s. Within 30° of the player (or after 4 s) → LINE_UP if in range and the gate is open, else APPROACH. A miss
    never hurts it.
  - **STAGGER** (0.4 s): a plate broken in LINE_UP or WIND_UP cancels the charge; it stops, the light blinks, then
    lines up again. A plate broken in CHARGE (or STAGGER) changes nothing.
  - **Exposed** (`armor_broken`): cruise 340, charge 700, contact armed only during CHARGE; in APPROACH / WIDE_TURN,
    while the player's nose is within 20° of it and inside 600 px, it strafes out of the aim line at 180 px/s
    (`evade_nudge`). The light blinks once.
  - **Assault expiry:** in APPROACH / LINE_UP / WIDE_TURN it disengages that tick (nearest edge); in WIND_UP /
    CHARGE / STAGGER it waits (`disengage_pending`, at most 0.65 + 1.45 = 2.1 s) - after a charge it flies straight
    on along the charge heading at `exit_speed` until out of the world rect; after a stagger it takes the nearest edge.
- **Mover:** `EnemyMover` AUTO (`acceleration` 500, `max_turn_rate` 2.2). The script has no `_physics_process`.
- **Contact:** `ContactProfile` mode ARMOR — armed at setup and never detonates or hurts its owner. Armoured it stays
  armed in every phase; exposed, the brain arms it only during CHARGE.
- **Routes:** `suspend_ai()` keeps the ARMOR contact armed for life; the brain switches its `StateLight` off and latches
  `suspended`, so a plate break or exposure on a route changes no phase and never disarms it. A route Ram charges only on a
  `charge` cue (below).
- **Group:** `enemies` (homing locks, beam, boost, EMP checks).
- **Death / scoring:** `BaseEnemy` emits `died`, awards `score_value` 35.

---

## Difficulty (Phase 16 t5)

`RamCorvetteConfig`'s maps, applied to the private copy (route Rams stay Normal). Judgement numbers, not play-tested.

| Field | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| `wind_up_seconds` (floor 0.625) | 0.845 | 0.65 | 0.625 | 0.625 |
| `lead_min` (s) | 0.09 | 0.15 | 0.18 | 0.18 |
| `windup_track_rate` (rad/s) | 0.48 | 0.8 | 0.96 | 0.96 |
| `line_up_cap` (floor 0.42) | 0.7 | 0.5 | 0.42 | 0.42 |
| `stagger_seconds` | 0.56 | 0.4 | 0.32 | 0.28 |

`lead_max` 0.6 (the charge's worst case) and `windup_track_fraction` 0.6 (the dodge window) never move. The floors keep the post-freeze
window at 0.25 s or more and the hard brake inside the line-up (registry rules `ram_worst_case`, `ram_post_freeze`, `ram_hard_brake`,
and `ram_assault_deferral` for Normal: an Easy wind-up plus charge is 2.295 s, longer than the Assault deferral bound, which is safe because a mission's Rams are route ships and always play as Normal). Gate `test_difficulty_specialists_a.gd`.

---

## Hub idle (t19)

Open Space only (`budget.active == false` and not `start_engaged`); Assault starts in combat and builds no `AnchorIdle`.
- `Phase` gains `IDLE`, `NOTICING`, `RETURNING` after `STAGGER` (values 7-9). `patrol_anchor` (default: the spawn
  position), `start_engaged` (test seam), `anchor_idle`.
- **IDLE** orbits `patrol_anchor` on a ring of `idle_radius` (150) at `idle_speed`; it never lines up, winds up or
  charges (its ARMOR contact stays armed, as at all times). **NOTICING** (`notice_time` 0.35 s): stands, blinks, faces
  the player, then APPROACH. **RETURNING**: `arrive` at the anchor, then IDLE. Entering any of the three clears the
  glow, the light and the aim.
- Radii: `perceive_radius` 600, `lose_radius` 1300. The §2.10 inequality is `lose_radius >= engage_range + overshoot +
  2 * exposed_cruise_speed / wide_turn_rate + 100` (1226), asserted from the fields.
- **RETURNING never interrupts WIND_UP or CHARGE**: it is retried every tick. If the player leaves while the Corvette is
  committed, the retained AnchorIdle state may reach IDLE (the charge carried it back within `idle_radius` of the
  anchor) and it then settles straight into IDLE without a RETURNING phase; the ring orbit brings it home.

## Spawn notes

- WaveBuilder method: `b.ram()` — see `docs/enemy-roster.md`. Level 1's rams are route spawns of `level_1_layout.tscn`: brain
  suspended, each charge a `charge` cue.

## Tests

- `tests/integration/test_ram_corvette.gd` — plate-by-plate vulnerability with real bullets, warheads, homing and
  warhead volleys through a real `RocketState`, the Sniper Shot, the beam, engine boost / EMP, contact, deferred
  exposure, `homing_point`, a suspended brain; real-projectile rows in both harnesses.
  The t17 rows (both harnesses unless noted): charge direction against the frozen P̂, wind-up length / crawl / glow,
  overshoot, the boost and LINE_UP caps, the miss and wide turn, contact and braking by phase, stagger, exposed stats
  and evasion, the Assault diagonal, the gate margin, expiry by state and Open Space repeat charges.
- `tests/integration/test_enemy_dual_mode.gd` — APPROACH identical in both modes (Assault side offset zeroed); DISENGAGE frees it in Assault only.
- `tests/integration/test_player_bullet_lifetime.gd` — a launched bullet is not consumed by a live plate, is by an
  exposed hull; an armoured Corvette no longer stops a Sniper Shot.

---

## Files

```
ram_corvette/
├── ENEMY.md            ← this file
├── ram_corvette.tscn
├── ram_corvette.gd
├── ram_corvette_brain.gd
└── ram_corvette_config.gd / .tres
```

## Design checklist (IDEAS §43)

**Combat verb:** Can you open the armour, then sidestep?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A heavy round hull with three glowing plates, 84 px across with them, hull drawn 74 × 79 (class 72–96, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | Charges from inside `engage_range` 420. |
| 3 | Movement signature? | Brakes, aims, a straight charge at `charge_speed` 620, a wide turn (`wide_turn_rate` 1.4). |
| 4 | How does it attack? | Contact: 50 armoured with a 260 px/s shove (`collision_damage`, `armor_shove_speed`), 60 exposed, only in the charge. |
| 5 | Player approaches from behind? | Weak: it only turns toward the player (`max_turn_rate` 2.2); an exposed one strafes out of the player's aim (`evade_speed` 180). |
| 6 | Player boosts away? | It leads the charge by up to `lead_max` 0.6 s and goes home beyond `lose_radius` 1300. |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: an approach beside the player (`assault_side_offset` 240), one charge per `engage_seconds` 4. |
| 8 | Retreat or reposition? | WIDE_TURN after a charge, then lines up again; DISENGAGE at `exit_speed` 560 in Assault. |
| 9 | Distinct telegraph? | Plates glow and yellow for `wind_up_seconds` 0.65, white from the tick the aim freezes (`windup_track_fraction` 0.6) through the charge (`test_ram_corvette.gd`). |
| 10 | Does killing it change the encounter? | Its `Plates` throw debris as they break (`test_a_broken_plate_spawns_one_fragment_moving_away_from_the_hull`), and killing it removes the shove (`armor_shove_speed` 260) that pushes the player into wells (`test_the_armor_shove_pushes_the_player_toward_the_well`, both in `test_ram_corvette.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: a player-relative intercept, no camera (`test_open_space_cold_start_begins_idle_and_assault_starts_in_combat` in `test_ram_corvette.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain's diagonal approach; on a route a `charge` cue with the same lead rule (`test_route_actions_dash.gd`). |
| 13 | Does its sprite communicate its state? | Yes: each plate's `Sprite` under `Plates` glows and disappears when broken; the `StateLight` shows the charge. It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | Three plates of `plate_health` 50 under `Plates`: bullets deflect, rockets or two Sniper Shots break them (`test_bullets_glance_off_hull_and_plates`, `test_a_sniper_shot_chips_a_plate_and_passes_the_armoured_hull` in `test_ram_corvette.gd`); hull `max_health` 120. |
| 15 | Works alone? | Yes: the plate fight and the charge need no ally (`test_plates_fall_one_by_one_and_only_then_the_hull_is_hurt` in `test_ram_corvette.gd`). |
| 16 | Better combined with? | The Support Ship (`support_ram` encounter and the ambient pair, `test_encounter_dynamic.gd`): it shields and repairs the exposed hull. |
| 17 | Deterministic tests? | `test_ram_corvette.gd`, `test_route_actions_dash.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** a route Ram always charges at `charge_speed`, never the faster exposed speed (accepted: the cue owns the timing); no rear defence, it can only turn to face a player behind it (accepted: getting behind it between charges is the counterplay). An open space attack can start outside the view with no warning (accepted: no off-screen marker is in phase 17's scope).

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Idle profile (Phase 14 t12, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.12)

The shipped `ram_corvette_config.tres` sets **BURSTS** with `idle_burst_preset` = `ENGINE_TEST`: hop, hold 0.4-0.8 s, then a 0.4 s surge along the ring, capped at `cruise_speed()` (read when the profile is built). `config.idle_profile` (an `IdleProfile.Kind`, default `RING` = the brain's own `mover.orbit(...)` line) is built lazily by `EnemyBrain.tick_idle_profile()` on the first IDLE tick (after every draw the brain makes at start, from its own `IdleProfile` rng, so the brain `rng` never moves), reset on IDLE entry and ticked only from `_tick_idle()`: NOTICING, combat and RETURNING never touch it. Open Space only (Assault has no IDLE). Reach is the ring's: within `idle_radius` + 30 px. Gate `tests/integration/test_idle_profile_families.gd` (kind from the shipped config, 60 s reach, the handover rows from two profile moments, the snapping negative control). Nothing in it was play-tested.

## Route charge

A route Ram Corvette acts through `RamCorvetteRouteActions`: `charge(telegraph = wind_up_seconds, speed = charge_speed, seconds = charge_max_time, lead)`, the shared `RouteDash`. The lead is the brain's LINE_UP rule, `Steering.clamped_lead_time(distance, charge_speed, lead_min, lead_max)`, evaluated at the lock on the player's velocity: this is §20's "the ram predicts horizontal and diagonal movement" (an authored `lead` > 0 overrides it). Plates glow 0 to 1 across the telegraph and stay lit through the flight (`set_plate_glow()`); the light is CHARGING, then COMMIT from the lock for the whole charge, then OFF. The ARMOR contact is armed for life on a route, so the config's `collision_damage` applies during the charge (an exposed hull's `exposed_collision_damage` comes from `_expose()`); the charge speed is always `charge_speed` (not `exposed_charge_speed`). The Ram stays immune to EMP. Gate `tests/integration/test_route_actions_dash.gd`.

## Assault: route actions

In a mission this ship flies a drawn route and acts only on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)); in the Open Space hub the brain runs. Actions: **charge**. `ram_corvette_route_actions.gd` over `RouteDash`; direction locked at the end of the telegraph on `aim_point(lead)`.

Each action's parameters and durations are in the sections above and in `describe()` ([code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)).
