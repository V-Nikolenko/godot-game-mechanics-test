# Ram Corvette — armoured charger

**Status:** Implemented

The Ram Corvette is a heavy charger wearing three breakable armour plates: bullets glance off it, rockets and heavy shots knock the plates off one at a time, and only then does its hull take damage. Open the plates, then sidestep the charge: touching it hurts and shoves you away.

**Concepts:** [health and armour](../../../../docs/game/systems/health_and_armour.md) · [destructible parts](../../../../docs/game/systems/destructible_parts.md) · [projectiles](../../../../docs/game/systems/projectiles.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [encounters](../../../../docs/game/systems/encounters.md) · [squads](../../../../docs/game/systems/squads.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [hazards](../../../../docs/game/systems/hazards.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The Ram closes on you, brakes, turns its nose onto where you are going, winds up and charges in a straight line past that point. After the charge it turns wide and tries again.

- **Approach.** It flies straight at you until it is inside its charge range. In Open Space it aims for a point a little ahead of you. In Assault it aims for that point offset to one side of you (the side it is on; a ship spawned dead centre takes the roomier half of the corridor, then a seeded coin) and above or below you, so the charge comes in on a diagonal.
- **The attack gate.** In Assault it only starts a line-up when the engagement budget still covers the whole line-up, so a line-up always becomes a wind-up before the budget runs out.
- **A gravity well as an anvil.** With a gravity well near you, it tries to take the spot behind you on the line from the well through you, so that its charge and the shove it gives drive you into the well. One Ram claims a well; if the spot is not usable, or it cannot get there in time, it gives the well up and approaches as if there were none. In Assault it only tries when the budget is long enough, which the shipped budget is not. The pull is the rule of [hazards](../../../../docs/game/systems/hazards.md).
- **Line-up.** It brakes hard and turns its nose onto the aim: the point you will be at when the charge arrives, led by a time that grows with your distance. It ends early once it points close enough and has almost stopped.
- **Wind-up.** It creeps forward while its plates glow brighter. For the first part of the wind-up the aim keeps following you; then the aim freezes and stays frozen through the charge.
- **Charge.** It boosts along the frozen aim, a good way past the point where you were aimed at, and never longer than a fixed time. It is never re-aimed.
- **Wide turn.** After the charge it turns toward you at cruise speed while the glow fades. When it faces you closely enough, or after a time, it lines up again if it is in range and the gate is open, else it approaches. A miss never hurts it.
- **Stagger.** A plate broken during the line-up or the wind-up cancels the charge: it stops, its light blinks, and it lines up again. A plate broken during the charge or a stagger changes nothing.
- **Exposed.** Once the last plate is gone it is faster, its contact hurts harder but only during the charge, and while you hold your nose on it from inside a fixed distance it strafes out of your aim line. Its light blinks once.
- **Leaving (Assault).** When its budget runs out, it leaves at once if it is approaching, lining up or turning. If it is winding up, charging or staggering, it first finishes that: after a charge it flies straight on along the charge heading until it is out of the world; after a stagger it takes the nearest edge. See [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md).
- **Contact.** Armoured, it hurts and shoves you in every phase. Exposed, it hurts only during the charge and does not shove. It never hurts itself. On a drawn route it stays armed for the whole route.
- **In the hub.** It circles a post in short bursts and never charges while doing so. When you come within sight, it stops, blinks, faces you and then approaches. Beyond the distance at which it loses you it goes home. It never turns for home during a wind-up or a charge: if you leave while it is committed, the charge may carry it back to its post, and it then settles into the circling. The shared rules of waiting, leash, search and return are on [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) and [encounters](../../../../docs/game/systems/encounters.md).

### Armour

The Ram is a rule about what a hit does, not a smaller target: its hurtbox is full-size and the armour deflects.

- **Three plates**, one on the nose and one on each side, each a separate small target with its own health. A rocket of either side breaks a plate, as does the player's Sniper Shot; anything else glances off with a flash. A plate resolves a hit once, so the later rockets of a volley fly on to the next plate. The rule is on [health and armour](../../../../docs/game/systems/health_and_armour.md#deflection-and-breakable-plates).
- **The hull while any plate lives** refuses every hit, the direct ones from beams, boosts, novas and dashes too, with a flash. Shots that cross it are not used up, so rockets fly on to a plate, and a beam stops at the hull.
- **Exposure is deferred** to the end of the step in which the last plate breaks, so a rocket that breaks the last plate while overlapping the hull cannot also land on it. Then the contact damage rises and the shove stops.
- **Homing rockets** steer at the live plate nearest to them, else at the hull. One homing volley of three strips all three plates of a lone Ram; a frontal warhead volley strips only the front plate, because the side plates' inner edge lies beyond the outer warheads' reach.
- **Ship modules.** The EMP Blast skips it. The engine boost is deflected while it is armoured and takes it once exposed.
- **Scrap.** Each plate that breaks throws off a fragment of scrap that moves away from the hull, hurts what it touches and stays harmless to the Ram until it is clear of the hull. The numbers are on [the wreck page](../../hazards/wreck/HAZARD.md); the rule is on [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md).

### Telegraphs

The plates glow and the state light is yellow through the wind-up; from the tick the aim freezes, the light turns white until the end of the charge ([attack warnings](../../../../docs/game/systems/attack_warnings.md)). A stagger blinks the light. A broken plate disappears from the hull. On a drawn route the plates glow across the whole warning and stay lit through the flight; the light is yellow, then white from the lock, then off.

### Counterplay

Break the plates with rockets or Sniper Shots, and sidestep the charge: it flies straight at a point fixed before it started, so any move across the line beats it. Break a plate while it lines up or winds up and the charge is cancelled. A miss costs it a wide turn, and getting behind it between charges is the answer to its lack of rear defence. Exposed, it hits harder and moves faster, but its shove is gone, and it strafes out of your aim, so keep the shots coming.

### Assault and Open Space

- **Open Space:** the ship runs its brain, approaches on an intercept, circles a post in the hub, and uses a gravity well when one is near you.
- **Assault:** the approach is diagonal, the engagement budget limits the visit, and the ship leaves when the budget ends. With the shipped budget it never uses a gravity well. A mission's Rams fly a drawn route with the brain suspended and charge only on a cue ([enemy routes](../../../../docs/game/systems/enemy_routes.md)); a route Ram always charges at its normal charge speed, never the faster exposed one.

### Difficulty

The level changes how long the wind-up is, how far ahead of you the aim leads, how fast the aim tracks you, how long the line-up is allowed to last, and how long a stagger lasts; the floors keep a dodge window. Hull, plates, damage, speeds and ranges stay the same, and a route Ram plays as Normal. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

> **Undecided:** the Ram is immune to the EMP Blast module, but an EMP zone and a placed EMP mine stun it like any other ship. Whether the immunity should hold against zones and mines as well is open ([jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md#emp-on-enemies)).

## Design checklist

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

**Known gaps:** a route Ram always charges at `charge_speed`, never the faster exposed speed (accepted: the cue owns the timing); no rear defence, it can only turn to face a player behind it (accepted: getting behind it between charges is the counterplay). An Open Space attack can start outside the view with no warning (accepted: no off-screen marker exists). The Design wording and the difficulty values were written from the code and judgement, not from play.

## Stats

Every value is read from `ram_corvette_config.tres` (field named in Setting) unless another file is named; a field it does not set keeps the default in `ram_corvette_config.gd`. Distances in px, times in s, speeds in px/s, turn rates in rad/s.

| Property | Value | Setting |
|---|---|---|
| Hull health | 120; takes damage only once all three plates are gone | `max_health` |
| Plate health | 50 each; a player homing rocket (100), a player warhead (50) or one Sniper Shot pair (2 × 40) breaks one | `plate_health`; `damage` in `homing_missile.tscn`, `warhead_missile.tscn`, `sniper_shot.tres` |
| Plate placement | front on the nose (0°), left and right at ±100°; each a capsule hurtbox | `ram_corvette.tscn` → `Plates/PlateFront`, `PlateLeft`, `PlateRight` |
| Warhead volley reach | a side plate's inner edge lies about 27 from the hull centre and the outer warheads reach 23, so a frontal volley strips only the front plate; a homing volley of 3 strips all three | measured; `ram_corvette.tscn` plate shapes; `warhead_missile.tscn` |
| Contact, armoured | 50 in any phase, with a shove of 260 | `collision_damage`, `armor_shove_speed` |
| Contact, exposed | 60, during CHARGE only, no shove | `exposed_collision_damage` |
| Cruise speed / acceleration | 280 (exposed 340) / 500 | `cruise_speed` (`exposed_cruise_speed`) / `acceleration` |
| Turn rate | 2.2 | `max_turn_rate` |
| Charge speed | 620 (exposed 700; a route Ram never uses the exposed value) | `charge_speed` (`exposed_charge_speed`) |
| Exit speed (Assault) | 560 | `exit_speed` |
| Engagement budget (Assault) | 4.0 | `engage_seconds` |
| Charge range | 420 | `engage_range` |
| Assault side offset | 240 | `assault_side_offset` |
| Open Space intercept lead | 0.5 | `INTERCEPT_LOOKAHEAD` in `ram_corvette_brain.gd` |
| Attack gate margin | 0.05 over the line-up cap | `ATTACK_GATE_MARGIN` in `ram_corvette_brain.gd` |
| Line-up | at most 0.5; brakes at 1600; ends early within 8° and at a crawl | `line_up_cap`, `braking`, `line_up_tolerance_deg` |
| Aim lead | clamped lead time between 0.15 and 0.6 of the charge | `lead_min`, `lead_max` |
| Wind-up | 0.65; creep 20; the aim tracks at 0.8 for the first 60 % and then freezes | `wind_up_seconds`, `crawl_speed`, `windup_track_rate`, `windup_track_fraction` |
| Charge overshoot / longest charge | 220 past the point / 1.45 | `overshoot`, `charge_max_time` |
| Wide turn | 1.4 at cruise; the glow fades over 0.3; ends within 30° of the player or after 4 | `wide_turn_rate`, `glow_fade_seconds`, `wide_turn_exit_angle_deg`; `WIDE_TURN_CAP` in `ram_corvette_brain.gd` |
| Stagger | 0.4 | `stagger_seconds` |
| Exposed evasion | when your nose is within 20° of it and inside 600: strafes at 180 | `evade_cone_deg`, `evade_range`, `evade_speed` |
| Assault expiry wait | at most 0.65 + 1.45 = 2.1 (wind-up plus charge) | `wind_up_seconds` + `charge_max_time` |
| Well station | claims a well within 600 of you; stands 300 behind you on the well's line; refused when off the line by more than 30°; enters LINE_UP within 90 of the station; gives up after 4.0 plus the trip (distance over `cruise_speed`); in Assault only when the budget is at least 4.0 + the line-up cap | `well_use_range`, `well_standoff`, `well_cone_deg`, `well_station_tolerance`, `well_setup_max` |
| Hub sight / lose radius | 600 / 1300 (at least 1226: `engage_range` + `overshoot` + 2 × `exposed_cruise_speed` / `wide_turn_rate` + 100, asserted from the fields) | `perceive_radius` / `lose_radius` |
| Hub notice beat | 0.35 (`notice_time` default) | `notice_time` |
| Hub patrol ring | radius 150, speed 0.5 | `idle_radius` / `idle_speed` |
| Hub idle profile | BURSTS, preset ENGINE_TEST: hop, hold 0.4–0.8, then a 0.4 surge along the ring, capped at `cruise_speed` | `idle_profile` 3, `idle_burst_preset` 1 |
| Body | one circle, r 34, shared by the body, the root hurtbox (default `DefenseProfile`, mask 1121) and the contact box; the plates reach 42 px, an 84 px ship | `ram_corvette.tscn` → `CircleShape2D_rs` |
| Sprite | `ram_corvette.png`, 84 × 84, nose-down, no plates painted on; each plate's `Sprite` shows `ram_plate_front.png` (front) or `ram_plate_side.png` (right; the left plate sets `flip_h`), tinted by `ArmorPlate.set_glow()`; steel-blue edge light on the outline so it reads against space | `ram_corvette.tscn` |
| Scrap per plate | one fragment: 200 outward, slowing by 120 per second, 3.0 s, contact 12, no line-of-sight block | `ram_fragment.tscn` (see the wreck page) |
| Hazard profile | avoidance 0.5, margin 60, resistance 0.5 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Wreck | chance 0.5, medium, explosive chance 0 | `wreck_chance`, `wreck_size` 1, `explosive_wreck_chance` (default) |
| Encounter cost | 4 | `threat_cost` |

### Per level

Applied to the private copy of the config; a route Ram plays as Normal. The floors keep the post-freeze window at 0.25 s or more and the hard brake inside the line-up (registry rules `ram_worst_case`, `ram_post_freeze`, `ram_hard_brake`). An Easy wind-up plus charge is 2.295 s, longer than the Assault deferral bound; that is safe because a mission's Rams are route ships and always play as Normal (registry rule `ram_assault_deferral`, Normal only).

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Wind-up (s, floor 0.625) | 0.845 | 0.65 | 0.625 | 0.625 | `wind_up_seconds` |
| Lead minimum (s) | 0.09 | 0.15 | 0.18 | 0.18 | `lead_min` |
| Wind-up tracking (rad/s) | 0.48 | 0.8 | 0.96 | 0.96 | `windup_track_rate` |
| Line-up cap (s, floor 0.42) | 0.7 | 0.5 | 0.42 | 0.42 | `line_up_cap` |
| Stagger (s) | 0.56 | 0.4 | 0.32 | 0.28 | `stagger_seconds` |

`lead_max` 0.6 (the charge's worst case) and `windup_track_fraction` 0.6 (the dodge window) never move. Gate `test_difficulty_specialists_a.gd`.

## Implementation

### Scene

`ram_corvette.tscn` with `ram_corvette.gd` (`RamCorvette`) at the root, configured by the flat `RamCorvetteConfig` in `ram_corvette_config.tres`. Children: `Sprite2D`, the root `HurtBox` and `ContactHitBox`, `Plates/PlateFront`, `Plates/PlateLeft` and `Plates/PlateRight` (each an `ArmorPlate`, `global/components/armor_plate.gd`, with its own capsule `HurtBox` on layer 512, mask 96, a `Health` and a `Sprite`), an `EnemyMover` and the `Brain`. Group `enemies`.

- **Plates.** A rocket, or a projectile that answers `is_high_impact()` (the Sniper Shot), damages a plate; anything else is `deflected`. Each plate resolves a hit once (`ArmorPlate._resolve`).
- **The hull while a plate lives:** `is_armored()` and `deflects_hit()` are true, so no player projectile crossing it is consumed; `_on_received_damage` refuses every hit with a flash and `armor_deflected(damage)`, which also covers the direct emitters (beam, engine boost, nova, dash); `is_laser_blocking()` is true.
- **Exposure** is deferred (`call_deferred("_expose")`); then `armor_broken` fires.
- **Homing:** `homing_point(from)` is the live plate nearest the rocket, else the hull centre.
- **Scrap:** `RamCorvette._throw_fragment()` spawns a `DebrisFragment` (`assault/scenes/hazards/wreck/ram_fragment.tscn`) by the deferred `spawn_into` into the `HazardContainer` (none: no fragment). Its `source` is the Ram and `source_clear_radius` the hull radius plus the fragment's, so its contact box stays disarmed until it is clear of the hull. The plate breaks exactly as without it.
- **Signals:** `armor_deflected(damage: int)`, `plate_broken(plate_name: StringName)`, `armor_broken`.
- **Ship modules.** `EmpBlastModule._IMMUNE_CLASSES` lists `RamCorvette`, so the EMP Blast skips it. Every other EMP source reaches `BaseEnemy.apply_emp()`, which the Ram does not override, so a zone or mine stuns it (the open question under Design). The engine boost's immune list does not hold it.
- **Mover:** `EnemyMover` AUTO. The script has no `_physics_process`.
- **Contact:** `ContactProfile` mode ARMOR, armed at setup, never detonates and never hurts its owner. Armoured it stays armed in every phase; exposed, the brain arms it only during CHARGE.
- **Death:** `BaseEnemy` emits `died`; points are on [scoring](../../../../docs/game/systems/scoring.md#base-points).

### Brain and phases

`RamCorvetteBrain`, `Phase { APPROACH, LINE_UP, WIND_UP, CHARGE, WIDE_TURN, DISENGAGE, STAGGER, IDLE, NOTICING, RETURNING }` (the hub phases are the last three), the `enter_phase()` seam and `phase_changed(new_phase: int)`.

- **APPROACH** at `cruise_speed` until within `engage_range`. Open Space: an intercept 0.5 s ahead. Assault: the same point offset `assault_side_offset` beside the player and above or below it, so the charge is diagonal (above-screen spawns: 28–43° off vertical).
- **Attack gate:** LINE_UP only with `budget.remaining() >= line_up_cap + ATTACK_GATE_MARGIN` (INF in Open Space).
- **Well station** (both modes; `well_*` fields of `RamCorvetteConfig`): at the top of APPROACH, with a gravity well registered (`Hazards.count() > 0`) and no ticket, the Ram looks for the nearest `kind == &"gravity_well"` whose centre is within `well_use_range` of the player and claims it (`HazardInfo.try_claim`; one Ram per well). In Assault it only tries while `budget.remaining() >= well_setup_max + line_up_cap`, so with the shipped 4.0 s `engage_seconds` it never does there: a lever for a longer budget, not a bug. The station is `S = P + (P - W)^ * well_standoff`, corridor-clamped in Assault; a clamped `S` closer than `well_station_tolerance` to P, or off the well's line by more than `well_cone_deg`, is refused at once (`well_refused`, ticket released, APPROACH continues as without a well, `_choose_side()` unchanged). With a ticket APPROACH `seek`s `S` (recomputed each tick; the avoidance stage steers round the well) and enters LINE_UP only inside `engage_range` **and** within `well_station_tolerance` of `S`. LINE_UP, WIND_UP and CHARGE are unchanged: the aim now points across the player at the well, and the ARMOR shove (owner to target) drives the player toward it. The ticket is released on WIDE_TURN (which also clears `well_refused`), STAGGER, DISENGAGE and the hub idle phases, when the well leaves `well_use_range` or is freed, and after `well_setup_limit` in APPROACH without reaching `S` (then `well_refused`). The limit is `well_setup_max` **plus the trip**: the straight-line distance to `S` at claim time over `cruise_speed`, because a Ram 900 px out on the far side of the well cannot cover its 1200 px detour in 4 s. No well: no lookup, no rng draw, no change (level 1 has none).
- **LINE_UP** (at most `line_up_cap`): brakes hard (`braking`, written to the mover only in LINE_UP, WIND_UP and STAGGER) and turns its nose onto the aim, P̂ = the player `clamped_lead_time(d, charge speed, lead_min, lead_max)` ahead, clamped to the corridor. Ends early once within `line_up_tolerance_deg` and at a crawl.
- **WIND_UP** (`wind_up_seconds`): a `crawl_speed` creep along the aim, every live plate's glow ramps to 1, `StateLight` CHARGING. The aim tracks P̂ at `windup_track_rate` for the first `windup_track_fraction`, then freezes (`charge_dir`, `charge_point`) and the light turns COMMIT (white) for the rest of the wind-up and the charge.
- **CHARGE:** `mover.boost` along the frozen aim to `overshoot` past the point, never longer than `charge_max_time`. `StateLight` COMMIT. Never re-aimed.
- **WIDE_TURN:** the heading turns toward the player at `wide_turn_rate` at cruise; the glow fades over `glow_fade_seconds`. Within `wide_turn_exit_angle_deg` of the player (or after `WIDE_TURN_CAP`) goes to LINE_UP if in range and the gate is open, else APPROACH.
- **STAGGER** (`stagger_seconds`): a plate broken in LINE_UP or WIND_UP cancels the charge; it stops, the light blinks, then lines up again. A plate broken in CHARGE or STAGGER changes nothing.
- **Exposed** (`armor_broken`): cruise `exposed_cruise_speed`, charge `exposed_charge_speed`, contact armed only during CHARGE; in APPROACH and WIDE_TURN, while the player's nose is within `evade_cone_deg` of it and inside `evade_range`, it strafes out of the aim line at `evade_speed` (`evade_nudge`). The light blinks once.
- **Assault expiry:** in APPROACH, LINE_UP and WIDE_TURN it disengages that tick (nearest edge); in WIND_UP, CHARGE and STAGGER it waits (`disengage_pending`, at most 0.65 + 1.45 = 2.1 s): after a charge it flies straight on along the charge heading at `exit_speed` until out of the world rect; after a stagger it takes the nearest edge.
- **Hub idle (Open Space only;** `budget.active == false` and not `start_engaged`; Assault starts in combat and builds no `AnchorIdle`). `patrol_anchor` (default: the spawn position), `start_engaged` (test seam) and `anchor_idle`. IDLE runs the shipped BURSTS profile and never lines up, winds up or charges (its ARMOR contact stays armed, as at all times); NOTICING (`notice_time`) stands, blinks, faces the player, then APPROACH; RETURNING `arrive`s at the anchor, then IDLE. Entering any of the three clears the glow, the light and the aim. **RETURNING never interrupts WIND_UP or CHARGE**: it is retried every tick. If the player leaves while the Corvette is committed, the retained `AnchorIdle` state may reach IDLE (the charge carried it back within `idle_radius` of the anchor) and it then settles straight into IDLE without a RETURNING phase; the ring orbit brings it home.
- **Idle profile:** the shipped config sets BURSTS with `idle_burst_preset` ENGINE_TEST. `config.idle_profile` (an `IdleProfile.Kind`, default `RING`, the brain's own `mover.orbit(...)` line) is built lazily by `EnemyBrain.tick_idle_profile()` on the first IDLE tick (after every draw the brain makes at start, from its own `IdleProfile` rng, so the brain `rng` never moves), reset on IDLE entry and ticked only from `_tick_idle()`: NOTICING, combat and RETURNING never touch it. Reach is the ring's: within `idle_radius` + 30 px. Gate `tests/integration/test_idle_profile_families.gd` (kind from the shipped config, 60 s reach, the handover rows from two profile moments, the snapping negative control).
- **Routes:** `suspend_ai()` keeps the ARMOR contact armed for life; the brain switches its `StateLight` off and latches `suspended`, so a plate break or exposure on a route changes no phase and never disarms it.

### Weapons

None: its weapon is its body (the contact profile above).

### Route actions

A route Ram acts through `ram_corvette_route_actions.gd` (it declares no class), which extends `RouteDash`; the shared rule is [enemy routes](../../../../docs/game/systems/enemy_routes.md) ([code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)). It accepts one action:

`charge(telegraph = wind_up_seconds, speed = charge_speed, seconds = charge_max_time, lead)`.

The direction locks at the end of the telegraph on `aim_point(lead)`. The lead is the brain's LINE_UP rule, `Steering.clamped_lead_time(distance, charge_speed, lead_min, lead_max)`, evaluated at the lock on the player's velocity (an authored `lead` > 0 overrides it). Plates glow 0 to 1 across the telegraph and stay lit through the flight (`set_plate_glow()`); the light is CHARGING, then COMMIT from the lock for the whole charge, then OFF. The ARMOR contact is armed for life on a route, so the config's `collision_damage` applies during the charge (an exposed hull's `exposed_collision_damage` comes from `_expose()`); the charge speed is always `charge_speed` (not `exposed_charge_speed`). Gate `tests/integration/test_route_actions_dash.gd`.

### Encounter use

In the Open Space hub the Ram is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. The tether, track grace, search, leash and regroup slot are the shared rules of [encounters](../../../../docs/game/systems/encounters.md); with `tether == null` (Assault, any test that builds the brain alone) it behaves as without them. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. It posts `BEGIN_ATTACK` at WIND_UP (see [squads](../../../../docs/game/systems/squads.md#what-each-message-does)).

Its patrol is `ram_support` (the Ram and a [Support Ship](../support_ship/ENEMY.md) at 1700, bearing 225°, sees 600, loses 1300, leash 2100, threat 7), on the hub map ([open space](../../../../docs/architecture/modules/open_space.md)).

### Spawning

WaveBuilder method `b.ram()`, see [enemy roster](../../../../docs/enemy-roster.md). Level 1's rams are route spawns of `level_1_layout.tscn` with the brain suspended, each charge a `charge` cue; on Easy the third ram of planet_approach passes without charging, and on Very Hard a second ram flies beside the one at 15.5 s ([assault levels](../../../../docs/architecture/modules/assault_levels.md)).

### Tests

- `tests/integration/test_ram_corvette.gd`: plate-by-plate vulnerability with real bullets, warheads, homing and warhead volleys through a real `RocketState`, the Sniper Shot, the beam, engine boost and EMP, contact, deferred exposure, `homing_point`, a suspended brain; real-projectile rows in both harnesses. Also the charge direction against the frozen P̂, wind-up length, crawl and glow, overshoot, the boost and LINE_UP caps, the miss and wide turn, contact and braking by phase, stagger, exposed stats and evasion, the Assault diagonal, the gate margin, expiry by state and Open Space repeat charges.
- `tests/integration/test_enemy_dual_mode.gd`: APPROACH identical in both modes (Assault side offset zeroed); DISENGAGE frees it in Assault only.
- `tests/integration/test_player_bullet_lifetime.gd`: a launched bullet is not consumed by a live plate, is by an exposed hull; an armoured Corvette does not stop a Sniper Shot.
- `tests/integration/test_route_actions_dash.gd`, `test_idle_profile_families.gd`, `test_difficulty_specialists_a.gd`, `test_mode_compatibility.gd`.

### Files

```text
ram_corvette/
├── ENEMY.md
├── ram_corvette.tscn / .gd           RamCorvette (plates, deflection, exposure, scrap)
├── ram_corvette_brain.gd             RamCorvetteBrain
├── ram_corvette_route_actions.gd     the `charge` cue (declares no class)
└── ram_corvette_config.gd / .tres    RamCorvetteConfig
```
