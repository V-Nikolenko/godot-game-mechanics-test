# Missile Corvette — medium-range rocket launcher

**Status:** Implemented

The Missile Corvette is a wide, slow gunboat that holds a medium range on broad arcs and fires telegraphed salvos of predicted rockets from two nose tubes; its threat is its ordnance, not its hull. Read the tube lamps, get out of the rockets' way or shoot them down, and get behind it, where it cannot aim.

**Concepts:** [enemy rockets](../../projectiles/enemy_rockets/ROCKETS.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [encounters](../../../../docs/game/systems/encounters.md) · [squads](../../../../docs/game/systems/squads.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [projectiles](../../../../docs/game/systems/projectiles.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The Corvette closes to its held range, then circles you on a broad, slow arc with its nose on you. From time to time it picks a kind of rocket, shows a short warning and fires a salvo from its two tubes.

- **Holding the range.** It flies toward you until it is near the range it wants to keep, which is shorter in Assault than in Open Space, and then orbits you on a ring whose radius drifts slowly. It reverses the way round after a few seconds. If you rush it and get inside its inner limit, it blends a break-off into the arc, in the sense the arc already turns, until it is back outside. Its nose follows you at a limited turn rate.
- **The launch cone.** A salvo starts only when you are inside a cone round its nose and its salvo clock has run out. Get behind it faster than it turns and it cannot shoot.
- **Which rocket.** A player close to it gets Delayed Warheads. A player fleeing fast gets Pursuit rockets. A player far away and crossing its line gets Cluster rockets. Anything else gets Dumb rockets, one time in four swapped for Pursuit so the order is not fixed. A Dumb roll with a wreck or asteroid between the hull and you becomes Pursuit, which goes round the cover; this does not happen on Easy. At a player standing in a lit jammer, Pursuit and Cluster rolls become Dumb ([jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md), [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)). A salvo is two Warheads or three rockets of the other kinds.
- **The salvo.** The rockets leave one after another from alternating tubes, the first on the last tick of the warning. A Dumb rocket is aimed along your predicted path, each one a little further ahead than the one before, so the salvo lays a line along where you are heading. Pursuit and Cluster rockets are aimed at the intercept point. A Warhead pair is aimed to either side of the intercept point, across your path. Afterwards it goes back to the arc. It never commits to a charge.
- **Leaving (Assault).** Its engagement budget runs out: it releases the corridor and curves out, and is freed once outside the projectile rectangle. A warning or salvo it has begun finishes first, and a new warning starts only if the budget still covers a whole salvo ([enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md)).
- **Towing.** An ally never tows it while its tubes glow or fire.
- **After death.** It stops firing; rockets already in flight outlive it ([projectiles](../../../../docs/game/systems/projectiles.md)). Rockets are never counted as enemies.
- **In the hub.** It patrols a slow ring round a post, and fires nothing while it does. When you come within sight it stops, turns its nose on you for a beat, and then closes in. Beyond the distance at which it loses you it goes home. It never goes home during a warning or a salvo; a salvo it has begun always lands. The shared rules of waiting, leash, search and return are on [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) and [encounters](../../../../docs/game/systems/encounters.md).

### Telegraphs

The state light is yellow while the warning runs, and the two tube lamps brighten from dark to full. The light turns red as soon as the salvo begins and the lamps flash with every rocket; it goes out afterwards. It never shows white, because the aim points are spread along your path and the rockets steer, so there is no frozen aim ([attack warnings](../../../../docs/game/systems/attack_warnings.md)). On a drawn route the aim is locked at the end of the warning, and the light shows red from then.

### Counterplay

Stay behind its nose, or outside its cone, and it cannot fire. When a salvo comes, leave the line, or shoot rockets down: one shot of yours destroys a rocket. A Pursuit rocket turns for a few seconds and then flies straight, so a late sidestep beats it; a Cluster rocket shot before it splits leaves nothing; stay away from a Warhead's trigger or leave before its blast. Wrecks and asteroids stop Dumb rockets, and on Normal and above they are gone round by guided ones.

**Bait it into an escort.** A rocket's impact hurts any enemy hull, shield or part it meets, and the guided rockets go round wrecks and asteroids, never round a ship. A player who keeps a Carrier's drone between this ship and themself feeds it the salvo, and a couple of rockets kill a drone. It is positional: a drone beside the line still takes the hit, a drone far from it does not, and the drones must be nearer to you than the Corvette is. The rule itself is on [projectiles](../../../../docs/game/systems/projectiles.md#friendly-fire). In Open Space the encounter that brings a Carrier and a Corvette together makes this possible.

### Assault and Open Space

- **Open Space:** the hub idle above; it holds the longer range; it cancels a warning if you get far enough off its nose; a boost brings a quick Dumb salvo (see Encounter use).
- **Assault:** it holds the shorter range, leaves when its budget ends, and never cancels a warning. A mission's Corvettes fly a drawn route with the brain suspended, and fire only on a salvo cue ([enemy routes](../../../../docs/game/systems/enemy_routes.md)).

### Difficulty

The level changes how long the warning lasts, how long the wait between salvos is, how far ahead of you each rocket is aimed, how soon a boost brings a salvo, and how sharply its rockets turn; on Easy a blocked Dumb roll stays Dumb and its rockets do not go round cover. Its hull, damage, speeds, counts and the gap inside a salvo stay the same, and a route Corvette plays as Normal. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md); the rockets' own per-level values are in [enemy rockets](../../projectiles/enemy_rockets/ROCKETS.md).

## Design checklist

**Combat verb:** Can you survive the salvo and get behind it?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A T-shaped hull with a wide shoulder and two tube mouths, drawn 82 × 81 (class 80–112, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | 620 px (`preferred_range`), 460 in Assault (`assault_preferred_range`); breaks contact inside `min_range` 380. |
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

**Known gaps:** never white (accepted, as above; a route salvo does lock its aim point and shows red from then). Nobody has played the escort bait: the drones hold the line only while they screen (`guard_seconds` after a launch, Open Space) or happen to cross it. An Open Space attack can start outside the view with no warning (accepted: no off-screen marker exists). The Design wording and the difficulty values were written from the code and judgement, not from play.

## Stats

Every value is read from `missile_corvette_config.tres` (field named in Setting) unless another file is named. The rocket scenes' own values (damage, blast, speeds) are on [enemy rockets](../../projectiles/enemy_rockets/ROCKETS.md#stats). Distances and ranges in px, times in s, speeds in px/s, turn rates in rad/s.

| Property | Value | Setting |
|---|---|---|
| Health | 160 | `max_health` (the `.tscn` Health node is overwritten in `_apply_config()`) |
| Contact damage | 30 (`ContactHitBox`, COLLISION) | `collision_damage` |
| Top speed | 210 | `max_speed` |
| Acceleration | 240 | `acceleration` |
| Turn rate | 1.2 | `max_turn_rate` |
| Body | one circle, r 40, shared by the body, `HurtBox` and `ContactHitBox` | `missile_corvette.tscn` → `CircleShape2D_mc`; `HULL_RADIUS` in `missile_corvette.gd` |
| Sprite | `missile_corvette.png`, 96 × 96 canvas, drawn 82 × 81 (at most 4 px outside the circle); nose-down | `missile_corvette.tscn` → `Sprite2D`; `sprite_forward_angle` = PI / 2 |
| Tubes | local (−18, 30) and (18, 30), alternating | `missile_corvette.tscn` → `Tubes/TubeL`, `Tubes/TubeR` |
| Held range, Open Space / Assault | 620 / 460 | `preferred_range` / `assault_preferred_range` |
| Inner limit (break-off) | 380 | `min_range` |
| Range drift | 80 (sine, rng period 6–9 s from the first tick) | `range_drift`; `DRIFT_PERIOD_MIN` / `DRIFT_PERIOD_MAX` in `missile_corvette_brain.gd` |
| APPROACH → HOLD_ARC hand-over | within 120 of the held range | `range_tolerance` |
| Arc angular speed | 0.22 (half of it while warning and firing) | `orbit_angular_speed`; `ATTACK_ARC_SCALE` 0.5 |
| Arc reversal interval | 4.0–7.0 | `reversal_min` / `reversal_max` |
| Launch cone | 45° (22.5° either side of the nose) | `launch_cone_deg` |
| Warning cancel (Open Space) | more than 45° off the nose | `launch_cone_deg` × `CANCEL_CONE_FACTOR` 2 |
| Warning (telegraph) | 0.7 | `salvo_telegraph` (floor 0.5) |
| Salvo size | 3 rockets; 2 Warheads | `salvo_count` / `warhead_salvo_count` |
| Gap between rockets | 0.22 | `salvo_gap` |
| Wait between salvos | 4.0–5.0 (from spawn and after each salvo) | `salvo_period_min` / `salvo_period_max` |
| Dumb lead step | 0.25 (each rocket aimed this much later) | `salvo_lead_step` |
| Warhead pair offset | 90 either side, so 180 apart | `warhead_offset` |
| Warhead range | closer than 420 | `warhead_range` |
| Cluster range | beyond 700, with you crossing | `cluster_min_range` |
| Pursuit flee speed | you at 300 or faster, moving away | `pursuit_flee_speed` |
| Dumb swapped for Pursuit | 1 in 4 | `DUMB_SWAP_CHANCE` in `missile_corvette_brain.gd` |
| Blocked Dumb swapped for Pursuit | on (off on Easy) | `swaps_blocked_dumb` |
| Boost reaction (Open Space) | next salvo Dumb, wait cut to at most 1.0 | `boost_salvo_cooldown` (`missile_corvette_config.gd` default) |
| Longest started salvo | 1.14 | `attack_window()`: `salvo_telegraph` + (larger salvo − 1) × `salvo_gap` |
| Assault budget | 7.0 | `engage_seconds` |
| Assault exit speed | 280 | `exit_speed` |
| Hub sight / lose radius | 720 / 1500 (above 820 = `preferred_range` + `range_drift` + `range_tolerance`) | `perceive_radius` / `lose_radius` |
| Hub notice beat | 0.35 | `notice_time` |
| Hub patrol ring | radius 150, speed 0.5 | `idle_radius` / `idle_speed` |
| Hub idle profile | LOOP | `idle_profile` 1 (`IdleProfile.Kind`) |
| Hazard profile | avoidance 0.7, margin 80, resistance 0.4 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Wreck | chance 0.5, medium, 0.5 of them explosive | `wreck_chance`, `wreck_size` 1, `explosive_wreck_chance` |
| Encounter cost | 5 | `threat_cost` |
| Escort bait | a drone 50 beside the rocket's line still takes the hit, one 250 beside it does not; Pursuit rocket impact 18 and Dumb 16, so two rockets kill a 30 HP drone | `BESIDE` / `WIDE` in `tests/integration/test_escort_bait.gd`; `impact_damage` in `pursuit_rocket.tscn` / `dumb_rocket.tscn`; `max_health` in `swarm_drone_config.tres` |
| Rocket pools | 3 / 6 / 3 / 4 (Dumb / Pursuit / Cluster / Warhead) | `DumbPool`, `PursuitPool`, `ClusterPool`, `WarheadPool` in `missile_corvette.tscn`, sized by `EnemyRocketScenes.pool_size_for()` |
| Rocket clear radius | 40 | `rocket_clear_radius()` → `HULL_RADIUS` |
| Route tail | 7 s (the Delayed Warhead's life) | `ordnance_tail` in `missile_corvette_route_actions.gd` (`rocket_tail()`) |

### Per level

Applied to the private copy of the config; a route Corvette plays as Normal. The rockets' own turn rates and lead per level are on [enemy rockets](../../projectiles/enemy_rockets/ROCKETS.md#stats).

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Warning (s, floor 0.5) | 0.91 | 0.7 | 0.595 | 0.56 | `salvo_telegraph` |
| Wait between salvos (s) | 5.2–6.5 | 4.0–5.0 | 3.2–4.0 | 3.0–3.75 | `salvo_period_min` – `salvo_period_max` |
| Boost reaction wait (s) | 1.3 | 1.0 | 0.8 | 0.75 | `boost_salvo_cooldown` |
| Dumb lead step (s) | 0.15 | 0.25 | 0.3 | 0.3 | `salvo_lead_step` |
| Blocked Dumb becomes Pursuit | off | on | on | on | `swaps_blocked_dumb` (`DIFFICULTY_VALUES`) |
| Rocket pools (Dumb / Pursuit / Cluster / Warhead) | 3 / 6 / 3 / 4 | 3 / 6 / 3 / 4 | 6 / 6 / 6 / 6 | 6 / 6 / 6 / 6 | `MissileCorvette.difficulty_pool_sizes()` |

Salvo counts and the gap inside a salvo never move. The Assault deferral bound (1.14 s) is registered for Normal only (`corvette_assault_deferral`). Gate `test_difficulty_specialists_b.gd`.

## Implementation

### Scene

`missile_corvette.tscn` with `missile_corvette.gd` (`MissileCorvette`) at the root, configured by the flat `MissileCorvetteConfig` in `missile_corvette_config.tres` (it applies the config in `_apply_config()` and overwrites the `.tscn` Health node). The children are `Sprite2D`, `HurtBox`, `ContactHitBox`, `Tubes` (`TubeL`, `TubeR` markers and `TubeLightL`, `TubeLightR` lamps, which are code-glow sprites), an `EnemyMover`, the `Brain`, a `StateLight` and four `BulletPool`s (`DumbPool`, `PursuitPool`, `ClusterPool`, `WarheadPool`).

- **Launcher API:** `MissileCorvette.fire(kind, aim_point) -> EnemyRocket` takes a rocket from that kind's pool at the next tube, alternating, applies the corvette's difficulty to it, and calls `launch(dir, aim_point, self)`. It sets no other rocket field; arming, speeds and damage are the rocket's own. It returns null, counted in `rockets_refused`, when the pool is exhausted. `launch_velocity()` is `velocity` under AI and the position change observed per physics tick (`SceneTree.physics_frame`) while a route drives it; `rocket_clear_radius()` is 40, so a rocket arms only once clear of the hull.
- **Pools:** direct root children with `persist_after_owner_death`, sized by `EnemyRocketScenes.pool_size_for(kind, config)`; they only grow when a difficulty shortens `salvo_period_min`. Rockets in flight outlive the corvette.

### Brain and phases

`MissileCorvetteBrain` (`Phase { APPROACH, HOLD_ARC, TELEGRAPH, SALVO, DISENGAGE, IDLE, NOTICING, RETURNING }`; `enter_phase()` is the one place a transition happens; `start_engaged` and `force_next_kind(kind)` are test seams). It requests only: `arrive`, `orbit`, `request_velocity`, `face_toward` and `release_constraint()` on DISENGAGE, all through `EnemyMover`. The held range `held_range()` is `preferred_range` in Open Space and `assault_preferred_range` in Assault.

- **Hub idle (Open Space only):** `AnchorIdle` runs ahead of the phase dispatch. IDLE flies the shipped LOOP profile; NOTICING stops and faces the player for `notice_time` (the salvo clock restarts), then APPROACH; RETURNING `arrive`s at the anchor (`patrol_anchor`, default the spawn point), then IDLE. A change out of TELEGRAPH or SALVO is retried each tick, so a started salvo always lands. `start_engaged` skips the idle; Assault ignores it and builds no `AnchorIdle`.
- **APPROACH:** `arrive` at the held range along the line to the player; HOLD_ARC once within `range_tolerance` of it.
- **HOLD_ARC:** `Steering.orbit` about the player at the held range plus a drift of `range_drift` × a sine, `orbit_dir` ±1 flipped every `reversal_min`–`reversal_max`. Inside `min_range` it adds `Steering.break_contact` with side `-orbit_dir` (the sense the arc turns) until back outside, then re-syncs the orbit to its bearing. The nose tracks the player through `face_toward`, independent of travel. A TELEGRAPH starts when `salvo_cooldown` has run out, `_attack_allowed()` and the player is inside the cone.
- **Kind:** `choose_kind(distance, player_speed, radial_speed)` checks in order: closer than `warhead_range` → WARHEAD; fleeing at `pursuit_flee_speed` or faster → PURSUIT; beyond `cluster_min_range` and crossing → CLUSTER; else DUMB. `_roll_kind()` then swaps DUMB for PURSUIT one time in four (rng), turns a PURSUIT or CLUSTER into DUMB when the player stands in a lit jammer (`Hazards.jammer_at`), and otherwise turns a DUMB with a blocked line (`CoverDetour.shot_is_blocked`, with `swaps_blocked_dumb`) into PURSUIT. A forced kind stays as forced, and the draws are the same either way. `salvo_size(kind)`: 2 Warheads, else 3.
- **TELEGRAPH:** `StateLight` CHARGING, tube lamps ramp 0 → 1 over `salvo_telegraph`, the arc at half speed. Open Space cancels back to HOLD_ARC if the player is outside twice the cone; Assault never does.
- **SALVO:** a `BurstClock` of `salvo_size` rockets `salvo_gap` apart through `fire()`, the first on the telegraph's last tick; `StateLight` ARMED, lamps flash per launch down to `SALVO_GLOW_FLOOR` 0.35 between. Aim points (`_aim_point(i)`): DUMB rocket *i* at `predicted_position(intercept time + i × salvo_lead_step)`; PURSUIT and CLUSTER at the intercept point; WARHEAD *i* at the intercept point ± `warhead_offset` across the player's path (fixed once per salvo at SALVO entry). Then HOLD_ARC, light OFF.
- **DISENGAGE (Assault):** budget `engage_seconds` → release the corridor, curve out at `exit_speed`, freed outside the projectile rect. A started TELEGRAPH or SALVO finishes first (at most `attack_window()`); a TELEGRAPH starts only with `budget.remaining() >= attack_window() + 0.05`.
- **Tow:** `accepts_tow()` is false in TELEGRAPH and SALVO.

### Weapons

Four pools of the shared [enemy rockets](../../projectiles/enemy_rockets/ROCKETS.md): the Corvette fires all four kinds. `fire()` applies the corvette's difficulty (`EnemyRocket.DIFFICULTY_LEVERS`) between `acquire()` and `launch()`. `EnemyRocketScenes.export_of()` gives the brain each kind's `cruise_speed` for its intercepts. Registry rules `pursuit_turn_radius` and `rocket_launcher_speed`; gate `test_difficulty_weapons.gd`. A rocket's impact hurts any enemy hull it meets, so the escort bait is a property of the rocket, not of the Corvette (`test_escort_bait.gd`, `tests/unit/test_cover_detour.gd`: never round a ship).

### Route actions

A route corvette (`RouteFollower`) is suspended and fires only on a cue. `missile_corvette_route_actions.gd` (it declares no class; [enemy routes](../../../../docs/game/systems/enemy_routes.md), [code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)) accepts one action:

`salvo(kind DUMB | PURSUIT | CLUSTER | WARHEAD, count 0 = the brain's salvo_size(kind), gap −1 = salvo_gap, telegraph −1 = salvo_telegraph, lead 0)`.

CHARGING light and brightening tube lamps through the telegraph; at its end the aim locks on `aim_point(lead)` (ARMED), and rocket *i* leaves at telegraph + *i* × gap from alternating tubes, every one at the locked point (a WARHEAD pair ± `warhead_offset` across the hull-to-lock line). Light OFF and lamps dark after, or on cancel. Nothing leaves while the hull is outside the shake-free view. `launch_velocity()` still reads the observed per-tick motion, so a moving route corvette never hits itself. `ordnance_tail` is 7 s. Gate `tests/integration/test_route_actions_ordnance.gd`.

### Encounter use

In the Open Space hub the corvette is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. The tether, track grace, search, leash and regroup slot are the shared rules of [encounters](../../../../docs/game/systems/encounters.md); with `tether == null` (Assault, any test that builds the brain alone) it behaves as without them. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`.

Its patrol is `missile_corvette` (one Corvette at 1900, bearing 315°, sees 720, loses 1500, leash 2300, threat 5), on the hub map ([open space](../../../../docs/architecture/modules/open_space.md)). It also joins the dynamic encounters `heavy_patrol`, `corvette_fighters`, `strike_group` and `carrier_missiles` (threat 21, never rolled on Easy), which brings the Corvette and a Carrier together.

| Message | Posts / reads | What the corvette does |
|---|---|---|
| `BEGIN_ATTACK` | posts, on entering TELEGRAPH, with the first aim point and direction | read by a Fighter, which holds its run for the salvo ([squads](../../../../docs/game/systems/squads.md#what-each-message-does)) |
| `PLAYER_BOOSTING` | reads | in HOLD_ARC it forces the next salvo's kind to DUMB (a test-seam force already set wins) and cuts `salvo_cooldown` to at most `boost_salvo_cooldown`; TELEGRAPH still needs the cone and `_attack_allowed()` |

`_read_comms()` drains the inbox every tick in every phase. A `PLAYER_BOOSTING` read in TELEGRAPH, SALVO or any other phase is consumed and dropped, so a boost posted in SALVO never fires at HOLD_ARC's entry. With `comms == null` the brain is bit-identical. Gate `tests/integration/test_ordnance_reactions.gd`. The idle profile is built lazily by `EnemyBrain.tick_idle_profile()` on the first IDLE tick, reset on IDLE entry, and ticked only from `_tick_idle()`; its reach is the ring's `idle_radius` + 30 px. Gate `tests/integration/test_idle_profile_families.gd`.

### Spawning

WaveBuilder method `b.missile_corvette()` (const `MISSILE_CORVETTE`), see [enemy roster](../../../../docs/enemy-roster.md). Level 1's three Corvettes are route spawns of `level_1_layout.tscn` with the brain suspended, firing on `salvo` cues ([assault levels](../../../../docs/architecture/modules/assault_levels.md)). **Never in an `ENEMIES_CLEARED` section:** its rockets persist in the enemy container and hold the section open (lint `clears_in_time`, `test_layout_lint.gd`).

### Tests

`tests/integration/test_missile_corvette.gd`, `test_enemy_rockets.gd`, `test_enemy_dual_mode.gd`, `test_sector_hub_patrol.gd`, `test_route_actions_ordnance.gd`, plus the roster rows in `test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd` and `test_base_enemy.gd`.

`test_missile_corvette.gd` covers:

- **The shell:** pool sizes 3 / 6 / 3 / 4, pinned and equal to `pool_size_for`; `fire()` alternating tubes without touching a rocket field; `launch_velocity()` observed per physics tick; the Assault budget exit. The row for the corvette flying into its own rockets lives on a route, in `test_route_actions_ordnance.gd`.
- **The fight, hand-ticked in both harnesses:** range held on a broad arc from 1200 px; a 200 px/s rush kept at bay and a 350 px/s one sidestepped by the break-off; orbit reversals; no salvo at a player behind the nose (with an in-front control); salvo shape per kind (3 / 3 / 3 / 2 at `salvo_gap` after `salvo_telegraph`, CHARGING → ARMED → OFF, tow refused); Dumb aim points along the predicted path; the kind choice and the 1-in-4 swap; the Warhead pair 180 px across the path; the Assault gate at 1.2 / 1.17 / 1.0 s and the deferral bound; the Open Space-only cancel; the tube glow and the turn inequality.

**A row that counts random draws** must let the brain make its start-up draws first (for example `brain.enter_phase(MissileCorvetteBrain.Phase.TELEGRAPH)` once), then save `brain.rng.state`.

### Files

```text
missile_corvette/
├── ENEMY.md
├── missile_corvette.tscn / .gd           MissileCorvette (fire, launch_velocity, rocket_clear_radius)
├── missile_corvette_brain.gd             MissileCorvetteBrain (APPROACH, HOLD_ARC, TELEGRAPH, SALVO, DISENGAGE, IDLE, NOTICING, RETURNING)
├── missile_corvette_route_actions.gd     the `salvo` cue (declares no class)
└── missile_corvette_config.gd / .tres    MissileCorvetteConfig
```

Rockets: `assault/scenes/projectiles/enemy_rockets/` (`EnemyRocket`, `EnemyRocketScenes`, five scenes).
