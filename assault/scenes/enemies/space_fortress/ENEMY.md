# Space Fortress — the 360 degree boss you take apart sector by sector

**Status:** Implemented

The Space Fortress is a ring fortress whose hull is armour: five gun batteries, a hangar, two shield generators and a core sit on it, and only the parts can be hurt. Circle it instead of fighting it from below, break the batteries of one sector, bare that sector by killing its generator, and open the core to end the fight.

**Concepts:** [destructible parts](../../../../docs/game/systems/destructible_parts.md) · [boss phases](../../../../docs/game/systems/boss_phases.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [squads](../../../../docs/game/systems/squads.md) · [encounters](../../../../docs/game/systems/encounters.md) · [waves and layouts](../../../../docs/game/systems/waves_and_layouts.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [hazards](../../../../docs/game/systems/hazards.md) · [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [projectiles](../../../../docs/game/systems/projectiles.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

**Never call it a "station"** in code, nodes or docs: Open Space already has "Fortuna Space Station" (a `MissionTrigger`).

## Design

### Behaviour

**The fortress.** A ring hull holds five gun batteries, each with its own attack and its own angle. Two shield generators keep a bubble on the batteries and the hangar of their half, and the core stays plated until both generators are gone. Destroying a battery removes an attack angle, destroying a generator bares a whole sector, and every phase changes how the fight plays. It was built to be fought by circling it rather than from below.

**It turns its strong side to you.** Each sector's strength is its living batteries, halved once its generator is gone. The fortress turns the centre of the stronger sector toward you, and when the two are equal it keeps the side it has. It turns slowly, so a player circling at a middle distance out-turns it and reaches the weaker sector: that is the counterplay.

**Open Space.** In the hub it idles at its post, spinning very slowly. When you come near it blinks, then holds a combat zone centred on the post. It holds one station point until the core opens. From then on it moves on to a new station point every few seconds: the point farthest from where you will be, chosen from a ring of points round the post. It keeps its hull clear of dangers such as wells and, except on Easy, tries to put one between itself and you, so you have to come through it. When you stay far away it returns to its post and keeps its phase and damage. The let-go rule is on [encounters](../../../../docs/game/systems/encounters.md). A big fight keeps the hub quiet (see the same page).

**Assault.** It enters straight down to a fixed height and holds there. From the moment the core opens it bobs up and down in place; it never moves sideways. It has no budget and no exit. It fires only while the centre of its hull is inside the view.

**Hazards.** On the way to a station point it steers round any danger, keeping its hull clear of a wreck's edge. Near its station it steers round nothing, or it would circle a wreck beside its station for good instead of settling. A well barely moves it. Assault does no avoidance at all. The rule is on [hazards](../../../../docs/game/systems/hazards.md).

**Armour and answers.** The hull is armour that refuses all damage (see [health and armour](../../../../docs/game/systems/health_and_armour.md)): a player bullet, rocket or asteroid that reaches the hull flashes white and flies on to the part behind it. A locked part pings and refuses bullets, rockets, the beam and the nova alike. Homing weapons aim at the nearest live part that can be hurt, and at the core once none is left. It is never repaired, warded or towed. It answers an EMP weakly, and not at all while it is dying ([jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md)). Its own beams and rings never hurt it.

### Parts

It has nine parts, each a separate target with its own health. How parts take damage is on [destructible parts](../../../../docs/game/systems/destructible_parts.md): a blast, a hazard or a wreck that touches the armour is paid by the nearest open part, and nothing is paid with every open part gone or while the ship is dying. Another ship's beam or ring that crosses the hull is paid by the open part it crosses. A placed structure in its path stands; a wreck a ship left is broken by the hull, at no cost to the hull ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)).

| Target | What you gain | What it costs |
|---|---|---|
| **Battery** (five: spread cannon, rapid pulse, heavy cannon, rocket battery, sweep beam) | its lane goes quiet; two lost open the generators | each sits on a diagonal or on the east side and fires on its own lane |
| **Hangar** | the escort drones stop for good, and the north defenders are called | it opens only for a short window each time it launches |
| **Two shield generators** (north and south) | the bubble on the batteries and hangar of its half is gone for good, its sector is bare and its defenders end | locked until two batteries are lost |
| **Core** | its death is the fortress's death | locked until both generators are gone |

The bubble of a generator covers the batteries and the hangar of its half. A shield stops the bullet it absorbs and regrows after a pause, and it reboots after a break. A generator's death bares its sector for good, and a protected part's death frees its own bubble. A locked part's bubble absorbs nothing, so the hangar is covered only while its doors are open. The player beam and the nova bypass bubbles. A generator's light shows the shield colour (cyan) while the generator lives. The hull has no light of its own: the lights of its parts are the cue.

### Phase ladder

The ladder goes one way, in order, and every phase changes at least two aspects of the fight ([boss phases](../../../../docs/game/systems/boss_phases.md)). A phase stepped while the fortress is dying applies nothing.

1. **Batteries.** The start. The shutters and the plating are closed, both generators glow with their shield colour, and the fortress holds and turns its stronger side to you. Nothing launches until a battery dies, and then only the pair of its sector, one door cycle later.
2. **Shields exposed.** Two batteries are destroyed. Both generators become vulnerable, the shutter art opens, and the hull starts to spin while its first two spokes are lit. The hangar starts to launch swarm drones. The attack gate, which allows at most a few batteries to fire at once, stays as it was.
3. **Core exposed.** Both generators are destroyed. The core opens, the plating art opens, the thrusters show, and the fortress starts to move: in Open Space it repositions, in Assault it bobs. The ring pulse is armed.
4. **Critical.** The core is below its critical share of health. A crack overlay is shown and the core light blinks orange, as an overloading reactor. The fortress spins continuously and repositions faster, its batteries shoot faster and may fire in a larger number at once, all four spokes fire, the ring pulse comes more often, and the core adds a bullet ring. The hangar surges: a burst of drones launches once, if the hangar lives.

### Attacks

**Batteries.** Five gun mounts, one per battery part, each with its own attack and its own angle ([defense turret](../defense_turret/ENEMY.md) has the mount table). The four corner mounts cover their own diagonal lanes; straight north, south and east of the ring fall between arcs by design. A destroyed battery is unpowered by its part, so its lane goes quiet. A player on a diagonal is fired on by that corner only. The attack gate lets at most a few batteries telegraph or fire at the same time, so there is never a wall of five bursts. A battery fires only while the fortress is engaged, outside an EMP window, with a clear line from its own muzzle, and in Assault with the hull centre in view. The rocket battery fires past cover.

**Hull spokes.** Beams fire outward from the hull edge, with a telegraph line first. While they are lit the hull sweeps them round, so the beams cover the arena like the hands of a clock. The spokes stop at cover.

**Ring pulse.** An expanding ring of energy centred on the hull, with two gaps that turn as it grows. You pass through a gap or take the hit.

**Core bullet ring.** Only in the critical phase. A ring of slow round bullets leaves the core; every ring is turned a little from the last, so five rings fall on five lanes.

**Escorts.** Launched from the hangar and the two generator bays (see *Escorts*).

### Escorts

Three bays launch ordinary ships in the fortress's group ([squads](../../../../docs/game/systems/squads.md)); they never count as part of the fortress.

- **The hangar** launches swarm drones from the first phase after the batteries, one batch per period. Its doors open for a telegraph, then are held open: **the hangar is hittable exactly then**, and only then. The window is long enough for a default gun to kill it behind the bubble. In the critical phase one extra burst of drones launches.
- **The north defenders** (two fighters) are called when the artillery, the missiles or the hangar is lost. A lost north generator ends them for good.
- **The south defenders** (two Gatling interceptors) are called when the spread cannon, the rapid pulse or the sweep beam is lost. A lost south generator ends them for good.

A lost generator ends its half's bay for good; a launch under way is cancelled. Killing the hangar stops its drones and the surge for good, and losing the hangar calls the north defenders. There is a cap on how many escorts live at once: a launch without room is skipped. In Assault the two defender bays send their escorts down drawn routes and each pair fires through the route's cues; Open Space ignores the routes and the escorts fly their own brains.

### Death

The core's death is the fortress's death. At that moment the kill is scored, the hull is made harmless, every battery powers down, the spokes and the ring are cancelled, every core-ring bullet in flight is removed, and every escort is killed. A chain of blasts and a spin run for a short time, the hull turns burnt, and then the hull and its escort container are removed. Rockets already flying outlive it by their own life. It always leaves its hull as cover in three pieces ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)), laid as the death spin left it; none is solid under a ship. In Level 1 the section that holds it waits at most its limit for the fight to end; after the limit the fortress is removed and the mission goes on, with no message.

> **Undecided:** whether the limit on the Level 1 fight is a rule of the fight or a safety net. See [discrepancies](../../../../docs/discrepancies.md#undecided-the-game-may-be-wrong).

### Telegraphs

- **Batteries.** A yellow light on the battery part while its mount telegraphs, and the mount's own glow ([attack warnings](../../../../docs/game/systems/attack_warnings.md)). The sweep beam shows a warning line first, and the rocket tube glows.
- **Spokes.** A thin warning line along each beam before it fires.
- **Ring pulse.** A faint circle at the full size of the ring, drawn with the gaps where they will be, and a charge glow at the centre, before the ring grows.
- **Core bullet ring.** The core turns steady yellow over its orange blink for a short time before every ring. A ring never comes without its whole cue, also when the fortress comes into view in the critical phase or an EMP ends just before it was due.
- **Hangar.** The doors open for a moment before drones launch, and the hangar sprite shows its three states.
- **State art.** Wrecks, shutters and plating show which parts are gone, sparks show a damaged part, and the thrusters and the cracks show the later phases.

### Counterplay

- **Circle it.** It cannot out-turn you, so you reach the weak side.
- **Pick a sector.** Kill the batteries of one sector, then its generator; the hangar goes with the north half.
- **Use the lanes.** The batteries do not cover straight north, south or east of the ring, and a lost battery leaves its lane quiet.
- **Hit the hangar when it opens.** It is the only moment the hangar can be hurt.
- **In critical, stay out of the ring's lanes and the spokes' sweep.** A ring gap is wide enough for the widest ship, and a spoke's tip near the hull is slower than a player at cruise speed.
- **Leave it.** It does not chase: past its let-go range it returns to its post and keeps its phase and damage.
- **Bait it into a danger** (Open Space, not on Easy): it puts a well between you and itself, so use the well.

### Assault and Open Space

- Open Space has no camera: the fortress holds a combat zone round its post, repositions, avoids dangers and returns when you leave. Its weapons need sight, or fire past cover.
- Assault has no zone: the fortress enters, holds at a fixed height, then bobs in place, and it fires only with the hull centre in view. The camera pan can take it out of view and silence its weapons.
- Both modes turn the stronger sector to you and reach every ladder rung by damage. Assault also runs the defender escorts on routes.

### Difficulty

The harder levels shorten the periods of the spokes, the ring pulse and the core ring, let more batteries fire at once, and make it try harder to keep a danger between you and itself; the rule is on [difficulty](../../../../docs/game/systems/difficulty.md) and the fortress's own values are in the second Stats table. Its Assault escorts fly routes and stay Normal.

## Design checklist

**Combat verb:** Which sector do you open?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A 384 × 384 ring hull with five battery mounts, a hangar, two generators and a central core; drawn 360 × 357 (class 320–512, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | It sets none for the player: it holds a combat zone of `zone_radius` 600 while its batteries reach from 400 px (sweep beam) to 900 px (artillery and rockets); the spread cannon reaches 420 px and the rapid pulse 760 px (each mount scene's `fire_range`). |
| 3 | Movement signature? | It turns its stronger sector to the player at `turn_rate` 0.22 (`assault_turn_rate` 0.30); repositions from `core_exposed`, keeping out of wells and (not on Easy) putting them between itself and you, going wide of wrecks and hazards and barely moved by a gravity well; spins in `critical` at `critical_spin_rate` 0.6. |
| 4 | How does it attack? | Five batteries (spread, pulse, artillery, rockets, sweep beam), then hull spoke beams, a ring pulse, a core bullet ring and escorts. |
| 5 | Player approaches from behind? | There is no rear: batteries cover four diagonals and east. Circling out-turns it and reaches the weaker sector. |
| 6 | Player boosts away? | It does not chase: past `lose_radius` 2600 it returns to its anchor and keeps its phase and damage. |
| 7 | Fights off-screen? | Open Space: guns need sight or fire past cover, no camera. Assault: weapons fire only with the hull centre inside the view. |
| 8 | Retreat or reposition? | It never retreats; `reposition_period` 8 s (`critical` 5 s) moves it inside its zone, and Assault bobs it ± `assault_bob_amplitude` 100. |
| 9 | Distinct telegraph? | A yellow light on each battery while its mount telegraphs, the warning lines of the sweep beam (0.9 s) and spokes (1.2 s), the ring's 1.0 s telegraph, the rocket tube glow, the hangar doors, and the core steady yellow for 0.5 s before each core bullet ring. |
| 10 | Does killing it change the encounter? | Per part: a battery's lane goes quiet, a generator bares its sector and ends its defenders, the hangar stops the drones, the core ends it (`test_space_fortress.gd`, `test_fortress_weapons.gd`) and leaves its broken hull as cover (`test_wreck_spawning.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: world space round `patrol_anchor`, hub draw 21 on `AnchorIdle` (`test_space_fortress.gd`, `test_mode_compatibility.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Constrained by its own brain (`OWN` motion, no route): entry, hold at `assault_hold_y` 180, a vertical bob with x fixed; its defender escorts fly routes (`test_boss_escort_routes.gd`); every phase rung is reached by damage in both worlds (`test_mode_compatibility.gd`). |
| 13 | Does its sprite communicate its state? | Yes: wreck art, door, shutter and plating states, sparks on a damaged part, thrusters, cracks in `critical`, an orange blinking core light (`test_fortress_sprites.gd`). |
| 14 | Armour, shields, weak points? | An armoured hull refuses all damage; `sector_shield_capacity` 120 bubbles by sector; the hangar opens only to launch; the core is locked until both generators die. |
| 15 | Works alone? | Yes: a boss with its own escorts. |
| 16 | Better combined with? | Its own fighters, Gatling Interceptors and swarm drones (`ReinforcementBay`s); no encounter adds allies to it. |
| 17 | Deterministic tests? | Yes: `test_space_fortress.gd`, `test_fortress_weapons.gd`, `test_fortress_reinforcements.gd`, `test_boss_phase_rules.gd`, `test_heavy_hazards.gd`, `test_gun_line_of_sight.gd`. Nothing was play-tested. |

**Known gaps:** the battery arcs let at most two see one point, so the raised Hard caps do nothing (a third weapon at once needs wider gun arcs and is not planned); the spokes and ring are code-drawn (accepted); in Assault the camera pan can take the hull's centre out of view, which silences its weapons (not fixed); an Open Space attack can start outside the view with no warning (accepted: no off-screen marker exists); within 250 px of its station it steers round no wreck (it breaks one a ship left, and passes over a placed one); a gravity well sitting on one of its 8 station points rules out 5 of them, so it moves much less freely beside one; its wreck pieces drift on into the next level section.

## Stats

| Property | Value | Setting |
|---|---|---|
| Hull shape | circle r 176; one shape shared by the body, the root `HurtBox` and the `ContactHitBox` | `space_fortress.tscn` → `CircleShape2D` |
| Hull layers | root body layer 0 / mask 0 (blocks nothing, the mining laser included); `HurtBox` layer 512 / mask 1121; `ContactHitBox` layer 256 / mask 128 | `collision_layer`, `collision_mask` |
| Hull health | 1500: no hit ever lowers it; it drops to 0 only when the core dies | root `Health` in `space_fortress.tscn` (`max_health` 1500); the config's `max_health` 1500 mirrors `core_health`, and `_apply_config` writes the root's health from `core_health` |
| Contact damage | 40, `ContactProfile` mode ARMOR | `collision_damage`; `ContactProfile.mode` |
| Contact shove | 260 | `ContactProfile.shove_speed` |
| Counts toward wave clear / escape | true / true | `counts_toward_wave_clear`, `counts_as_escape` |
| Wreck chance | 1.0 (always); three pieces of hull as cover | `wreck_chance`, `capital_wreck` `space_fortress` |
| Death sequence | 2.4 s, 10 blasts, blast spread radius 150 | `death_sequence_duration`, `death_blast_count`, `DeathSequence.blast_spread_radius` |
| EMP window | every source's window × 0.4; a no-op while dying | `emp_factor` |
| Hazard avoidance / margin / resistance | 1.0 / 190 / 0.95; fine drift on (a well drags it at 13 px/s at its core, which its hold outruns) | `hazard_avoidance`, `hazard_margin`, `hazard_resistance`; `EnemyMover.hazard_fine_drift` |
| No-avoidance radius | none within 250 px of its station point or anchor, and none in Assault | `STATION_KEEP` in `fortress_brain.gd` |
| Threat cost in the hub | 30 | `threat_cost` |
| Hub placement | ring 4200, bearing −45°, sight 1400, let-go range 2600 | `sector_hub.gd` → `fortress_ring_radius`, `fortress_anchor_bearing_deg`; `perceive_radius`, `lose_radius` |
| Notice time / home radius | 0.8 s / 8 px | `notice_time`, `home_radius` |
| Combat zone radius | 600 | `zone_radius` |
| Idle spin | 0.08 rad/s | `idle_spin_rate` |
| Facing turn rate | 0.22 rad/s (Assault 0.30) | `turn_rate`, `assault_turn_rate` |
| Volley spin / continuous spin | 0.5 rad/s / 0.6 rad/s | `beam_spin_rate`, `critical_spin_rate` |
| Station ring / minimum step / look-ahead | 0.6 × zone radius = 360 px / 250 px / 1.0 s | `station_ring_factor`, `reposition_min_step`, `reposition_lookahead` |
| Danger clearance | 176 px (the hull) | `danger_clearance` |
| Reposition period / speed | 8 s at 60 px/s (critical 5 s at 90 px/s) | `reposition_period`, `reposition_speed`; `critical_reposition_period`, `critical_reposition_speed` |
| Hold tolerance / speed | 24 px / 40 px/s | `hold_tolerance`, `hold_speed` |
| Assault entry speed / hold height | 90 px/s / 180 | `assault_enter_speed`, `assault_hold_y` |
| Assault bob | ± 100 px at 35 px/s (critical 55 px/s); x correction at most 20 px/s | `assault_bob_amplitude`, `assault_bob_speed`, `critical_bob_speed`, `assault_x_correct_speed` |
| Level 1 time limit of the fight | 240 s (the director removes the fortress after it) | `level_1_layout.tscn` → `StationAssault` → `enemies_cleared_timeout` |

### Parts

| Part | Role | Health | Starts | Setting |
|---|---|---|---|---|
| Five batteries | weapon | 260 each | open | `battery_health` |
| Hangar | hangar | 300 | locked (open only while its doors open) | `hangar_health` |
| Two generators (north, south) | weak point | 360 each | locked until two batteries are lost | `shield_node_health` |
| Core | core | 1500 | locked until both generators are lost | `core_health` |

### Sector shields

| Property | Value | Setting |
|---|---|---|
| Capacity | 120 (about three default bullets) | `sector_shield_capacity` |
| Regeneration delay / duration | 3.0 s / 2.0 s | `sector_shield_regen_delay`, `sector_shield_regen_seconds` |
| Reboot after a break | 5.0 s | `sector_shield_reboot_seconds` |
| Radius | the part's hurtbox + 8 | `sector_shield_pad` |

### Phase thresholds and timings

| Property | Value | Setting |
|---|---|---|
| Shields exposed | 2 batteries destroyed | `shields_exposed_battery_losses` (the scene's `BossPhase.count` equals it; the config wins) |
| Core exposed | both generators destroyed | `BossPhase.module_ids` |
| Critical | core health ≤ 40 % | `critical_core_ratio` (the scene's `BossPhase.health_ratio` equals it; the config wins) |
| Core light blink | 0.25 s | `core_blink_period` |

### Batteries

| Property | Value | Setting |
|---|---|---|
| Attacks at once | 2 (critical 3) | `max_concurrent_attacks`, `critical_max_concurrent_attacks` |
| Critical cooldown factor | × 0.6 (once, on the instanced nodes; the shipped mount scenes are untouched) | `critical_cooldown_factor` |
| Pool period factor | 0.6, equal to the critical factor | `TurretMountSlot.pool_period_factor` on each battery slot |
| Spread cannon | scatter pulses; rest 45°, traverse 100° | `variant` 7; `rest_bearing_deg`, `traverse_deg_override` |
| Rapid pulse | rest 135°, traverse 100° | `variant` 8 |
| Heavy cannon | heavy shells; rest 225°, traverse 100° | `variant` 6 |
| Rocket battery | dumb and pursuit rockets that persist after the owner dies; rest 315°, traverse 100° | `variant` 2 |
| Sweep beam | an owner-ticked beam; rest 0°, traverse 140° | `variant` 1 |

### Geometry weapons

| Weapon | Property | Value | Setting |
|---|---|---|---|
| Spokes | beam, from phase shields exposed | telegraph 1.2 s, active 2.5 s, fade 0.15 s, ignite grace 0.1 s | `fortress_spoke_beam.tscn` → `telegraph_seconds`, `active_seconds`, `fade_seconds`, `ignite_grace` |
| Spokes | geometry | length 900, hit half-width 12, draw half-width 16, tip grace 24, telegraph line 4 px | `length`, `hit_half_width`, `draw_half_width`, `tip_grace_px`, `telegraph_width` |
| Spokes | damage / re-hit interval | 14 / 0.55 s | `damage`, `rehit_interval` |
| Spokes | blocked by cover; registers a hazard | true; a `laser_wall` that exempts the owner group | `blocked_by_cover`, `registers_hazard` |
| Spokes | count / period | 2 every 8.0 s; critical 4 every 6.0 s | `spoke_count`, `spoke_period`, `critical_spoke_count`, `critical_spoke_period` |
| Ring pulse | from phase core exposed | maximum radius 640, 300 px/s, band 24, two 50° gaps turning at 30°/s | `fortress_pulse_ring.tscn` → `max_radius`, `ring_speed`, `band`, `gap_count`, `gap_deg`, `gap_spin_deg` |
| Ring pulse | damage / telegraph | 14 / 1.0 s (fade 0.15) | `damage`, `telegraph_seconds`, `fade_seconds` |
| Ring pulse | period | 6.0 s; critical 3.5 s | `ring_period`, `critical_ring_period` |
| Core bullet ring | critical only | one ring every 2.0 s; 12 rounds, 10 damage, 210 px/s, from 60 px off the centre | `core_ring_period`, `core_ring_count`, `core_ring_damage`, `core_ring_speed`, `core_ring_spawn_radius` |
| Core bullet ring | precession and cue | 0.24 rad per ring (five rings fall on five lanes; the widest gap is 0.375 of the spacing); cue 0.5 s | `core_ring_step`, `core_ring_cue_seconds` |

### Escorts

| Property | Value | Setting |
|---|---|---|
| Hangar bay | from phase shields exposed; first launch after 2 s; Open Space 3 swarm drones every 12 s; Assault 2 every 14 s | `ReinforcementBay` `trigger` PERIODIC, `first_delay`, `count`, `period`, `assault_count`, `assault_period` |
| Hangar doors | open in 0.8 s, then held 2.0 s | `door_seconds`, `open_hold_seconds` |
| Hangar surge | 4 swarm drones on entering the critical phase, only while the hangar lives | `hangar_surge_count` |
| North defenders | 2 fighters when the artillery, the missiles or the hangar is lost; door 1.0 s | `ReinforcementBay` `trigger` ON_SECTOR_LOSS, `count`, `door_seconds` |
| South defenders | 2 Gatling interceptors when the spread, the pulse or the sweep is lost; door 1.0 s | same |
| Caps | Open Space 6, Assault 4; a launch without room is skipped | `escort_cap_open_space`, `escort_cap_assault` |
| Launch boost | 300 px/s for 0.4 s | `escort_boost_speed`, `escort_boost_seconds` |
| Assault route | speed 220, one stop on point 2 held 2.0 s, cues 0.1 s and 1.1 s after the arrival | `RouteLaunchPath` → `speed`, stop and cue settings |

### Difficulty

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Spoke period / critical spoke period (s) | 10.4 / 7.8 | 8 / 6 | 6.4 / 4.8 | 6 / 4.5 | `spoke_period`, `critical_spoke_period` |
| Ring period / critical ring period (s) | 7.8 / 4.55 | 6 / 3.5 | 4.8 / 3.2 | 4.5 / 3.2 | `ring_period`, `critical_ring_period` (floor 3.2) |
| Core ring period (s) | 2.6 | 2 | 1.6 | 1.5 | `core_ring_period` |
| Attacks at once / critical | 1 / 2 | 2 / 3 | 3 / 4 | 3 / 4 | `max_concurrent_attacks`, `critical_max_concurrent_attacks` |
| Danger side bonus (px) | 0 | 250 | 350 | 450 | `danger_side_bonus` |

The rule is on [difficulty](../../../../docs/game/systems/difficulty.md). The ring is busy for 3.133 s and refuses a start meanwhile, so a critical ring period below 3.2 would fire less often. The five battery mounts and their rockets also follow the [mount table](../defense_turret/ENEMY.md). Its Assault escorts fly routes and stay Normal. The gate is `test_difficulty_heavies.gd`.

## Implementation

### Scene

`space_fortress.tscn`: root `SpaceFortress` (`CharacterBody2D`), `Sprite2D`, `HurtBox`, `Health`, `ContactHitBox`, `ContactProfile`, `EnemyMover`, `Brain`, `Modules/*` (nine `EnemyModule`s), `ModularHull`, `PhaseDriver`, `HullCrusher`, `DeathSequence`, `Thrusters`, `CriticalOverlay`, `HullBeams/Spoke0..3` and `PulseRing`. The config is `space_fortress_config.tres` (`SpaceFortressConfig`, flat). Local bearing 0° = +x, 90° = +y (screen-clockwise); every part lies inside the hull circle.

The art is in `assault/assets/sprites/enemies/space_fortress/` (22 PNGs). It is strictly top-down, every texture at scale 1 and sized to its hurtbox, at most 90 % fully opaque, one palette (ink, gunmetal, red faction, cool blue), and the wrecks are charred greys with ember pixels. The hull was generated with PixelLab; every other texture was drawn through the PixelLab workbench. Gate `tests/integration/test_fortress_sprites.gd`.

| Node | Texture(s) | Size | When |
|---|---|---|---|
| hull `Sprite2D` | `fortress_hull.png` (hit-flash material kept) | 384 × 384 | always: ring hull, four red corner bastions under the diagonal batteries, two mid-side mounts (sweep, hangar), two empty generator wells at (0, ±120), the core well |
| each battery `Sprite` | `battery_<kind>.png` / `battery_<kind>_wreck.png` (kind: spread, pulse, artillery, missiles, sweep) | 44 × 44 | intact / wreck; five distinct bases (orange fan vents, magenta capacitor pods, octagonal red-blocked collar, red-rimmed missile hatches, cyan emitter ring); the mount head (`turret_head_*.png`, unchanged) turns on top and is tinted dark when the part dies |
| `Hangar/Sprite` | `hangar_closed.png` / `SpaceFortress.hangar_open_texture` `hangar_open.png` / `hangar_wreck.png` | 36 × 56 | closed; **open while its bay's doors are opening or open** (`BossReinforcements.door_changed` → `_on_door_changed`, matched on the hangar's own `Bay.bay_id`, never over a wreck); wreck |
| `ShieldNorth` / `ShieldSouth` `Sprite` | `generator_closed.png` / `shutter_open_texture` `generator_open.png` / `generator_wreck.png` | 52 × 52 | iris shutter closed (`batteries`), open cyan emitter (`shields_exposed`), wreck; the south sprite is `flip_v` so its emitter fin faces outward |
| `Core/Sprite` | `core_plated.png` / `core_open_texture` `core_open.png` / `core_wreck.png` | 88 × 88 | plated, open reactor glow (`core_exposed`, never over a wreck), crater |
| `Thrusters/Thruster0..3` | `thruster.png` | 16 × 24 | on the rim at bearings 67.5 / 112.5 / 247.5 / 292.5°, r 184, each turned so its plume (sprite +y) points outward; shown from `core_exposed` |
| `CriticalOverlay/Overlay` | `critical_overlay.png` | 384 × 384 | glowing cracks over the ring (≈ 3 % of the canvas touched), under the parts; shown in `critical` |

Each part has `Sprite`, `HurtBox`, `HomingPoint` (its centre) and `Light` (`StateLight`; a battery's is drawn after its `MountSlots`, over the gun head); `hull_share` is 0 everywhere. The hull itself has no `StateLight`. A part's health comes from the config (written by the root over the scene's values).

### Brain and phases

`FortressBrain` has `enum Phase { IDLE, NOTICING, RETURNING, ENTER, HOLD, REPOSITION }` (append-only; the movement phase, never mixed with the boss ladder). **`is_engaged()`** is HOLD or REPOSITION, both modes: the weapons and the bays (`BossReinforcements`, built by the root, escort cap 6 in Open Space, 4 in Assault) run only then. The brain only requests (`face_toward`, `request_velocity`, `arrive`, `hold_position`, `max_turn_rate` writes); the `EnemyMover` authors `turn_lerp` 0 and acceleration 0, so the turn cap alone sets every turn rate and every hold ends exactly.

- **Facing rule** (`present_side()`): each sector's strength is its live batteries (north: artillery, missiles; south: spread, pulse, sweep), halved once its generator is destroyed; the stronger sector's centre (north local −y, south local +y) is turned toward the player at `turn_rate`; a tie keeps the side. A circling player at 500 px out-turns it (0.84 rad/s in Open Space), so circling reaches the weak side.
- **Spins**: `begin_spin(direction := 0)` (0 alternates, the first is +1) / `end_spin()` for a volley spin at `beam_spin_rate`; in `critical` it spins continuously at `critical_spin_rate`. A spin faces a point 1 rad ahead of the current facing (the face lever is `FACE_REACH` 10 000 px).
- **Open Space**: `patrol_anchor` (spawn when unset) is the combat zone's centre. Hub idle through `AnchorIdle(anchor, perceive_radius, lose_radius, notice_time, home_radius)`: IDLE holds the anchor and spins at `idle_spin_rate`; NOTICING; then HOLD at the station point (the anchor) in `batteries` / `shields_exposed`, ± `hold_tolerance` at `hold_speed`. From `core_exposed` REPOSITION: every `reposition_period` (`critical` 5 s) a new station point (`pick_station_point()`), the one of 8 points on the 360 px circle round the anchor that is ≥ 250 px from the current point and farthest from the player 1 s ahead (lowest index on a tie), reached at `reposition_speed` (`critical` 90). The player beyond `lose_radius` → RETURNING to the anchor at 60 → IDLE (boss phase and damage kept). `start_engaged` (a test seam) skips the idle and so the leash.
- **Danger zones**: a point with a danger's edge within `danger_clearance` of its hull is skipped (all skipped: it stays), and a point with a danger on its line to the predicted player position scores `danger_side_bonus` px farther. A danger is what `Hazards.dangers_around()` returns (wells, reactor fields, lit anomalies; not wrecks, which would block its own guns, jammers or any engine wake).
- **Hazards**: on the way to a station point it steers round any danger, keeping its hull centre at least 185 px from a wreck's edge (radius 176). Within `STATION_KEEP` 250 px of the station point (the anchor in IDLE / RETURNING) `_apply_avoidance()` writes avoidance 0, or it would circle a wreck beside its station for good instead of settling. Assault: avoidance 0 (the bob is vertical and the hull fills the corridor); the resistance stays 0.95 and its x correction beats the drift.
- **Assault**: ENTER straight down at `assault_enter_speed` to `assault_hold_y`, HOLD there; from `core_exposed` a vertical bob of ± `assault_bob_amplitude` at `assault_bob_speed` (`critical_bob_speed`), reversing on each end. x never moves: only a correction back to the anchored x at ≤ `assault_x_correct_speed`.
- **EMP**: the base rule halts the mover and skips the brain: no motion and no rotation for the window.
- **Thrusters**: `Thrusters.visible` is the root's phase flag (from `core_exposed`; the snapshot reads it); the brain writes only `Thrusters.modulate.a`, 1.0 while travelling (REPOSITION en route, RETURNING, ENTER, the bob) and `THRUSTER_IDLE_ALPHA` 0.35 holding.
- **EMP, homing, ward, tow**: `answers_emp()` is true while alive and while dying; `apply_emp()` scales every window by `emp_factor` (a 5 s pulse is 2 s) and does nothing while dying, so an EMP Blast never process-disables the wreck mid-sequence. The brain's `on_emp_started()` scans every mount down, cancels the spokes and the ring and gives the bays one inactive tick. It stays tangible through the window. `homing_point(from)` is the nearest live vulnerable part's centre, else the core's. Never repaired, warded or towed.

### Part nodes

`Modules/*` are nine `EnemyModule`s with `ModularHull` beside them. The parts, with their ids, centres, hurtboxes and sectors:

| Part | id | Role | Centre | Hurtbox | Sector |
|---|---|---|---|---|---|
| `BatterySpread` | `battery_spread` | WEAPON | (99, 99) | circle r 22 | south |
| `BatteryPulse` | `battery_pulse` | WEAPON | (−99, 99) | circle r 22 | south |
| `BatteryArtillery` | `battery_artillery` | WEAPON | (−99, −99) | circle r 22 | north |
| `BatteryMissiles` | `battery_missiles` | WEAPON | (99, −99) | circle r 22 | north |
| `BatterySweep` | `battery_sweep` | WEAPON | (150, 0) | circle r 22 | south |
| `Hangar` | `hangar` | HANGAR | (−150, 0) | rect 36 × 56 (x radial) | north |
| `ShieldNorth` | `shield_north` | WEAK_POINT | (0, −120) | circle r 26 | — |
| `ShieldSouth` | `shield_south` | WEAK_POINT | (0, 120) | circle r 26 | — |
| `Core` | `core` | CORE | (0, 0) | circle r 44 | — |

**The armoured hull** (the Carrier's rule). `deflects_hit()` / `is_armored()` always answer true, so a player projectile crossing the hull is never consumed by it and reaches whichever part lies on its path; the root refuses every hit with a white flash and `armor_deflected(damage)`. **The core's death is the fortress's** (`health.set_health(0)` on the root).

**Sector shields** (`ShieldSector`, `global/boss/shield_sector.gd`). `shield_north` keeps a 360 degree bubble on the artillery, missile and hangar parts, `shield_south` on the spread, pulse and sweep batteries. A generator's death bares its sector for good, in the same call; a protected part's death frees its own bubble.

**Reach of blasts and beams** (`HullReach`). Mines, blasts and EMP reach are measured from the hull, not the centre; a hazard, mine or wreck blast touching the armour is paid by the nearest open part, one per pulse (a part need not be inside the blast). Another ship's beam or ring crossing the hull is paid by the open part it crosses (nearest the emitter), one hit per `rehit_interval` or ring; with none crossed the armour only flashes. Its own never touch it (`beam_hurt_boxes()`).

**`HullCrusher`.** The hull breaks any wreck a ship left that touches it, at no cost to itself (an explosive one still blows up); a **placed** structure stands (it has no ram). Not on a route or while dying; a ghost piece is left until solid.

### Phase driver

`PhaseDriver` is a `BossPhaseDriver` with four `BossPhase` sub-resources, one way, in order. The scene's `count` / `health_ratio` must equal the config's (a row checks it). Attack and arena consequences and reinforcement ones go through `FortressBrain.on_boss_phase()`. A phase stepped while the fortress is dying applies nothing.

| # | Phase | Trigger | Declared changes | Consequences |
|---|---|---|---|---|
| 0 | `batteries` | START | — | shutters closed, plating closed, generator lights SHIELDED; hold, facing rule |
| 1 | `shields_exposed` | 2 WEAPON parts destroyed | VULNERABLE, ATTACKS, MOVEMENT, REINFORCEMENTS, VISUALS | both generators open (deferred), shutter art opens; spin mode `volley`; spoke volleys armed (Spoke0 + Spoke1, the hull spinning while they are lit) |
| 2 | `core_exposed` | both generators destroyed | VULNERABLE, MOVEMENT, ARENA, VISUALS | core opens (deferred), plating art opens (never over a wreck), `Thrusters` shown; translation starts (Open Space REPOSITION, Assault bob); the ring pulse armed |
| 3 | `critical` | core ≤ `critical_core_ratio` | MOVEMENT, ATTACKS, REINFORCEMENTS, VISUALS | `CriticalOverlay` shown, core light blinks VENTING (orange, an overloading reactor) / OFF every `core_blink_period`; continuous spin, REPOSITION faster / bob faster; battery cooldowns × 0.6, gate cap 3; all four spokes, the ring faster, the core bullet ring |

**`phase_snapshot()`** has six keys (`movement`, `attacks`, `vulnerable`, `arena`, `reinforcements`, `visuals`), built only from phase-driven state, never from which parts are alive, so the kill that triggers a phase never counts as one of its changes. `visuals` reads the fortress's own fields (shutter and plating textures, the generator light it keeps, the core light *mode*), not the live sprites or lights: a wreck turns its own light off and a blinking light alternates. `movement` is `[translation_mode, spin_mode, reposition_period, travel_speed]` — the brain's per-boss-phase settings: Open Space `[hold, face, 0, 0]` → `[hold, volley, 0, 0]` → `[reposition, volley, 8, 60]` → `[reposition, continuous, 5, 90]`, Assault the same with `[bob, volley, 0, 35]` → `[bob, continuous, 0, 55]`. `attacks` = `[cooldown_factor, max_concurrent_attacks, spoke_count, spoke_period, core_ring_armed, core_ring_period]`: `[1.0, 2, 0, 0, false, 0]` → `[1.0, 2, 2, 8, false, 0]` → (unchanged in `core_exposed`) → `[0.6, 3, 4, 6, true, 2]`; the batteries own the first two, the geometry weapons the rest. `arena` = `[ring_pulse_armed, ring_period]`: `[false, 0]` → `[false, 0]` → `[true, 6]` → `[true, 3.5]`. `reinforcements` = `[sorted ids of the bays the ladder has activated, escorts the surge queued on entering this phase]`: `[[north_defenders, south_defenders], 0]` → `[[hangar, north_defenders, south_defenders], 0]` (the hangar bay activates) → unchanged → `[[...], 4]` (the `critical` surge; `0` with the hangar dead, a dead bay stays listed).

### Reinforcement bays

Three scene-authored `ReinforcementBay`s on parts (`BossReinforcements`; the shared machinery is in [global_combat.md](../../../../docs/architecture/modules/global_combat.md)), ticked by the brain with `active` = `is_engaged()` and not EMP and not dying. Escorts are ordinary AI ships in the fortress's owner group, born at the bay's `Mouth` (world space, so a panned Assault camera changes nothing), in `SpaceFortressEscorts`, never in the enemy container; they are scuttled when the death starts.

| Bay | Part | Trigger | Open Space | Assault | Door |
|---|---|---|---|---|---|
| `hangar` | `Hangar` | PERIODIC from `shields_exposed`, `first_delay` 2 | 3 swarm drones / 12 s | 2 swarm drones / 14 s (`assault_count`, `assault_period`) | 0.8 s open, then held 2.0 s; **the hangar is hittable exactly then** (`opens_part`) |
| `hangar` surge | — | `critical` entry: `FortressBrain._set_reinforcements` → `surge(&"hangar", config.hangar_surge_count 4)` | swarm drones | swarm drones | only while the hangar lives |
| `north_defenders` | `ShieldNorth` | ON_SECTOR_LOSS: `battery_artillery`, `battery_missiles`, `hangar` | 2 fighters | 2 fighters | 1.0 s |
| `south_defenders` | `ShieldSouth` | ON_SECTOR_LOSS: `battery_spread`, `battery_pulse`, `battery_sweep` | 2 gatling interceptors | 2 gatling interceptors | 1.0 s |

- **Caps:** `escort_cap_open_space` 6 / `escort_cap_assault` 4; a launch without room is skipped and counted (`skipped(bay_id)`).
- **Why the hangar holds its doors:** behind the north bubble (capacity 120) it needs 420 damage; the default gun does 50 / 0.18 s, so the 0.8 s telegraph alone gives ≈ 222 and the held 2.0 s makes the window 2.8 s ≈ 778. A row checks the inequality and its `open_hold_seconds` 0 boundary, and a real-hit row kills it in one window.
- **Escort fire:** an Assault escort pair must put a round into the escort container within 3 s of launch. The pairs fly the bays' routes and fire through their cues, so the first round leaves about 2 s after launch. `test_assault_escorts_fire_soon_after_launch` (in `test_fortress_reinforcements.gd`) checks both pairs. It exists because the fighter and the Gatling are brain-driven: a squad that looks dangerous but never fires passes every other gate. The north bay's `config_overrides` (`flank_wait_max` / `lead_wait_max` 0.4, written on each fighter escort's own config copy, never the shared `.tres`) shorten the wait for an escort that flies its brain; they do nothing on a route. (Flown by the brain in Assault, a fighter pair fired in ≈ 2.35 s with them and 3.9–4.5 s without, a gatling pair in ≈ 1.8 s.)

### Weapons

Five battery mounts, one per battery part, built by `ModularHull.build_mounts(self, rng, owner_group, brain.attack_gate, 0)` from each battery's `MountSlots/Slot0` (`TurretMountSlot`). Pools are root children of the fortress (their container is its parent); indices run 0..4 in module order.

| Battery | Variant | Rest | Traverse | Pools |
|---|---|---|---|---|
| `battery_spread` | SPREAD_CANNON | 45° | 100° | `PulsePool_0` (Scatter) |
| `battery_pulse` | RAPID_PULSE | 135° | 100° | `PulsePool_1` (Pulse) |
| `battery_artillery` | HEAVY_CANNON | 225° | 100° | `PulsePool_2` (Heavy Shell) |
| `battery_missiles` | ROCKET_BATTERY | 315° | 100° | `DumbPool_3`, `PursuitPool_3` (persist) |
| `battery_sweep` | SWEEP_BEAM | 0° | 140° | none (owner-ticked beam) |

- **`attack_gate()`** (zero arguments: `TurretMount` calls `telegraph_gate.call()`): true while fewer than `max_concurrent_attacks` battery mounts are in TELEGRAPH or FIRE (the asking mount is still in TRACK). Never a wall of five bursts.
- **Who may fire** (`FortressBrain._tick_weapons`, the Carrier's rule): only `is_engaged()` (HOLD / REPOSITION, both modes), not inside an EMP window, in Assault only with the hull centre inside `EnemyWorld.view_rect()`, and with that battery's own `TurretMount.line_clear()` (a ray from its muzzle, not from the hull centre; physics frame only, a hand-ticked row counts it clear; the rocket battery fires past cover). Not engaged or no player: every mount scans; out of view, in an EMP window or with no line it is ticked with `can_fire` false.
- **`critical`**: every live battery mount's `cooldown_seconds` × `critical_cooldown_factor`, once, on the instanced nodes (the shipped mount scenes are untouched). **Pools are sized for that period**: each battery slot authors `TurretMountSlot.pool_period_factor` 0.6 (equal to the config factor, pinned by a row), the builder copies it onto `TurretMount.pool_period_factor` (default 1.0, bit-identical for every other mount) and every `pool_specs()` multiplies its period by it (the heavy cannon needs 10 shells at its 2.97 s critical period, not 6). 30 s of critical fire per battery refuses no shot (`shots_refused` / `rockets_refused` 0).
- **Warning light**: each battery part's `Light` is yellow (CHARGING) on exactly the ticks its mount is in TELEGRAPH, off otherwise (written on a change by `FortressBrain._update_battery_lights()`; a wreck is skipped, already off).
- **EMP**: `on_emp_started()` scans every mount (`scan(0.0)`) and turns the battery lights off; nothing fires until the window ends. **Death**: every mount `power_down()`s (`on_suspended()` turns the lights off).
- **Persistent ordnance — the second bounded exception.** The `ROCKET_BATTERY` pools are `persist_after_owner_death`, so a rocket in flight outlives the fortress by at most its `max_time` ([rockets](../../projectiles/enemy_rockets/ROCKETS.md)). The fortress is therefore an exception to the rule that persistent-ordnance enemies stay out of `ENEMIES_CLEARED` ([waves and layouts](../../../../docs/game/systems/waves_and_layouts.md)); its tail after death is `death_duration` + the rocket `max_time` (gate `tests/integration/test_layout_boss_tails.gd`).

**Geometry weapons.** All three are owner-ticked by `FortressBrain` (no `Timer`, no `_process`), fire only while `is_engaged()` with a target and, in Assault, the hull centre in `EnemyWorld.view_rect()`, and spare the owner set (the fortress and its owner group `fortress_<id>`, escorts included; parts are never victims: they are in `enemy_parts` only). **Clocks:** a weapon armed by a phase waits one full period before its first shot; a period that shortens (`critical`) keeps the countdown already run (min of the two); a due spoke volley or ring pulse that may not fire waits at 0 (the core ring: below). **Tick order** in `FortressBrain.tick()`: battery mounts, then every spoke and the ring (`tick(delta)`, their only clock), then the countdowns (a new shot's first tick is the next frame), then the volley spin.

| Weapon | Nodes / scene | Authored in |
|---|---|---|
| **Hull spokes** (rotating hull beams) | `HullBeams/Spoke0..3` (`Node2D` emitters on the hull edge r 176 at local 270° / 90° / 0° / 180°, each pointing outward) + a `Beam` child, `fortress_spoke_beam.tscn` (inherits `enemy_beams/beam.tscn`); `shields_exposed`: Spoke0 + Spoke1, `critical`: all four | its own scene, gated from an instance ([beams](../../projectiles/enemy_beams/BEAMS.md)) |
| **Ring pulse** | `PulseRing`, `fortress_pulse_ring.tscn` (inherits `enemy_beams/energy_ring.tscn`), centred on the hull at its start; the gap start is drawn from the brain's rng | its own scene |
| **Core bullet ring** | `CoreRingPool` (`BulletPool` of `rounds/ring_round.tscn`, `EnemyRounds.RING`, a stubby red-pink bead, a direct root child built in code in `_ready()`, so its rounds live in the fortress's parent container) + a runtime `RadialAttackPattern` (which ignores rotation, so the base angle is advanced by hand: absolute, world); `critical` only | `SpaceFortressConfig` ([rounds](../../projectiles/enemy_bullet/ROUNDS.md)) |

- **Core ring cue:** **a ring never comes without its whole cue.** The last `core_ring_cue_seconds` before each ring (30 ticks) the core is steady yellow over the orange blink (`FortressBrain.is_core_ring_cued()`, drawn by `SpaceFortress._process()`; the blink writes again on the first frame after). `_tick_core_ring()` asks "a target, and in Assault the hull in view" on **every** tick of the cue; if it may not fire, is not engaged, or an EMP starts (or the AI is suspended), the countdown goes back to at least 0.5, not cued. So a fortress coming into view in `critical`, and one whose EMP began with 0.1 s left, both show the whole cue first. Not difficulty-tuned (the shortest `core_ring_period` is 1.5 s).
- **Volley spin** (edge-triggered): when a spoke the volley's `start()` actually moved to TELEGRAPH turns ACTIVE, the brain calls `begin_spin(0)` (alternating direction) and the hull sweeps the beams at `beam_spin_rate`; when none of them is ACTIVE any more, `end_spin()`. A spin started by hand is never ended by it. In `critical` the continuous spin owns the facing. A spoke's tip speed comes from `beam_spin_rate` (0.5 rad/s) times its distance from the hull centre.
- **`CoreRingPool` size** = `EnemyRounds.pool_size_for(core_ring_count, life, core_ring_period)`, `life` = min(the round's `max_time` 18, `max_distance` 2400 / 210) = 11.43 s, read from the round scene (`SpaceFortress.core_ring_pool_size()`): **72** (a fixed 48 would run dry; sized on `max_time` alone it would need 108).
- **EMP**: `on_emp_started()` also cancels every spoke and the ring (a telegraph goes OFF, a lit one fades) and ends the volley spin; the core ring is left alone (its rounds keep flying; its countdown freezes because the brain is not ticked, after `on_emp_started()` lifted it to the whole cue). **Death**: `silence()` cancels the spokes and the ring and frees every core-ring round in flight (`cancel_active()`). **The fade tick:** `SpaceFortress._physics_process` runs `BaseEnemy`'s tick and then, while the brain is not ticked (an EMP window or the death sequence), ticks each spoke and the ring that is in FADE (`FortressBrain.tick_fades()`) on to OFF.
- **Death sequence**: latched once: `was_killed`, `died` (the kill score), the corpse made harmless (hurtbox monitoring and contact layer off, deferred), `suspend_ai()`, every mount powered down, `FortressBrain.silence()`, `BossReinforcements.scuttle_all()` (every escort killed), `death_started` (the blast chain, spin and burnt tint of `BossDeathSequence`), then `death_duration` later the escort container (`<name>Escorts`) and the hull are freed. `death_duration` 0 frees at once. As the hull goes it leaves its three wreck pieces (`_maybe_leave_wreck()`), laid on the hull as the death spin left it; none is solid under a ship (`test_wreck_spawning.gd`).

### Route actions

The fortress itself flies none: it moves by its own brain (`OWN` motion). Only its two defender bays author routes: `AssaultRoute0` / `AssaultRoute1` (`RouteLaunchPath` children of `Modules/ShieldNorth/Bay` and `ShieldSouth/Bay`, points relative to the `Mouth`, speed 220, one stop on point 2 held 2.0 s, two cues 0.1 s and 1.1 s after the arrival: `aimed_burst` for the fighters, `stream` for the Gatlings; the shapes are judgement and nothing was play-tested). Escort `i` takes route `i mod 2`; a bay left of the hull's centre flies them mirrored. The escorts' brains are suspended while they fly the route, so they fire only through the cues, and their seeds are forwarded from the fortress's brain seed. The north bay's `config_overrides` are inert for a route escort. The hangar's swarm drones are not authored (they keep `start_engaged`); Open Space ignores the routes. The shared rule is on [enemy routes](../../../../docs/game/systems/enemy_routes.md). Gate `tests/integration/test_boss_escort_routes.gd`.

### Encounter use

In the Open Space hub the fortress is an `AnchorIdle` ship (not `start_engaged`) with `threat_cost` 30, hub draw 21 at ring 4200, bearing −45° ([the hub's map](../../../../docs/architecture/modules/open_space.md)); it never returns after it is destroyed. It keeps its own rules and its escorts join its group ([encounters](../../../../docs/game/systems/encounters.md) → *Ships that keep their own rules*, and [squads](../../../../docs/game/systems/squads.md)); a big fight keeps the hub quiet. The director also connects `EventBus.boss_escort_spawned(escort, boss)` so the hangar drones and the defenders join the fortress's encounter.

### Placement

`b.space_fortress()` (`WaveBuilder.SPACE_FORTRESS`) in code; in a level an `AssaultLayout` spawn with its own motion (`OWN`), with no delay. `world_anchored_x` (a wave spawn's x is world-anchored, the Carrier's rule). Level lint L8 lists `SpaceFortress` on `cleared_own_allowlist` and `own_allowlist` ([assault_levels.md](../../../../docs/architecture/modules/assault_levels.md)).

**Level 1.** The `StationAssault` section of `assault/scenes/levels/edelia/1/level_1_layout.tscn` (section name `station_assault`) holds one Space Fortress in its only wave: `OWN` motion, entry point view (640, −100), no delay, so it exists when `waves_complete` fires. The section ends on `ENEMIES_CLEARED` with `enemies_cleared_timeout` **240 s**, and no laser column is scheduled there. It waits on the fortress and its one `<boss>Escorts` container; after the core's death it advances about `death_duration` + 0.9 s later (the rocket tail is 8.4 s of the 240 s). The 240 s limit frees the fortress without a message: that is the open question under *Death*.

### Tests

**A row that keeps a wreck inside the hull across physics frames frees or disables its `HullCrusher`**, or the wreck is crushed ([global_hazards.md](../../../../docs/architecture/modules/global_hazards.md) → *Hull crushing*).

**A hand-ticked movement row spawns through `_mover_spawn`** (`test_space_fortress.gd`). It silences the geometry weapons (`QUIET_GEOMETRY`), because a volley's spin turns the hull faster than the facing rule, and caps the escorts at 0. A row that reads the `attacks` / `arena` snapshot spawns with `_spawn` (the shipped values).

- `tests/integration/test_space_fortress.gd`: the shell rows (both harnesses; the armour, lane and locked-part rows on real physics at 8×) and the movement block: idle, facing at exactly the turn rate, halving and ties, circling wins (player speeds read from their scenes), hold, the reposition pick recomputed from the config, the leash, the Assault entry / hold / bob / fixed x, spins, EMP and thrusters, all hand-ticked.
- `tests/integration/test_fortress_weapons.gd`: the five mounts, pools and gate, crossfire and dead lanes, when the guns may fire, the critical cooldowns and pools, 30 s of critical fire, EMP and death with a rocket outliving the fortress; the spokes and ring as authored, by phase / period / spin, hitting the real player and an outsider but never the owner set (real physics 8×), the core ring (critical only, 12 rounds, the 0.24 precession and its lane boundary, the parent container, 72-round pool), EMP and death cancelling them with the fade tick, the fairness rows, the measured Assault density in every phase at five positions, the `attacks` / `arena` keys, and the battery-light and core-ring-cue rows.
- `tests/integration/test_fortress_reinforcements.gd`: the bays, caps, doors, escort fire; the `reinforcements` key and the dead-hangar row are in `test_space_fortress.gd`.
- `tests/integration/test_boss_escort_routes.gd`: the defender routes.
- `tests/integration/test_fortress_sprites.gd`: every texture's size, corners and opacity, the light overlay, hull and part wiring with the hurtbox-sized art, wrecks, the hangar's three door states through the signal and the real door cycle, shutters and plating, thrusters pointing outward, no station art in the scene file.
- `tests/integration/test_heavy_hazards.gd`: the danger-zone rows, with its mass, blast and crushing rows; `tests/integration/test_gun_line_of_sight.gd`: the per-gun sight rows; `tests/integration/test_mode_compatibility.gd`: every ladder rung in both modes.
- `tests/integration/test_difficulty_heavies.gd`: the per-level values.
- `tests/integration/test_boss_death_sequence.gd` (the death spectacle on a real fortress: blasts on the r 176 hull, spin, tint, the config's 2.4 s / 10 blasts), `tests/integration/test_fortress_incoming_damage_paths.gd` (real homing / warhead rockets and an asteroid refused by the hull and reaching a battery, the mining laser through the layer-0 root, both harnesses).
- Roster gates: `test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd` (the "hull hurtbox shrunk to the core fails" boundary and the "hull hurtbox covers every part" row), `test_base_enemy.gd` (the refuse-repair row), `test_config_instance_isolation.gd` (sweep + the children identity row), `test_boss_phase_rules.gd`, `test_enemy_bullet_lifetime.gd` (the core ring as the slowest shipped bullet source, 210 px/s) and the automatic sweeps (transparency, including the row "the hull's corners are sky", signal arity, single writer, layer names, project load).
- Level 1: `tests/integration/test_station_assault_section.gd` (entry, 240 s), `tests/integration/test_level_1_sequence.gd` (the real fortress killed through `destroy()` on two batteries, both generators and the core), `tests/integration/test_level1_fortress_section.gd` (section replay) and `tests/integration/test_layout_boss_tails.gd` (the tail against the timeout).

**Fairness** (gated from instances): a spoke tip 250 px off the hull moves at `beam_spin_rate` × (176 + 250) = 213 / 256 px/s ≤ 0.8 × either player's cruise speed; telegraphs ≥ 1.0 s and ≥ 3 px; `rehit_interval` 0.55 > the players' 0.5 s i-frames; a ring gap at its narrowest (the hull edge + the player's hurtbox radius: 11 px ship, 13.5 px fighter) is ≥ two player widths (a 15° gap fails for the fighter).

**Measured Assault density** (the real fortress at (640, 180), hand-ticked, engaged, every launch counted from the battery, rocket and core-ring pools and returned at once; ceilings: mean ≤ 13.3 rounds/s, peak in any half-open 2 s window ≤ 30). Worst of the five player positions (S, SW, SE, W, E) per phase (identical over repeated runs):

| Phase (live batteries) | Worst position | Mean (rounds/s) | Peak 2 s window |
|---|---|---|---|
| `batteries` (all five) | W | 1.9 | 10 |
| `shields_exposed` (sweep + missiles dead) | E | 2.5 | 10 |
| `core_exposed` (sweep + missiles dead) | E | 2.1 | 10 |
| `critical` (sweep + missiles dead) | E | 8.2 | 23 |

Every row is inside both ceilings with the shipped tuning, so no lever was pulled (the order would have been `core_ring_period` 2.0 → 2.5, `critical_cooldown_factor` 0.6 → 0.7, `critical_max_concurrent_attacks` 3 → 2). From any one position the 100° arcs and ranges leave at most two or three batteries on the player, and the gate spaces them. Escort rounds are not in this count; the escorts are bounded by their caps (6 / 4) and their own configs, not measured here.

**The raised caps have no effect against one player:** the battery arcs let at most two batteries see the same point (checked 220–900 px from the centre), so Hard / Very Hard never reach 3 and Easy's critical 2 equals Normal's practice; only Easy's 1 before `critical` changes what the player meets.

### Files

```text
space_fortress/
├── ENEMY.md                     ← this file
├── space_fortress.tscn          root SpaceFortress, Modules/* (nine EnemyModules), ModularHull, PhaseDriver, HullCrusher, DeathSequence, Thrusters, CriticalOverlay, HullBeams/Spoke0..3, PulseRing
├── fortress_spoke_beam.tscn     the hull spoke (inherits enemy_beams/beam.tscn, authors every gated value)
├── fortress_pulse_ring.tscn     the ring pulse (inherits enemy_beams/energy_ring.tscn, authors every gated value)
├── space_fortress.gd            SpaceFortress (armour, sectors, ladder consequences, phase_snapshot, death, EMP, homing, CoreRingPool, the fade tick)
├── fortress_brain.gd            FortressBrain (movement: facing rule, spins, Open Space zone, Assault hold / bob; the batteries and attack gate; the geometry weapons; bays tick; phase / EMP / death hooks)
└── space_fortress_config.gd / .tres   SpaceFortressConfig (flat)
```

Art: `assault/assets/sprites/enemies/space_fortress/` (22 PNGs; see *Scene*).
