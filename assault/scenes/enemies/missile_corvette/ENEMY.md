# Missile Corvette — medium-range rocket launcher

**Role:** Holds medium range on broad arcs and fires predicted rocket salvos from two nose tubes (Dumb, Pursuit, Cluster, Delayed Warhead).
**Fantasy / threat:** A wide, slow gunboat whose threat is its ordnance, not its hull — every rocket can be outrun, out-turned or shot down.

> **Build state (Phase 5, complete).** Shell (t7), fight (t8), art (t9), hub idle (t15), hub placement (t16) and level 1
> placement (t17) are all built. Plan: `docs/plans/cmufs7elw001pnm2xr3b6fteb/3-plan.md` §2.9–§2.10 (rockets: §2.6–§2.8); t8's own
> plan `docs/plans/cmv9szqlq001zqs2x6vi0nlxj/3-plan.md`. As built: `docs/epics-done/cmufs7elw001pnm2xr3b6fteb/REPORT.md` and the
> "Phase 5 - as built" section of `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md`. The rocket family it fires is documented
> in [ROCKETS.md](../../projectiles/enemy_rockets/ROCKETS.md).

---

## Stats

| Property | Value |
|---|---|
| HP | 160 (`missile_corvette_config.tres`; the `.tscn` Health node is overwritten in `_ready()`) |
| Damage | 30 contact (`ContactHitBox`, COLLISION); rockets deal their own impact / blast damage |
| Speed | `max_speed` 210, `acceleration` 240, `max_turn_rate` 1.2 |
| Body | one `CircleShape2D` r 40 shared by the body, `HurtBox` and `ContactHitBox` |
| Sprite | `missile_corvette.png` (96 x 96 canvas, drawn 82 x 81 so it fills the r 40 circle, at most 4 px outside it; PixelLab, with the two launch tube mouths at the `Tubes/TubeL` / `TubeR` markers and a rimmed outline; the `TubeLight*` lamps are separate code-glow sprites); nose-down (`sprite_forward_angle = PI / 2`) |
| Scene / config | `missile_corvette.tscn` / `missile_corvette_config.tres` (flat `MissileCorvetteConfig`) |

---

## Behaviour

- **Brain:** `MissileCorvetteBrain` (`Phase { APPROACH, HOLD_ARC, TELEGRAPH, SALVO, DISENGAGE, IDLE, NOTICING, RETURNING }`, `enter_phase()` seam,
  `start_engaged` and `force_next_kind(kind)` test seams). The held range `R` (`held_range()`) is `preferred_range` 620 in Open Space and
  `assault_preferred_range` 460 in Assault.
  - **Hub idle (t15, Open Space only):** `AnchorIdle` runs ahead of the phase dispatch. IDLE = a slow `idle_radius` ring orbit round `patrol_anchor` (default: the spawn point), no salvo; NOTICING = stop and face the player for `notice_time` (the salvo clock restarts), then APPROACH; RETURNING = `arrive` at the anchor then IDLE. RETURNING (and every other idle change) is **never taken during TELEGRAPH or SALVO**, it is retried each tick, so a started salvo always lands. `start_engaged` skips the idle (tests; Assault ignores it and builds no `AnchorIdle`).
  - **APPROACH:** `arrive` at `R` along the line to the player; HOLD_ARC once within `range_tolerance` 120 of it.
  - **HOLD_ARC (broad arcs):** `Steering.orbit` about the player at `R + drift` (drift = `range_drift` 80 × a sine of rng period 6–9 s, starting
    at 0), `orbit_angular_speed` 0.22 rad/s, `orbit_dir` ±1 flipped every rng 4–7 s. Inside `min_range` 380 it adds
    `Steering.break_contact` with side `-orbit_dir` (the sense the arc turns) until back outside, then re-syncs the orbit to its bearing. The
    nose tracks the player through `face_toward` at 1.2 rad/s, independent of travel.
  - **Launch cone:** a salvo starts only with the player within `launch_cone_deg / 2` (22.5°) of the nose and `salvo_cooldown` (rng
    `salvo_period_min`–`max`, 4–5 s, from spawn and after each salvo) run out. Get behind it faster than it turns and it cannot shoot.
  - **Kind:** `choose_kind(distance, player_speed, radial_speed)`: closer than `warhead_range` 420 → WARHEAD; fleeing at ≥ `pursuit_flee_speed`
    300 → PURSUIT; beyond `cluster_min_range` 700 and crossing → CLUSTER; else DUMB, swapped for PURSUIT one time in four (rng).
    **Blocked line (Phase 19):** a DUMB roll with a wreck or asteroid between the hull centre and the player is PURSUIT, which goes round
    (`CoverDetour`), except on Easy (`swaps_blocked_dumb`); at a player in a lit jammer it stays DUMB, a forced kind stays as forced, and the draws are the same either way.
    **In a lit jammer** (Phase 9) a PURSUIT or CLUSTER roll at a player standing in one becomes DUMB.
    `salvo_size(kind)`: 2 Warheads, else 3 rockets.
  - **TELEGRAPH** (`salvo_telegraph` 0.7 s): `StateLight` CHARGING, tube lamps ramp 0 → 1, arc at half speed. Open Space cancels it if the player
    gets more than 45° off the nose; Assault never does.
  - **SALVO:** a `BurstClock` of `salvo_size` rockets `salvo_gap` 0.22 s apart, the first on the telegraph's last tick; `StateLight` ARMED, lamps
    flash per launch. Aim points: DUMB rocket *i* at `predicted_position(intercept time + i × salvo_lead_step 0.25)` (a line along the player's
    path); PURSUIT / CLUSTER at the intercept point; WARHEAD *i* at the intercept point ± `warhead_offset` 90 across the player's path (fixed
    once per salvo), a pair 180 px apart. Then HOLD_ARC, light OFF. Never COMMIT.
  - **DISENGAGE (Assault):** budget `engage_seconds` 7.0 → release the corridor, curve out at `exit_speed` 280, freed outside the projectile
    rect. A started TELEGRAPH / SALVO finishes first (≤ `attack_window()` 1.14 s); a TELEGRAPH starts only with `budget.remaining() >=
    attack_window() + 0.05`.
  - **Tow:** `accepts_tow()` is false in TELEGRAPH and SALVO, so an ally never moves it while its tubes glow or fire.
- **Launcher API:** `MissileCorvette.fire(kind, aim_point) -> EnemyRocket` takes a rocket from that kind's pool at the next tube (`Tubes/TubeL`, `TubeR`,
  local (±18, 30), alternating) and calls `launch(dir, aim_point, self)`. It sets **no** rocket field; arming, speeds and damage are the rocket's own.
  Null (counted in `rockets_refused`) when the pool is exhausted. `launch_velocity()` is `velocity` under AI and the position change observed per physics
  tick (`SceneTree.physics_frame`) while a route drives it; `rocket_clear_radius()` is 40, so a rocket arms only once clear of the hull.
- **Pools:** `DumbPool` 3, `PursuitPool` 6, `ClusterPool` 3, `WarheadPool` 4 — direct root children, `persist_after_owner_death`, sized by
  `EnemyRocketScenes.pool_size_for(kind, config)`; rockets in flight outlive the corvette.
- **On a route (Phase 15 t14):** a route corvette (`RouteFollower`) is suspended and fires only on a `salvo` cue (`missile_corvette_route_actions.gd`) through `MissileCorvette.fire()`: `salvo(kind DUMB | PURSUIT | CLUSTER | WARHEAD, count 0 = the brain's `salvo_size(kind)`, gap −1 = `salvo_gap`, telegraph −1 = `salvo_telegraph`, lead 0)`. CHARGING light and brightening tube lamps through the telegraph; at its end the aim **locks** on `aim_point(lead)` (ARMED), and rocket i leaves at telegraph + i × gap from alternating tubes, every one at the locked point (a WARHEAD pair ± `warhead_offset` across the hull-to-lock line). Light OFF and lamps dark after or on cancel. Nothing leaves with the hull outside the shake-free view. `launch_velocity()` still reads the observed per-tick motion, so a moving route corvette never hits itself. `ordnance_tail` 7 s (the Delayed Warhead's life). Gate `tests/integration/test_route_actions_ordnance.gd`.
- **Death / scoring:** score 70, standard `BaseEnemy` death. Rockets are never in group `enemies` and never scored.
- **Counterplay, bait it into an escort (IDEAS §6.1):** a rocket's impact hurts any enemy hull, shield or part it meets (an armoured hull lets
  it cross), and `CoverDetour` goes round wrecks and asteroids, never round a ship. So a player who keeps a Carrier's drone between this ship and
  themself feeds it the salvo (Pursuit 18, Dumb 16; two kill a 30 HP drone). Positional: 50 px beside the line still hits, 250 px does not, and the drones must be nearer to you than the Corvette is. The rule itself: [projectiles](../../../../docs/game/systems/projectiles.md#friendly-fire). Both
  modes; in Open Space the `carrier_missiles` encounter (threat 21, never rolled on Easy) brings the pair together. Gates `tests/integration/test_escort_bait.gd`,
  `tests/unit/test_cover_detour.gd` (never round a ship).

---

## Config exports

| Export | Default | Meaning |
|---|---|---|
| `max_speed` / `acceleration` / `max_turn_rate` | 210 / 240 / 1.2 | Mover caps; the rocket scenes' launcher inequalities are checked against the first two |
| `preferred_range` / `assault_preferred_range` | 620 / 460 | Held range, Open Space / Assault |
| `min_range`, `range_drift`, `range_tolerance` | 380, 80, 120 | Range: held ring, inner limit (break-off), drift of the ring, APPROACH → HOLD_ARC hand-over |
| `orbit_angular_speed`, `reversal_min/max` | 0.22, 4.0–7.0 | The broad arc: angular speed, reversal interval |
| `launch_cone_deg`, `salvo_telegraph`, `salvo_count`, `warhead_salvo_count`, `salvo_gap`, `salvo_period_min/max`, `salvo_lead_step`, `warhead_offset`, `warhead_range`, `cluster_min_range`, `pursuit_flee_speed` | 45, 0.7, 3, 2, 0.22, 4.0–5.0, 0.25, 90, 420, 700, 300 | Salvo: cone, telegraph, counts, gap, period, Dumb lead step, Warhead spread and range, Cluster range, Pursuit flee speed; the counts and `salvo_period_min` also size the pools |
| `engage_seconds` / `exit_speed` | 7.0 / 280 | Assault budget and exit speed |
| `perceive_radius` / `lose_radius` / `notice_time` / `idle_radius` / `idle_speed` | 720 / 1500 / 0.35 / 150 / 0.5 | Hub idle (Open Space, t15): notice the player inside 720 px, go home beyond 1500 (> `preferred_range + range_drift + range_tolerance` = 820), the patrol ring |

---

## Spawn notes

- WaveBuilder method: `b.missile_corvette()` (const `MISSILE_CORVETTE`) — see `docs/enemy-roster.md`.
- **Level 1:** route spawns of `level_1_layout.tscn`: brain suspended, firing on `salvo` cues. **Never in an
  `ENEMIES_CLEARED` section:** its rockets persist in the enemy container and hold the section open (lint
  `clears_in_time`, `test_layout_lint.gd`).

---

## Files

```
missile_corvette/
├── ENEMY.md
├── missile_corvette.tscn / .gd           MissileCorvette (fire, launch_velocity, rocket_clear_radius)
├── missile_corvette_brain.gd             MissileCorvetteBrain (APPROACH, HOLD_ARC, TELEGRAPH, SALVO, DISENGAGE, IDLE, NOTICING, RETURNING)
├── missile_corvette_route_actions.gd     MissileCorvetteRouteActions (the `salvo` cue)
└── missile_corvette_config.gd / .tres    MissileCorvetteConfig
```

Rockets: `assault/scenes/projectiles/enemy_rockets/` (`EnemyRocket`, `EnemyRocketScenes`, five scenes).

---

## Tests

`tests/integration/test_missile_corvette.gd`, `test_enemy_rockets.gd`, `test_enemy_dual_mode.gd`,
`test_sector_hub_patrol.gd`, `test_route_actions_ordnance.gd`, plus the roster rows in `test_enemy_contact_damage.gd`,
`test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd` and `test_base_enemy.gd`.

`test_missile_corvette.gd` covers:

- **The shell:** pool sizes 3 / 6 / 3 / 4, pinned and equal to `pool_size_for`; `fire()` alternating tubes without touching
  a rocket field; `launch_velocity()` observed per physics tick; the Assault budget exit. The row for the corvette flying
  into its own rockets lives on a route, in `test_route_actions_ordnance.gd`.
- **The fight, hand-ticked in both harnesses:** range held on a broad arc from 1200 px; a 200 px/s rush kept at bay and a
  350 px/s one sidestepped by the break-off; orbit reversals; no salvo at a player behind the nose (with an in-front control);
  salvo shape per kind (3 / 3 / 3 / 2 at `salvo_gap` after `salvo_telegraph`, CHARGING → ARMED → OFF, tow refused); Dumb aim
  points along the predicted path; the kind choice and the 1-in-4 swap; the Warhead pair 180 px across the path; the Assault
  gate at 1.2 / 1.17 / 1.0 s and the deferral bound; the Open Space-only cancel; the tube glow and the turn inequality.

**A row that counts random draws** must let the brain make its start-up draws first (for example
`brain.enter_phase(MissileCorvetteBrain.Phase.TELEGRAPH)` once), then save `brain.rng.state`.

---

## Design checklist (IDEAS §43)

**Combat verb:** Can you survive the salvo and get behind it?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A T-shaped hull with a wide shoulder and two tube mouths, drawn 82 × 81 (class 80–112, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | 620 px (`preferred_range`), 460 in Assault; breaks contact inside `min_range` 380. |
| 3 | Movement signature? | Slow broad arcs (`orbit_angular_speed` 0.22) with reversals every 4–7 s. |
| 4 | How does it attack? | Telegraphed salvos of 2–3 Dumb, Pursuit, Cluster or Delayed Warhead rockets (`salvo_count` 3, `salvo_gap` 0.22). |
| 5 | Player approaches from behind? | It cannot launch outside `launch_cone_deg` 45 and turns at `max_turn_rate` 1.2: stay behind it (`test_missile_corvette.gd`). |
| 6 | Player boosts away? | A player fleeing at 300 px/s gets Pursuit rockets (`pursuit_flee_speed`); in the hub a boost brings a Dumb salvo after `boost_salvo_cooldown` 1.0. |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: held inside the corridor; rockets need no line of sight (`test_a_wreck_between_the_corvette_and_the_player_does_not_stop_the_salvo` in `test_missile_corvette.gd`), and a salvo that would be plain at a covered player is guided round the cover, except on Easy (`test_a_wreck_in_the_way_turns_dumb_rolls_pursuit`). |
| 8 | Retreat or reposition? | Break-off inside `min_range` 380; DISENGAGE at `engage_seconds` 7 (`test_a_faster_rusher_gets_inside_and_is_sidestepped` in `test_missile_corvette.gd`). |
| 9 | Distinct telegraph? | Yellow and glowing tube lamps for `salvo_telegraph` 0.7, red while firing. Never white: aim points are spread along the path and rockets steer, so there is no frozen aim. |
| 10 | Does killing it change the encounter? | No more salvos; rockets already in flight persist (`test_a_rocket_in_flight_survives_its_corvette_dying` in `test_missile_corvette.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: `TargetInfo`, a world-space patrol anchor (`test_open_space_cold_start_begins_idle_and_assault_starts_in_combat` in `test_missile_corvette.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain at 460 px; on a route a `salvo` cue that locks the aim at the telegraph's end (`test_route_actions_ordnance.gd`). |
| 13 | Does its sprite communicate its state? | The `TubeLightL` / `TubeLightR` lamps and the `StateLight` (`test_the_tubes_glow_up_through_the_telegraph_and_flash_per_launch` in `test_missile_corvette.gd`); the hull sprite does not change. It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | None: `max_health` 160, one circle of r 40. |
| 15 | Works alone? | Yes: area denial by itself, with no ally (`test_a_player_in_front_draws_a_telegraph_in_time` in `test_missile_corvette.gd`). |
| 16 | Better combined with? | Fighters (`corvette_fighters`, `heavy_patrol`): they hold their run for its salvo (`test_fighter_reactions.gd`). A Carrier (`carrier_missiles`): its rockets cover the Carrier, and the Carrier's drones are what you can bait them into (`test_escort_bait.gd`). |
| 17 | Deterministic tests? | `test_missile_corvette.gd`, `test_route_actions_ordnance.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** never white (accepted, as above; a route salvo does lock its aim point and shows red from then). Nobody has played the escort bait: the drones hold the line only while they screen (`guard_seconds` after a launch, Open Space) or happen to cross it. An open space attack can start outside the view with no warning (accepted: no off-screen marker is in phase 17's scope).

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Squad reactions (Phase 14 t6, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.6)

Open Space only; with `comms == null` the brain is bit-identical. `_read_comms()` drains the inbox every tick in every phase. A `PLAYER_BOOSTING` read in **HOLD_ARC** forces the
next salvo's kind to DUMB (`_forced_kind`, predicted-path aim; a test-seam force already set wins) and cuts `salvo_cooldown` to at most the new config field
`boost_salvo_cooldown` (1.0 s); TELEGRAPH still needs the launch cone and `_attack_allowed()`. Read in TELEGRAPH, SALVO or any other phase it is consumed and dropped, so a boost
posted in SALVO never fires at HOLD_ARC's entry. Gate: `tests/integration/test_ordnance_reactions.gd`. Nothing here was play-tested.

## Idle profile (Phase 14 t12, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.12)

The shipped `missile_corvette_config.tres` sets **LOOP**: a lopsided patrol ellipse round `patrol_anchor` at the ring's own speed, capped at `max_speed`; it never fires while idle. `config.idle_profile` (an `IdleProfile.Kind`, default `RING` = the brain's own `mover.orbit(...)` line) is built lazily by `EnemyBrain.tick_idle_profile()` on the first IDLE tick (after every draw the brain makes at start, from its own `IdleProfile` rng, so the brain `rng` never moves), reset on IDLE entry and ticked only from `_tick_idle()`: NOTICING, combat and RETURNING never touch it. Open Space only (Assault has no IDLE). Reach is the ring's: within `idle_radius` + 30 px. Gate `tests/integration/test_idle_profile_families.gd` (kind from the shipped config, 60 s reach, the handover rows from two profile moments, the snapping negative control). Nothing in it was play-tested.

## Assault: route actions (Phase 15)

In an Assault level this ship flies an authored route with its brain suspended (`RouteFollower`); it acts only through cues. Actions: **salvo**. `MissileCorvetteRouteActions`; flies at the point locked at the telegraph end.
Actions draw no RNG, aim when they fire and release rounds only with the hull inside the shake-free `EnemyWorld.view_rect()`. Parameters and durations come from `describe()`; see [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md) -> *Cues and route actions*. Open Space is unchanged (the brain).

## Difficulty (Phase 16 t6)

`MissileCorvetteConfig`'s maps, applied to the private copy (route corvettes stay Normal). Judgement numbers, not play-tested.

| Field | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| `salvo_telegraph` (s, floor 0.5) | 0.91 | 0.7 | 0.595 | 0.56 |
| `salvo_period_min` – `salvo_period_max` (s) | 5.2–6.5 | 4.0–5.0 | 3.2–4.0 | 3.0–3.75 |
| `boost_salvo_cooldown` (s) | 1.3 | 1.0 | 0.8 | 0.75 |
| `salvo_lead_step` (s) | 0.15 | 0.25 | 0.3 | 0.3 |
| `swaps_blocked_dumb` (Phase 20 t11) | off | on | on | on |

The four rocket pools grow with the shorter period (`MissileCorvette.difficulty_pool_sizes()`, the root's
`_on_difficulty_applied()`): 3 / 6 / 3 / 4 at Easy and Normal, 6 / 6 / 6 / 6 at Hard and Very Hard. Salvo counts and `salvo_gap`
never move. The Assault deferral bound (`attack_window()` ≤ 1.14 s)
is registered Normal-only (`corvette_assault_deferral`). Gate `test_difficulty_specialists_b.gd`.

**The rockets (t7).** `fire()` applies the corvette's difficulty to each rocket between `acquire()` and `launch()`
(`EnemyRocket.DIFFICULTY_LEVERS`; the turret batteries' rockets do the same with their host's level):

| Rocket field | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| PURSUIT `turn_rate` (rad/s, ceiling 1.76) | 1.2 | 1.6 | 1.76 | 1.76 |
| CLUSTER / WARHEAD `turn_rate` | 0.525 / 0.45 | 0.7 / 0.6 | 0.805 / 0.69 | 0.84 / 0.72 |
| `lead_max` (s, ceiling 1.0) | 0.48 | 0.8 | 0.96 | 0.96 |
| `goes_round_cover` (Phase 20 t11) | off | on | on | on |

On Easy a rocket steers straight at its aim, so hiding behind a wreck or asteroid always works, and a blocked launcher keeps its
plain salvo.

The steering window (`guidance_seconds`), the warhead's `warning_time`, speeds, damage and blast never move. Registry rules
`pursuit_turn_radius` and `rocket_launcher_speed`; gate `test_difficulty_weapons.gd`.
