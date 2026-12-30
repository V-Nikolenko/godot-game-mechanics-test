# Carrier — an armoured capital ship you take apart

**Status:** Implemented

The Carrier is a capital ship that does not chase you but controls space: its hull is armour that nothing hurts, and it is built from engines, gun batteries, hangars and a core that you destroy one by one. Break its outer parts to open the core, shoot the core down, and step out of the lane when it turns its nose on you.

**Concepts:** [destructible parts](../../../../docs/game/systems/destructible_parts.md) · [boss phases](../../../../docs/game/systems/boss_phases.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [squads](../../../../docs/game/systems/squads.md) · [encounters](../../../../docs/game/systems/encounters.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [hazards](../../../../docs/game/systems/hazards.md) · [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [projectiles](../../../../docs/game/systems/projectiles.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

**Open Space.** In the hub it holds you at long range with the side of a gun battery turned to you, and never strays far from its anchor. It closes only when you are beyond its band, backs away when you come inside it, and goes home when you leave far enough ([encounters](../../../../docs/game/systems/encounters.md) for the let-go rule). It does not boost after you.

**Assault.** It crosses the corridor from top to bottom at a constant speed, whatever its engines, an EMP or a slow field: a moving arena. It sways sideways a little to keep you inside a live battery's arc. It has no budget and never disengages; it is gone when its top edge has left the screen.

**Losing engines.** One engine lost makes it turn slowly and move slower, and it lists: while it holds a heading it sags toward the dead side up to a small angle, then turns back. With both gone it barely turns and barely moves.

**Panic.** Once the core is open it panics for good: in Open Space it backs away to the far side of its anchor and fires faster, and it launches its hangars once more. Overloaded, it stops backing and rams (see [Phase ladder](#phase-ladder)).

**Towing, repair, wards.** It is never towed, never repaired and never warded: a shield on an armoured hull would never absorb. It answers an EMP like any AI ship.

**Hazards and wells.** In Open Space it is pulled and slowed only a little by a hazard and steers round dangers, but it is heavy: inside a gravity well it runs straight out at its engines' whole speed. With both engines gone it cannot beat the pull and is dragged to the centre: trapping a crippled Carrier in a well is the reward. Before the overload a well may carry it past its leash circle; it comes back by itself. While the ram is armed with a live engine it feels no pull and avoids nothing, so no detour takes it over its leash. Near a fixed destination (the retreat point, the way home) it stops avoiding, so it settles instead of circling a wreck that stands there. In Assault it is not affected at all; a route ship feels none of this ([hazards](../../../../docs/game/systems/hazards.md)). Its own exhaust never burns it.

### Parts

Nose-down art: the nose is the ship's front, the **port side is the hull's left**, the stern is at the back. The parts are:

- **Two engines** at the stern. They drive the ship; a lost one slows and tilts it, and each live one lays the burning exhaust once overloaded.
- **Two gun batteries** on the flanks. Each is a burst cannon that covers its own side only, and carries the side beam of that flank. A dead battery leaves its side safe, from its beam too, and makes the hangar beside it launch once more.
- **Two hangars** amidships, behind the guns. A hangar is armoured while its doors are shut and can be hit only while they are open. Port launches swarm drones, starboard launches fighters.
- **The core** in the middle, locked until three outer parts (any mix of engines, guns and hangars) are wrecks. Until then a hit on it only pings.

The hull itself is armoured: every player projectile that crosses it goes on and hits whichever part it meets, and no hit lowers the hull bar. Beams, the nova and a level laser do not lower it either. Parts take damage by the shared rules of [destructible parts](../../../../docs/game/systems/destructible_parts.md) and [health and armour](../../../../docs/game/systems/health_and_armour.md): a mine, blast or hazard touching the armour is paid by the nearest open part, and another ship's beam or ring crossing the hull is paid by the open part it crosses. Wrecked parts stay on the hull, dark, so the ship visibly comes apart; a destroyed gun throws sparks for as long as the hull lives. Engines and hangars have a shield bubble in the first rung (see below). The core's death is the Carrier's death.

### Phase ladder

Four rungs, entered by damage inside the hit that causes them, in the hub, in the crossing and on a route alike ([boss phases](../../../../docs/game/systems/boss_phases.md)):

1. **Screen** (start). A shield bubble covers each engine and hangar. The core is locked. The side batteries fire at their slowest. The missile bank and the stern gun are held. In Open Space it moves at half speed while you are inside its band, so you see the slow speed when it backs away from you or comes back inside its leash; from beyond the band it closes at full speed.
2. **Underway** (two outer parts lost). The bubbles are gone for good, the batteries fire a little faster, it moves at full speed, and the side beam is armed. On a route no rung arms it: only a cue lights it.
3. **Core exposed** (three outer parts lost). The core opens, the missile bank and the stern gun are armed, the batteries and the anti-approach pulse fire faster, it panics, and every live hangar launches once more.
4. **Overload** (the core down to a fraction of its health). Orange cracks cover the hull, the core light strobes orange and each live engine lays a burning exhaust, including on a route. In Open Space it also rams.

In Assault the crossing speed is the same in every rung. On a route the shields, the core, the plating, the battery tempo and the armed flag apply; no rung moves the ship or launches anything uncued.

**The bubbles.** They eat bullets and rockets; the player's beam and nova bypass them. They lock nothing: an engine can be shot out first. A hangar's bubble counts only while its doors are open (closed, the hangar is armoured). The guns, the core and the hull have none. Rules: [health and armour](../../../../docs/game/systems/health_and_armour.md).

**The ram.** In Open Space, once overloaded and with a live engine, it lines its nose up on you, freezes the line it will charge along (drawn on screen), charges to just past you, and then stands still, a side to you: the moment to finish the core. It never leaves its leash circle, a line that would be too short is not flown, and the rest of its attacks wait while a ram is due. It does not ram in Assault, on a route, or with both engines dead; the batteries and side beams keep firing then. The ram's rules are on [boss phases](../../../../docs/game/systems/boss_phases.md#the-ram); the steps and values are below.

### Attacks

The ship fights with these weapons ([attack warnings](../../../../docs/game/systems/attack_warnings.md) for light colours):

- **Side batteries.** A burst cannon on each flank, covering its own side only. A dead battery leaves that side safe.
- **Side beam.** From the underway rung the gun on your side burns a long beam straight out of the flank, after a yellow warning line on the exact path. It hurts you, allies, asteroids and other enemies, never the hull, its parts or its drones, and it stops at cover. Only one beam burns at a time, never both sides.
- **Bow heavy cannon.** Two slow heavy shells at a player in front; a hull system, silent only when the Carrier dies.
- **Missile bank.** Held until the core opens, then pursuit rockets at a player beyond a minimum range. They go round cover (not on Easy), persist after the Carrier and pass through its own hull and parts, so they spare the ship but not its drones. Aimed at a player in a lit jammer they fly dumb ([jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md)).
- **Stern gun.** A rapid burst at a player almost dead astern, held until the core opens.
- **Anti-approach pulse.** An expanding ring with two gaps that turn, centred on the hull, when you come too close. It hurts the player, allies, asteroids and other enemies (not itself or its own drones), another armoured capital ship on one of its open parts. Who can be hit: [projectiles](../../../../docs/game/systems/projectiles.md).

Every gun needs its own line of sight; the bank fires past cover. In Assault nothing fires, and no pulse starts, while the hull centre is outside the view. Only a limited number of attacks warn or fire at once; the pulse ring does not count. A battery waits while its own side's beam warns or burns, but a beam is not starved by its battery, and a beam held back by anything else never silences a gun. What has started always finishes.

### Escorts

Each hangar launches children, the Carrier's escorts, on a timer: the port hangar swarm drones, the starboard hangar fighters. A hangar opens its doors first (a short, visible warning in which the hangar becomes hittable), launches, keeps the doors open a moment, and shuts. It launches only with room under its caps; a hangar at its cap keeps its doors shut until a child is gone. In Assault each hangar launches once per life.

- **A lost gun** makes the hangar on its own side launch once more, after the door warning. With no room, a wrecked hangar or (Assault) its one launch spent, nothing comes.
- **Emergency deployment.** When the core opens, every live hangar launches once more after the same door warning, with room under the caps. A hangar already opening or with a launch queued is left alone.
- **A destroyed hangar never launches again**: its doors hang open and broken, its light stays off. Killed mid-opening, nothing comes out.
- **The screen.** In Open Space a launched swarm drone (never the fighters) first places itself between the Carrier and you and takes your fire for a while, then attacks ([swarm drone](../swarm_drone/ENEMY.md#screening-its-carrier)). The screen belongs to the first two rungs: from the core's opening the missile bank fires along the same line and its rockets spare the hull but not the drones, so the guarding drones break off and the emergency wave attacks at once. Never in Assault: the crossing closes so fast that its drones are beside you before a screen could form.
- **They die with the Carrier,** unpaid, and a Carrier that leaves takes them with it. They pay kill score and combo only: no wave tally and no penalty when one gets away ([scoring](../../../../docs/game/systems/scoring.md#ships-launched-by-a-carrier-or-a-boss)). Group behaviour: [squads](../../../../docs/game/systems/squads.md).
- **While a support ship lives** in the hub, the hangars launch faster and their caps are higher. A formation break pulls the earliest-due closed hangar's next launch forward once (its door warning still runs). A Carrier handed the channel after the break reads no history.
- **Idle escort.** In Open Space the Carrier is the idle host of its hangar children: they circle it and, every few laps, one at a time, fly in to a live hangar's mouth. Docking frees nothing and changes no launch count or cap: children are never taken back.

### Death

The core's death is the ship's: it sets the hull's bar to zero and the ordinary death runs; every wreck goes with the hull. The ship dies like an ordinary ship (without a chain of blasts), leaves a bow and a stern piece of hull as cover three times in four ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)), and takes every live escort with it, unpaid; the escort container lingers a moment so their explosions are seen. Its ring and beams end in the same call. The hull breaks any wreck a ship left that touches it, its own dead escorts' included, at no cost to itself (an explosive one still blows up); during the ram's charge it breaks placed structures too. Not on a route or while dying.

### Telegraphs

- **Hull light.** Yellow while any gun, side beam or the ring charges; red while a gun fires or tracks a shot it may take, or a beam burns; off otherwise. A gun with a wreck in its line, out of the view, the missile bank inside its minimum range and the bank and stern gun before the core opens do not count. In panic it strobes but never hides a telegraph. The core light flashes red on the same strobe in panic and orange once overloaded. A ram is yellow while it takes aim and white from the freeze to the end of the charge, over everything else.
- **Side beam.** A warning line on the beam's exact path before it burns.
- **Anti-approach ring.** The ring's own telegraph before it expands.
- **Hangar doors.** Sliding open, with a yellow light, is the warning of a launch.
- **Ram.** A lane drawn from the bow as long as the charge; the nose tracks you first, then the line freezes and the light turns white: leaving the lane takes less than the white time.

### Counterplay

- **Parts first.** Shoot the gun on the side you stand on and its beam goes out in the same call, whatever it was doing; its lens disappears and that side stays safe. Shoot an engine to slow it and make it list, or the hangars while their doors are open.
- **Beam.** It turns slowly while a beam burns, slower than a player's top speed; a player who keeps moving outruns it, one who stands still is hit. An EMP puts a beam out too (that turn is lost).
- **Very Hard answer.** Cross to the other side while a beam burns and be there when it goes out, and that side's beam starts as soon as it may. It waits only while you stay on that side; cross back and it is forgotten. One answer per ordinary beam, and the crossing never advances the clock. An EMP, a ram, losing the fight or that gun drops it. A route ship never answers.
- **Ram.** Step out of the lane once the light is white. An EMP, or shooting out the last engine, ends the ram in the same call. Circling it close at about its own turn rate can keep it lining up until the attempt is called off.
- **Escorts can be baited.** A Missile Corvette's rockets pass the Carrier's armoured hull, detonate on its parts and shields, and hurt its drones like any other enemy, so a player who lines a drone up between the Corvette and themselves takes the salvo with it. The screen is the natural moment in Open Space; escorts do not screen in Assault.
- **Back and front.** The stern is the soft side until the core opens; then a stern gun answers a player almost dead astern.
- **EMP.** Silences every mount, the ring and the beams at once (a telegraph never lands); in Assault it does not stop the crossing.

### Assault and Open Space

- **Open Space:** the brain holds a band, panics, rams, answers the beam and runs the hangars on their schedule.
- **Assault, constrained:** a constant crossing, the same rungs, one hangar launch each, no ram, and a side beam only while the gun is high enough in the view that the falling bar never pins you.
- **Assault, on a route:** the brain is suspended and a cue drives each part; missiles and stern gun are refused until you have opened the core. See [Route actions](#route-actions).

### Difficulty

Easy gives longer warnings, longer door and recovery windows and slower cooldowns; Hard and Very Hard shorten them, allow more attacks at once and lengthen the screen; Very Hard also adds the answering beam. Launch counts, live caps, shields, phase thresholds, the turn cap, the beam's arc and range and the exhaust are never tuned. A route Carrier stays Normal. The per-level values are in the second [Difficulty](#difficulty-1) table; the rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

**Combat verb:** Which part do you take apart first?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A 192 × 288 capital hull with sockets for two engines, two guns, two hangars and a core; drawn 185 × 288 (class 192–320, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | Long: holds the player in `screen_range_min` 600 – `screen_range_max` 950, never further than `leash_radius` 900 from its anchor. |
| 3 | Movement signature? | A slow gun platform (`max_speed` 70, `max_turn_rate` 0.35) that lists when an engine dies, steers wide of wrecks and hazards and heaves itself out of a gravity well unless both engines are gone; in Assault a constant `assault_cross_speed` 90 crossing. Overloaded, in Open Space, it stops, turns three times as fast and charges at `ram_speed` 560. |
| 4 | How does it attack? | Two side batteries (faster in each phase), from `underway` a 900 px beam out of the side facing you (`side_beam_period` 9), at most `max_concurrent_attacks` 2 attacks at once (1 on Easy, 3 from Hard), a bow Heavy Cannon, once the core is open a dorsal rocket bank beyond `missile_min_range` 450 and a stern gun, an anti-approach pulse ring inside `pulse_trigger_range` 340, launched drones and fighters (the drones screen it first), and once overloaded a ram for `ram_damage` 35 and a burning exhaust. |
| 5 | Player approaches from behind? | The stern is the soft side until the core opens. Then a stern gun answers a player within 30° of dead astern and the bank covers 360° beyond 450 px; the ring covers close range in every phase; the batteries never reach behind (150° on their own side) (`test_carrier_phases.gd`). |
| 6 | Player boosts away? | It does not chase: it closes only from beyond the band and goes home past `lose_radius` 1800 (`carrier_config.tres`). |
| 7 | Fights off-screen? | Open Space: the guns need sight, not a camera. Assault: nothing fires while the hull centre is outside the view; its schedule launches start once it has been in view. |
| 8 | Retreat or reposition? | In the `screen` phase it backs off at half speed; two lost parts free it (`underway_count`). PANIC (core exposed) backs to the far side of its anchor, fires faster and deploys its hangars once more; in Assault it only crosses, with no budget or exit. Between rams it goes back to the far side, so the next charge crosses the middle. |
| 9 | Distinct telegraph? | Yellow hull light for a gun, beam or ring charge, a warning line on the side beam's exact path (1.2 s on Normal), the ring's own telegraph, hangar doors sliding for `door_open_seconds` 0.8 with a yellow light (yellow there means doors opening or open), and a red strobe in PANIC. The ram draws its whole lane for its wind-up (1.2 s on Normal) and turns the light white when the line is frozen (`test_carrier_ram.gd`). |
| 10 | Does killing it change the encounter? | Per part: a dead battery leaves its side safe, from its beam too, and makes the hangar beside it launch once, a dead hangar never launches, a dead engine slows and lists it; the core is the kill and takes every live drone with it (`test_carrier.gd`, `test_carrier_hangars.gd`), and three deaths in four leave two pieces of hull as cover (`test_wreck_spawning.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: world space round `patrol_anchor`, hub draw 20 on `AnchorIdle` (`test_carrier.gd`, `test_mode_compatibility.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain crosses the corridor; on a route the `launch`, `battery`, `bow_cannon`, `pulse_ring`, `side_beam`, `missiles` and `stern_gun` cues drive the same parts (`test_route_actions_carrier.gd`, `test_carrier_side_beam.gd`). Every ladder step reached by damage changes at least two things the same way in both worlds (the `phases` spec of `test_mode_compatibility.gd`). |
| 13 | Does its sprite communicate its state? | Yes for parts: three hangar door states, three core plating states, engine plumes that go out, wrecks (`test_ph10_sprites.gd`), sparking gun wrecks (`test_wreck_sparks.gd`), and cyan bubbles on engines and hangars that vanish when it gets underway (`test_carrier_phases.gd`). The hull itself cracks orange in the overload, and shows no damage before it. |
| 14 | Armour, shields, weak points? | An armoured hull refuses all damage; engines and hangars carry a `shield_capacity` 90 bubble until two outer parts are lost; the hangars are hittable only while open; the core is locked until `core_exposure_count` 3 outer parts are wrecks. |
| 15 | Works alone? | Yes: its own guns, ring and hangars need no ally. |
| 16 | Better combined with? | Its own drones, which shield it before they attack (`test_carrier_hangars.gd`); Fighters and a Support Ship (`convoy`), a Sniper (`carrier_sniper`), a Support Ship and swarm (`carrier_escort`), a Missile Corvette (`carrier_missiles`); it is also the `strike_group` reinforcement. |
| 17 | Deterministic tests? | Yes: `test_carrier.gd`, `test_carrier_phases.gd`, `test_carrier_side_beam.gd`, `test_carrier_hangars.gd`, `test_route_actions_carrier.gd`, `test_carrier_density.gd`, `test_carrier_ram.gd`, `test_difficulty_heavies.gd`, `test_heavy_hazards.gd`, `test_gun_line_of_sight.gd`. Nothing was play-tested. |

**Known gaps:** level 1's beam times were measured with the camera still vertically (its ±380 px follow moves ships spawned at different moments relative to each other, so a fast-moving player can still see a beam cut a level ship); before the overload the hull never looks damaged (accepted: it is built from parts, which show their own damage); the exhaust reaches its 24-puff cap partway through a long charge, so the far end of the trail thins out; nobody has seen how the dead stop at the end of a charge looks; within 250 px of its retreat point or way home it flies into a wreck that stands there; nobody has seen it fight its way out of a well; with no engine left a well keeps it (meant as the reward, not checked for farming); before the overload a well may carry it past its leash circle (it comes back by itself); in Assault the stern piece of its wreck can fall onto a fighter that stays at the hull's centre (it harms nobody: a ghost until clear); with you closer than about 510 px its drones give almost no screen, and nobody has seen the screen in play; nobody has played the Very Hard answering beam (a scripted player met it about 6 times a minute boosting across at 600 px, never cruising there, so it may rarely be seen at long range); an Open Space attack can start outside the view with no warning (accepted: there is no off-screen marker). In level 1 a turret pair's pulse ring can reach the hull for about 10 s and cost the parts it crosses 12 HP (a play-check item on [assault_levels.md](../../../../docs/architecture/modules/assault_levels.md)). Every number on this page is a first guess, not play-tested.

## Stats

| Property | Value | Setting |
|---|---|---|
| Hull health | 600; damage never lowers it, it drops to 0 only when the core dies | `max_health` in `carrier_config.tres` (equal to the core's); `Health.max_health` in `carrier.tscn` |
| Contact damage | 15; armour profile, one shove on touch at 220 | `collision_damage` in `carrier_config.tres`; `ContactProfile.shove_speed` in `carrier.tscn` |
| Counts as escape | true | `counts_as_escape` |
| Threat cost | 16 (the hub's groups hold at most one live Carrier: [encounters](../../../../docs/game/systems/encounters.md)) | `threat_cost` |
| Wreck | chance 0.75; a bow and a stern piece of hull as cover | `wreck_chance`, `capital_wreck` = `carrier` |
| Body | one 176 × 280 rectangle shared by the body, the root `HurtBox` and the `ContactHitBox`; body layer 0 / mask 0 (it ploughs through, and the player can fly onto it) | `carrier.tscn` `RectangleShape2D` |
| Speed (Open Space) | 70; acceleration and braking 40; turn rate 0.35 rad/s | `max_speed`, `acceleration`, `braking`, `max_turn_rate` |
| Speed (Assault) | a constant 90 down; 110 on the mover | `assault_cross_speed`, `assault_max_speed` |
| Assault sway | at most 30 × 1 / 0.5 / 0.1 for 2 / 1 / 0 engines; within 30 of its spawn x | `assault_sway_speed`, `one_engine_sway`, `no_engine_sway`, `assault_sway_leash` |
| One engine lost | turn × 0.5, speed × 0.8, lists at 0.06 rad/s until 10° off | `one_engine_turn`, `one_engine_speed`, `list_rate`, `list_hold_deg` |
| Both engines lost | turn × 0.15, speed × 0.4, no list | `no_engine_turn`, `no_engine_speed` |
| Hazard avoidance / margin / resistance | 1.0 / 140 / 0.8 (it feels 0.2 of a pull); resistance 1.0 and avoidance 0 in Assault and while the ram is armed with a live engine; `hazard_fine_drift` on | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` in `carrier_config.tres`; `EnemyMover.hazard_fine_drift` in `carrier.tscn` |
| No avoidance near a fixed destination | within 250 px | `CarrierBrain.STATION_KEEP` |
| Hub patrol | notices you inside 1100 px; loses you beyond 1800 px; notice time 0.6 s | `perceive_radius`, `lose_radius`, `notice_time` |
| Idle | ring of radius 220 at 0.12 rad/s | `idle_radius`, `idle_speed` |
| Screen band | 600–950 px; leash 900 px round the patrol anchor | `screen_range_min`, `screen_range_max`, `leash_radius` |
| Screen rung speed | half speed while you are inside the band | `screen_speed_factor` 0.5 |
| Bubbles | 90; refill after 3.0 s in 2.0 s, 5.0 s down after a break, drawn 8 px outside the part | `shield_capacity`, `shield_regen_delay`, `shield_regen_seconds`, `shield_reboot_seconds`, `shield_pad` |
| Escort container lingers | 1.0 s | `Carrier.ESCORT_LINGER` |
| Sprite | `hull.png`, 192 × 288, covers the body | `carrier.tscn` |

### Parts

Port is local +x; every part hurtbox stays within x ±100 px of the centre (`test_carrier.gd`), and no two hurtboxes overlap.

| Part | Role | Health | Starts | Centre, hurtbox | Setting |
|---|---|---|---|---|---|
| `EnginePort` / `EngineStarboard` (`engine_port` / `engine_starboard`) | engine | 180 | open | (±56, −116), 48 × 48 | `EnemyModule.max_health` in `carrier.tscn` |
| `GunPort` / `GunStarboard` (`gun_port` / `gun_starboard`) | weapon | 160 | open | (±64, 40), 48 × 48 | `EnemyModule.max_health` |
| `HangarPort` / `HangarStarboard` (`hangar_port` / `hangar_starboard`) | hangar | 220 | locked: hittable only while its doors are open | (±60, −56), 64 × 56 | `EnemyModule.max_health` |
| `Core` (`core`) | core | 600 | locked until exposure | (0, 0), 56 × 56 | `EnemyModule.max_health` |

### Phase thresholds and timings

| Property | Value | Setting |
|---|---|---|
| Underway | 2 outer parts lost | `underway_count` |
| Core exposed | 3 outer parts lost | `core_exposure_count` |
| Overload | core at or below 0.4 of its health (240 of 600) | `overload_ratio` |
| Side battery cooldown, underway | × 0.85 (2.2 → 1.87 s) | `underway_battery_factor` |
| Side battery cooldown, core exposed on | × 0.7 of the original (1.54 s); the bow and the bank keep theirs | `panic_battery_factor` |
| Pulse cooldown, core exposed on | × 0.5 (a ring lasts 2.32 s) | `panic_pulse_factor` |
| Panic strobe | 0.25 s, ARMED / OFF | `CarrierBrain.PANIC_STROBE` |
| Squad tempo (a support ship alive) | next launch after `launch_period` × 0.6 (9 → 5.4 s); both live caps + 1 (3 → 4 per hangar, 6 → 7) | `supported_launch_scale`, `supported_cap_bonus` |

### Weapons

| Weapon | Mount | Setting | Value |
|---|---|---|---|
| Side batteries | `Modules/GunPort` / `GunStarboard` `MountSlots/Slot0`, a burst cannon; rest 0° / 180°, traverse 150° on its own side | `burst_cannon_mount.tscn`; `traverse_deg_override` | 4 pulse rounds 0.12 s apart at 300 px/s, charge 0.4 s, cooldown 2.2 s, range 700 |
| Bow heavy cannon | `HullMounts/Bow` (0, 116); traverse 70° forward | `heavy_cannon_mount.tscn`; `traverse_deg_override` | 2 heavy shells 0.35 s apart at 220 px/s, charge 0.7 s, cooldown 3.2 s, range 900 |
| Missile bank | `HullMounts/Dorsal` (0, 64), a rocket battery; 360°; held until the core opens | `missile_cooldown` 7.0, `missile_pursuit_chance` 1.0 (a chance, not an order, so dumb at a player in a lit jammer), `missile_min_range` 450 from the hull centre | pursuit rockets; the cooldown is the config's, written over the builder's |
| Stern gun | `HullMounts/Stern` (0, −132); rest 270°, traverse 60° (a player within 30° of dead astern); held until the core opens | `rapid_pulse_mount.tscn`; `traverse_deg_override` | 10 pulse rounds 0.07 s apart at 340 px/s, charge 0.3 s, cooldown 2.6 s, range 760 |
| Anti-approach pulse | `AntiApproachRing` at the hull centre | `carrier_pulse_ring.tscn`: telegraph 1.0 s, ring speed 360 px/s, `max_radius` 420, band 24, `gap_count` 2, `gap_deg` 50, damage 14; the gaps turn at `gap_spin_deg` 30°/s in `energy_ring.gd` | starts when the player is strictly inside `pulse_trigger_range` 340, at most every `pulse_cooldown` 5.0 s counted from each start |
| Attack cap | at most 2 mounts and side beams warn or fire at once; the pulse ring does not count | `max_concurrent_attacks` | |

The shipped mounts' own numbers are the mount scenes'; the Carrier's batteries, bow cannon and stern gun follow the mount table of the [defense turret](../defense_turret/ENEMY.md) on difficulty.

### Side beam

| Property | Value | Setting |
|---|---|---|
| Warning, lit, fade | 1.2 s, 2.5 s, 0.15 s | `carrier_side_beam.tscn`: `telegraph_seconds`, `active_seconds`, `fade_seconds`; in the AI `side_beam_telegraph` (by difficulty) |
| Length, half width, tip grace | 900, hurt half width 12 (24 wide), the last 24 do not hurt | `length`, `hit_half_width`, `tip_grace_px` |
| Damage, re-hit | 14 at most every 0.55 s | `damage`, `rehit_interval` |
| First beam | 1.0 s after getting underway | `side_beam_first_delay` |
| Period | every 9.0 s from start to start while the ship fights | `side_beam_period` |
| Open Space reach | a player within 20° of that side's normal and 1000 px of the hull centre | `side_beam_arc_deg`, `side_beam_range` |
| Assault floor | the gun at least 240 px above the view's bottom edge when the beam goes out: the hull centre at view y 0–107 on Normal, about 1.2 s; one beam per crossing at most | `assault_side_beam_floor` |
| Turn cap while it burns | 0.25 rad/s: the tip moves at most 0.25 × 964 + 70 = 311 px/s, below the slower player's 360 (at 0.35 it would be 407) | `side_beam_turn_cap` |
| Aim | the beam lies 40 px nose-ward of the hull centre | `BeamSlot` position in `carrier.tscn` |
| Very Hard answer | the full warning (1.0 s at Very Hard) | `side_beam_answer` |

### Overload and ram

| Property | Value | Setting |
|---|---|---|
| First ram | 0.5 s after the overload | `ram_first_delay` |
| Between rams | 8.0 s after a recovery; 2.0 s after one called off or cut short | `ram_cooldown`, `ram_retry_delay` |
| Line-up | turn rate × 3 (1.05 rad/s, half with one engine); called off if not within 8° after 5.0 s | `overload_turn_factor`, `ram_aim_tolerance_deg`, `ram_line_up_cap` |
| Wind-up | 1.2 s with a lane 176 px wide; the nose tracks for the first 40 % (0.48 s), the line freezes and the light turns white for 0.72 s; leaving the lane takes at most 0.55 s | `ram_wind_up_seconds`, `ram_track_fraction` |
| Lead | 0.15–0.6 s ahead of you | `ram_lead_min`, `ram_lead_max` |
| Charge | 560 px/s along the lane, to 200 px past you, at most 2.0 s; the touch deals 35 instead of 15 | `ram_speed`, `ram_overshoot`, `ram_max_time`, `ram_damage` |
| Shortest line flown | 240 px | `ram_min_length` |
| Recover | 2.0 s standing still, a side to you | `ram_recover_seconds` |
| Exhaust | a puff every 48 px each live engine travels, at most 24 live, radius × 0.8 (32 px); it never hurts the ship or its drones | `exhaust_spacing`, `exhaust_max_live`, `exhaust_radius_factor` |

### Hangars

| Property | Value | Setting |
|---|---|---|
| Door warning, hold | 0.8 s, 2.0 s | `door_open_seconds`, `door_hold_seconds` |
| First launch | port at 3.0 s; starboard 4.0 s after that (7.0 s) | `first_launch_delay`, `starboard_launch_delay` |
| Launch period | each hangar every 9.0 s from its previous opening, only with room | `launch_period` |
| Live caps | 3 children per hangar, 6 of the Carrier | `hangar_live_cap`, `carrier_live_cap` |
| Payload (Open Space) | 2 swarm drones (port), 2 fighters (starboard), clamped to the room | `launch_count`, `hangar_port_scene`, `hangar_starboard_scene` |
| Payload (Assault) | 2 swarm drones from each hangar: 4 in all; one launch per hangar per life | `assault_launch_count`, `assault_hangar_scene`, `assault_launch_limit` 1 in `carrier.tscn` |
| Loss launch | one normal launch from the hangar beside a lost gun | `loss_count` |
| Launch spacing, boost | children 28 px apart along the hull axis; pushed outward at 300 px/s for 0.4 s | `launch_boost_speed`, `launch_boost_seconds` |
| Mouth | 48 px outboard of each hangar (hull x ±108) | `Mouth` in `carrier.tscn` |
| Screen | a launched swarm drone screens for 6.0 s from the launch (3 on Easy, 8 on Very Hard) | `guard_seconds` |

### Difficulty

Easy / Normal / Hard / Very Hard. A route Carrier stays Normal. Floors are in the Setting column.

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Missile cooldown (s) | 9.1 | 7.0 | 5.6 | 5.25 | `missile_cooldown` |
| Pulse cooldown (s) | 6.5 | 5 | 4 | 3.75 | `pulse_cooldown` |
| Launch period (s) | 11.7 | 9 | 7.2 | 6.75 | `launch_period` |
| First launch delay (s) | 3.9 | 3 | 2.4 | 2.25 | `first_launch_delay` |
| Door opening (s) | 1.04 | 0.8 | 0.68 | 0.64 | `door_open_seconds` (floor 0.6) |
| Side beam period (s) | 11.7 | 9 | 7.2 | 6.75 | `side_beam_period` (floor 4.0, above the beam's own 3.7 s: `carrier_side_beam_fits_period`) |
| Side beam warning (s) | 1.56 | 1.2 | 1.02 | 1.0 | `side_beam_telegraph` (floor 1.0); on Easy a beam starts only with the hull centre at view y 0–74, against 0–107 |
| Attacks at once | 1 | 2 | 3 | 3 | `max_concurrent_attacks` |
| Ram cooldown (s) | 10.4 | 8 | 6.4 | 6 | `ram_cooldown` |
| Ram wind-up (s) | 1.56 | 1.2 | 1.02 | 1.0 | `ram_wind_up_seconds` (floor 1.0: `carrier_ram_lane`) |
| Ram lead (s) | 0.09–0.36 | 0.15–0.6 | 0.18–0.72 | 0.18–0.72 | `ram_lead_min`, `ram_lead_max` |
| Ram recover (s) | 2.6 | 2.0 | 1.7 | 1.6 | `ram_recover_seconds` |
| Screen duration (s) | 3 | 6 | 7 | 8 | `guard_seconds` |
| Answering beam | off | off | off | on | `side_beam_answer` |

The scene keeps a 1.2 s warning, which a route cue uses. The rules `carrier_side_beam_fits_period` and `carrier_side_beam_leave` (a warning of at least 0.25 s + (12 + 20.1) px / 360 px/s = 0.34 s, the time to step off the line) hold at every level. On Easy the bank's rockets do not go round cover; a wreck always stops them. The rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Implementation

### Scene

`carrier.tscn`, root `Carrier` (`carrier.gd`, extends `BaseEnemy`), config `carrier_config.tres` (a flat `CarrierConfig`). Children: the body, `HurtBox` and `ContactHitBox` sharing one rectangle, `Health`, `ContactProfile`, `EnemyMover` (constraint mode 1, `hazard_fine_drift`), `Brain` (`CarrierBrain`), `PhaseDriver`, `HullMounts` (`Bow`, `Dorsal`, `Stern`), `AntiApproachRing` (`carrier_pulse_ring.tscn`, an inherited `energy_ring.tscn`, exports only), `Modules` (the parts) and `CriticalOverlay`. The hull `StateLight` stands at (0, −64), on bare hull between the core and the stern gun, and comes after `Modules` in the tree, so no part covers it.

Art: top-down and nose-down, with no side faces, in the faction palette (dark navy hull, maroon and red trim, cool blue edge lights). Source `assault/assets/sprites/enemies/carrier/`, natural size (every `Sprite` has scale 1). The hull has empty sockets for every part, the bow cannon housing and the dorsal missile bank, so a wreck reads as damage to a part.

| Texture | Size | Used by |
|---|---|---|
| `hull.png` | 192 × 288 | root `Sprite2D` (covers the 176 × 280 body); chamfered stern, flank notches, tapering bow |
| `engine.png` / `engine_wreck.png` | 48 × 48 | `EnginePort` / `EngineStarboard` (nozzle on the stern edge, where the code-drawn plume starts) |
| `gun.png` / `gun_wreck.png` | 48 × 48 | `GunPort` / `GunStarboard` (octagonal housing; the turret head is code-drawn) |
| `hangar_closed.png` | 64 × 56 | `HangarPort` / `HangarStarboard` `intact_texture`: two door leaves shut on a seam. The starboard module has `Sprite.flip_h` |
| `hangar_open.png` | 64 × 56 | `Doors.open_texture`: the bay open, leaves retracted, launch slot on the outer flank. Drawn over the closed art with alpha = `open_amount`; the starboard `Doors` has `scale.x` −1 |
| `hangar_wreck.png` | 64 × 56 | `wreck_texture`: torn, skewed doors hanging open over a burnt bay |
| `core_plated.png` / `core_exposed.png` / `core_wreck.png` | 64 × 64 | `Core` `intact_texture`; `Carrier.core_open_texture` (the plating peeled open on a glowing reactor); `wreck_texture` |
| `critical_overlay.png` | 192 × 288 | `CriticalOverlay`, orange cracks between the hull and the parts, shown from `overload` on |
| `beam_emitter.png` | 24 × 40 | `BeamSlot/Emitter`, the side beam's lens on each gun's outer edge, hidden with a wrecked gun. The starboard slot is turned by a half turn, so its `flip_v` gives the mirror image |

So a hangar has three door states (closed, open, wreck) and the core three plating states (plated, exposed, wreck), all as textures. Every part texture is at most 90 % fully opaque and has transparent corners (`tests/integration/test_ph10_sprites.gd`, `test_entity_sprite_transparency.gd`, which measures every `Texture2D`-valued node property, so module, door and core exports too).

### Brain and phases

`CarrierBrain` (`Phase { CRUISE, SCREEN, PANIC, CROSS, IDLE, NOTICING, RETURNING, RAM_LINE_UP, RAM_WIND_UP, RAM_CHARGE, RAM_RECOVER }`, append-only). It is not the ladder below. The brain ticks every weapon after its movement, in every phase that fights (Open Space SCREEN / PANIC, Assault always), then reads the squad channel and ticks the hangars.

```
Open Space hub: CRUISE ──perceive──▶ NOTICING ──▶ SCREEN   beyond lose_radius ──▶ RETURNING ──▶ CRUISE
Open Space engaged: SCREEN (IDLE while no player is in the tree)
Assault: CROSS (its whole life)
Core exposed (either mode, any phase): PANIC, for good
Overloaded, Open Space: PANIC ──▶ RAM_LINE_UP ──▶ RAM_WIND_UP ──▶ RAM_CHARGE ──▶ RAM_RECOVER ──▶ PANIC
```

- **SCREEN:** holds the player in a band of 600–950 px. It closes only from beyond the band and opens only from inside it, by arriving at the band's middle on the line to the player. That point is clamped into the `leash_radius` 900 disc round `patrol_anchor`, so it never strays further. It turns the nearer live gun battery's side to the player, or its bow (the heavy cannon) with no battery left.
- **PANIC (Open Space):** backs away to the far side of its anchor from the player, on the leash circle: the leash wins. Same facing. Overloaded, its retreat point lies one stopping distance (61 px) inside the circle, and with no engine left it stays put.
- **Engines:** the thresholds are under Stats. While it holds a heading the hull sags toward the dead side until `list_hold_deg` off, then turns back at the scaled rate.
- **CROSS (Assault):** a constant `assault_cross_speed` 90 px/s straight down, nose-down and never rotated, whatever the engines, PANIC or a slow field (the mover's limits are keyed by the mode: `assault_max_speed` 110, acceleration / braking 0, avoidance 0, resistance 1.0). It sways sideways to keep the player inside a live battery's arc. **An EMP does not stop it:** `on_emp_started()` commits a `mover.boost` down at the crossing speed for the window (`BaseEnemy.emp_seconds_left()`); a second EMP that extends the window re-commits it (`Carrier.apply_emp` → `on_emp_refreshed()`). The root frees the hull once its top edge is below the projectile world rect, so its Assault life is fixed by spawn y and speed: about 20.6 s worst case from design y −260. No budget, no DISENGAGE.
- **Never towed** (`accepts_tow()` false), **never repaired** (`can_be_repaired()` false), **never warded** (`accepts_ward()` false: `SupportShipBrain.is_candidate()` skips it, since a shield on an armoured hull would never absorb). It answers EMP (AI-driven).
- **Hazards:** `_apply_hazard_profile()` is the one writer of the mover's three hazard fields. In Open Space, in every phase but the four ram steps, `_push_out()` replaces the phase's own movement with a run straight out of the pull at the engines' whole speed (not the `screen` rung's half). From 100 px off the hub well's centre it is out in about 9 s with two engines and 13 s with one. With none it cannot beat the pull. The brain never writes the mover's motion directly: it only requests (`arrive`, `orbit`, `request_velocity`, `face_toward`, `boost`).
- **The ram steps are panic too.** To ask whether the ship is panicking, call `CarrierBrain._panicking()`, never `phase == Phase.PANIC`, which is false in the four `RAM_*` phases. The ram's own clock does compare with `PANIC`, on purpose. It stands still in every step but the charge (`mover.halt()`): the frozen lane must not slide, and at `braking` 40 a 560 px/s charge would coast 3.9 km. The charge ends dead on the leash circle at the latest. A line under `ram_min_length` is not flown, and while the line to you is that short no ram is due at all. **Due means it could happen now:** with both engines dead, in the crossing and on a route no ram is ever due. A due ram waits until a burning side beam, a bank salvo and a pulse ring are over; none of the three starts meanwhile, nor a beam or ring until the end of `RAM_RECOVER`; no mount starts charging in wind-up and charge; a burst already running finishes. The shared `RamCycle` ([global_combat.md](../../../../docs/architecture/modules/global_combat.md) → *Capital-ship ram*) runs the steps.
- **Lights:** the hull `StateLight` is CHARGING (yellow) while any mount, a side beam or the ring telegraphs, ARMED (red) while a mount fires, or tracks or cools down with a shot it may take (its arc and range are not asked), a beam is lit or the band expands, else OFF (`CarrierBrain._can_fire`, the `can_fire` last given to each mount). `Modules/Core/Light` (a `StateLight`) flashes red on the panic strobe, orange (VENTING) once overloaded.
- **EMP or a suspension (a route)** silences everything at once: every mount `scan(0.0)` (a telegraph never lands), the ring ends (a telegraph goes OFF, an expanding band is cancelled and its fade finished on the spot, since the brain is not ticked through the window), the side beams go out the same way, lights OFF. **Death** ends the ring and the beams in the same call (`died` → `cancel_pulse()`, `cancel_side_beams()`, `cancel_ram()`). Only a tick moves a beam, so every way the brain stops ticking calls `cancel_side_beams()`, a new one included. An EMP freezes the hangars with the brain (an open door stays open and hittable through the window).
- **The side beam:** one clock for both sides, started `side_beam_first_delay` after getting underway, counted while the ship fights; a beam that may not start waits, due, and starts on the first tick it may. The side is the live gun on the player's side of the hull; with that gun dead, the other one. The hull is the aim: the beam lies 40 px nose-ward of the hull centre, so while one warns or is lit the hull turns until the beam's **line** passes through the player (`_beam_nose()`), not just its side's normal. This wins over the list of a hull that lost one engine; the sag resumes when the beam is out. `CarrierBrain._watch_crossing()` never writes `_beam_left`, so coming back early gains the Carrier nothing. A route ship never answers. Below Very Hard, crossing over is safe until the next beam. Every number is a first guess.
- **Squad channel** (`_read_comms()`, once per tick before the hangars tick, Open Space only; with `comms == null`, Assault or a scene-placed carrier, the hangars are exactly the ones above): see [Encounter use](#encounter-use).

### Part nodes

`Modules/*` are `EnemyModule`s, with `ModularHull` beside them; the parts and their health are under Stats › Parts. `deflects_hit()` and `is_armored()` always answer true, so every player projectile crossing the hull overlaps it without being consumed and reaches whichever part it meets. `_on_received_damage` refuses every hit (white flash, `armor_deflected(damage)`). `homing_point(from)` is the nearest live vulnerable part's centre, else the hull centre.

- **Engines:** `Light` = `CarrierEnginePlume` (`carrier_engine_plume.gd`, code-drawn, goes out with the engine); `WakePoint` (0, −24) is where the overloaded exhaust is laid.
- **Guns:** one BURST_CANNON each (`MountSlots/Slot0`, rest 0° / 180°, traverse 150° to its own side) and one side beam (`BeamSlot/SideBeam`, `BeamSlot/Emitter` the lens). A destroyed gun throws short orange-white bursts (`WreckSparks`) for as long as the hull lives; engines and hangars do not (`test_carrier_phases.gd`, `test_wreck_sparks.gd`).
- **Hangars:** `Doors` (`CarrierHangarDoors`), `Light` (a `StateLight`) and `Bay` with its `Mouth`; see Reinforcement bays.
- **The core:** when `core_exposure_count` outer parts are wrecks, the core's lock lifts, deferred, so the next physics frame sees it open; its plating art opens (`core_open_texture`), `core_exposed` fires and the brain enters PANIC on its next tick. Until then any hit on the core pings and does nothing. Its death sets the hull bar to 0, which runs the normal `BaseEnemy` death.
- **Shields:** `part_shield()` makes a `ShieldSector` without a generator on each engine and hangar (values under Stats); the player's beam and nova bypass them, the shipped rule. A hangar's bubble counts only while its doors are open.
- **Reach:** mines, blasts and EMP are measured from the hull, not the centre (`HullReach`). A hazard, mine or wreck blast touching the armour is paid by the nearest open part, one per pulse (a part need not be inside the blast); nothing with every open part gone or while dying. Another ship's beam or ring crossing the hull is paid by the open part it crosses (nearest the emitter), one hit per `rehit_interval` or ring; with none crossed the armour only flashes. Its own never touch it (`beam_hurt_boxes()`). The shared rule is on [destructible parts](../../../../docs/game/systems/destructible_parts.md).
- **Wrecks in its path:** `HullCrusher` (see [global_hazards.md](../../../../docs/architecture/modules/global_hazards.md) → *Hull crushing*); a ghost piece is left until solid.

### Phase driver

`PhaseDriver` (a `BossPhaseDriver` child of the root) counts lost outer parts; `Carrier._on_phase_entered()` applies each rung inside the hit that caused it. The counts come from the config (`underway_count`, `core_exposure_count`, `overload_ratio`). `CarrierBrain.on_boss_phase()` writes only numbers and flags, because it also runs while the brain is suspended or EMP'd. `phase_snapshot()` holds the six aspects from what the rung set, never from which parts live or a cycle inside a phase ([global_combat.md](../../../../docs/architecture/modules/global_combat.md)). Changed per rung: hub, everything it declares; crossing, attacks + vulnerable, then those plus arena, reinforcements and visuals, then arena + visuals; route, attacks + vulnerable, then those plus visuals, then arena + visuals.

| Rung | Entered at | Shields | Core | Side battery cooldown | Missile bank | Movement and the rest |
|---|---|---|---|---|---|---|
| `screen` | start | a bubble on each engine and hangar | locked | 2.2 s | held, and the stern gun | Open Space: half speed while the player is within `screen_range_max` |
| `underway` | 2 outer parts lost | all gone, for good | locked | 1.87 s | held | full speed; the side beam is armed |
| `core_exposed` | 3 outer parts lost | gone | open | 1.54 s | armed, and the stern gun | PANIC, pulse cooldown × 0.5, the emergency launch, the core light strobes |
| `overload` | core at or below 240 of 600 | gone | open | 1.54 s | armed | `CriticalOverlay`, a burning exhaust, the core light strobes orange; Open Space: the ram |

At 40 % of its core the ship goes critical, in every context. Each live engine lays an `EngineWake` puff every `exhaust_spacing` it travels; the root ticks that trail, on a route too, through the flight out at its end ([hazards](../../../../docs/game/systems/hazards.md)). Gates `tests/integration/test_carrier_phases.gd`, `tests/integration/test_boss_phase_rules.gd`.

### Reinforcement bays

`CarrierHangars` (`carrier_hangars.gd`, a `RefCounted` built by the root, held and ticked by the brain after the weapons) is a front with no launch logic: it writes the config onto the two hangars' `Bay`s, builds one `BossReinforcements` over them (`hangars().launcher()`), turns its door states into the four below and draws the doors. Timing, room, seeds and spawning are the launcher's ([global_combat.md](../../../../docs/architecture/modules/global_combat.md) → *Boss reinforcements*). Each hangar module carries `Doors` (`CarrierHangarDoors`: its `open_texture` is the open-bay art over the closed hangar sprite; code-drawn leaves when it is null), `Light` and `Bay` (a `ReinforcementBay` whose id is the part's `module_id`) with its `Mouth` (a `Marker2D` 48 px outboard). The scene authors only what is not tuning: `opens_part`, `wait_for_room`, `finish_cycle`, `outward_from_part`, `assault_launch_limit` 1 and `watch_ids` (the gun on the same side).

**The door cycle** (`CarrierHangars.Door { CLOSED, OPENING, LAUNCH, OPEN }`, append-only): CLOSED → OPENING (`door_open_seconds`: the doors slide apart, the light turns CHARGING yellow and the hangar becomes hittable) → LAUNCH (the children come out, inside one tick) → OPEN (`door_hold_seconds`, still hittable) → CLOSED (sealed, light OFF). A shot at a closed hangar flies on and pings it.

| | Open Space | Assault |
|---|---|---|
| Schedule clock | runs while fighting (SCREEN / PANIC with a player) | runs from the hull centre's first tick inside the view |
| First OPENING | port at `first_launch_delay`, starboard `starboard_launch_delay` later | the same |
| Then | each hangar every `launch_period` from its previous OPENING, only with room: fewer than `hangar_live_cap` live children of its own and `carrier_live_cap` of the carrier | one launch per hangar per life |
| Payload | `launch_count` (clamped to the room): port `hangar_port_scene`, starboard `hangar_starboard_scene` | `assault_launch_count` swarm drones (`assault_hangar_scene`) from each |

**A lost gun** (`loss_count` = one normal launch): on a route the launch waits for ever and never blocks that hangar's `launch` cue.

**Children** come out at the hangar's `Mouth`: brain `rng_seed` from the carrier brain's rng, `start_engaged` true, one `SquadController` per payload scene, a collision exception both ways, in the owner group (the pulse ring passes them), pushed outward by `mover.boost(outward, launch_boost_speed, launch_boost_seconds)`. They live in `<carrier>Escorts` (a sibling of the hull) and are announced once on `EventBus.boss_escort_spawned`, never on `enemy_spawned_orphan`. They pay kill score and combo only. They die with the carrier, unpaid (`Carrier.is_dying()` is true before the scuttle; the container lingers `ESCORT_LINGER`), and a carrier that leaves takes them with it. "Live" = valid and not queued for deletion.

**The screen** (Open Space). `CarrierHangars` gives the order to every child whose brain has `guard()`, only while `Carrier.guard_wanted()`: Open Space, the brain in SCREEN, not dying, not on a route and the missile bank not armed. `Carrier.guard_index(child)` is a drone's place in the line, in launch order. The carrier's own rounds only hit players and its beams and ring spare its owner group, so they pass the screen.

**Emergency deployment** (PANIC entry, once): every live hangar launches once more after the same door warning, with room under the caps; one in its hold shuts first. Left alone: a wreck, a hangar already OPENING, a hangar with a launch queued (when the third lost part is a gun, the launch of the hangar beside it *is* its emergency launch), and an Assault hangar that already launched.

### Weapons

Pools are root children built by `ModularHull.build_mounts()` (module slots: `PulsePool_0` / `_1`) and then `TurretMountBuilder.build()` over `HullMounts` with the running index (`PulsePool_2`, `DumbPool_3` / `PursuitPool_3`, `PulsePool_4`). The side beams and the pulse ring are owned and ticked by `CarrierBrain`. The weapon values are under Stats › Weapons.

- **Bow and bank** are hull systems, silent only when the carrier dies. The bank is a ROCKET_BATTERY written by the root (`cooldown_seconds` = `missile_cooldown`, `pursuit_chance` = `missile_pursuit_chance`: a chance and not an order, so dumb at a player in a lit jammer, `pick_kind()`). It fires 360° and only at a player beyond `missile_min_range` of the hull centre. Its rockets persist after the carrier and pass through its own hull and parts (`rockets_pass_through()`; `test_enemy_rockets.gd`); a Missile Corvette's pass this armoured hull too, detonate on its parts and shields, and hurt its drones like any other enemy (Pursuit 18, Dumb 16; a drone has 30 HP). The bank's own rockets pass through the ship only (`rockets_pass_through()`), not through its drones (read from the code, not tested; `test_escort_bait.gd`). The bank's guided rockets go round a wreck or asteroid (`CoverDetour`; not on Easy: `EnemyRocket.goes_round_cover`).
- **The stern gun** draws from its own generator (`Brain.rng_seed ^ Carrier.STERN_SEED_SALT`): a mount draws twice at setup, and from the brain's generator that would move every drone's seed.
- **The attack gate:** `CarrierBrain.attack_gate_for(part_id)` is every mount's `telegraph_gate`, bound per part (`gun_port`, `gun_starboard`, `bow`, `dorsal`, `stern`). **A new Carrier mount must be bound to it** (`bind_weapons()` binds them). A battery also waits while its own side's beam warns or is lit, and for one that is due and held back only by that battery or by the cap (`_beam_waiting`), so the battery cannot starve the beam.
- **Line of sight:** each gun needs a ray from its muzzle (`TurretMount.line_clear()`, on the physics step); the bank fires past cover.
- **The ring's victims** are `EnergyHitScan`'s: the player, allies, asteroids and enemies, except the carrier itself and its owner group (`owner_group()`, which the launched children join). Parts are not victims of their own: they are reached through their ship, and the carrier is exempt, so the ring cannot hurt its own hull or parts. It does hurt another enemy it sweeps, another armoured capital ship on one of its open parts (`beam_hurt_boxes()`). The side beam is a `&"laser_wall"` hazard to the AI while it warns or is lit.
- **`core_exposed`** sets, in the hit itself: each side battery's `cooldown_seconds` × `panic_battery_factor`, the pulse cooldown × `panic_pulse_factor`, and the bank and the stern gun armed (`CarrierBrain.weapon_armed(id)`). The brain's next tick enters PANIC and orders the emergency deployment. Assault: the crossing is unchanged.
- **Side beam answer** (Very Hard only, Open Space; `side_beam_answer`): the start of the other side's beam, with the full warning, the usual turn-taking with its battery and the attack cap. An EMP, a ram, losing the fight or that gun drops it.

### Route actions

A route suspends the brain for the carrier's life, and the brain is what ticks the mounts, the ring and the hangars, so `carrier_route_actions.gd` (it declares no class) ticks all of them (the side beams too) itself on the follower's tick, every tick: the hangars with the schedule off (`CarrierHangars.tick(delta, false)`: on a route a hangar opens only on a cue), the ring (its only clock there), and every mount with the player as target, `can_fire` only for a gun with a running cue and only while the hull is inside the shake-free view. The rule is on [enemy routes](../../../../docs/game/systems/enemy_routes.md); the cue mechanics are on [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions).

| Action | Default | Values |
|---|---|---|
| `launch(hangar, count, route, spacing)` | `port`, 2 (`assault_launch_count`), no route, 0.5 s spacing (`LAUNCH_SPACING`) | doors open `door_open_seconds` before the first drone |
| `battery(side, bursts)` | `port`, 2 bursts (BURST_CANNON) | |
| `bow_cannon(bursts)` | 1 burst (HEAVY_CANNON, `HullMounts/Bow`) | |
| `pulse_ring(gap_deg)` | gap 0° | one ring from the hull centre |
| `side_beam(side)` | `port` | |
| `missiles(bursts)` | 1 salvo (ROCKET_BATTERY, `HullMounts/Dorsal`) | ordnance tail = the PURSUIT rocket's `max_time` |
| `stern_gun(bursts)` | 1 burst (RAPID_PULSE, `HullMounts/Stern`) | |

- **`missiles` / `stern_gun`** are refused until the core is open: the author places the cue, the player's damage decides whether it happens. Every rocket is PURSUIT (`RocketBatteryMount.kind_override`, no draw). The bank keeps the brain's minimum range: while the player is within `missile_min_range` of the hull centre a cue launches nothing. A route hull hangs nose-down, so its stern points up the screen.
- **`launch`**: the hangar's doors open (hittable, yellow light) on the cue tick and exactly `door_open_seconds` later the first of `count` swarm drones (`assault_hangar_scene`) comes out of its `Mouth`, the others `spacing` s apart, through `CarrierHangars.cue_launch()`. Each drone flies the spawn's `RouteLaunchPath` named by `route` (its points relative to the launch point) from the mouth's world position on its own release tick (`RouteFollower.origin_override`); the starboard hangar flies it mirrored (`mirrored(0.0)`). Seeds `WaveManager.member_seed(carrier Brain.rng_seed, k)`, k counting every drone this carrier released (seed 0 writes none). The doors never close while drones are still to come and close `door_hold_seconds` after the last. **Refused:** an unknown hangar, `count` ≤ 0, `spacing` < 0, a missing route name, a wrecked hangar, a hangar whose door cycle still runs (space launches on one hangar by hand: the cycle includes the hold) or a hull out of view; a drone whose release tick finds the hull out of view is skipped. A hangar wrecked mid-cycle releases nothing more. A cue launch draws nothing, boosts nothing and ignores the caps. The drones are escorts like any other: they die with the carrier and vanish when it leaves, so draw their route to end before the carrier's does. The layout lint (L15) fails a Carrier whose route ends before a `launch` cue's tail does: the cue's tail is the door time, plus (count − 1) × spacing, plus the total time of the launch route (`cue_tail()`). A Laser Tender's drones are not escorts and do not vanish with it.
- **Guns** follow the Heavy Gunship's rule: a cue ends after its bursts (counted on the mount entering COOLDOWN) or its window; the mount's traverse, range and cone still apply; one cue per part; a wreck refuses.
- **`pulse_ring`**: one ring from the hull centre, its first gap at the cue's `gap_deg` (never a draw); refused out of view or while a ring runs.
- **`side_beam`**: that gun's beam, in any phase; no phase lights one uncued. It burns where the hull points, so draw no turn under it. **Refused:** an unknown side, a wreck, a hull out of view, a beam still running on either side, or that side's `battery` cue running; `battery` is refused while its side's beam runs. `setup()` clears the mounts' attack gate: the cue is the gate.
- `cancel()` (route end, an EMP's start, leaving the tree) silences every mount, ends the ring and the side beams at once and seals every cue-opened hangar (closed, not hittable, nothing more comes out). Only the hull `StateLight` is driven; the hangar lights stay `CarrierHangars`'. It is red for any cued gun that tracks, fires or cools, without asking whether it may shoot (a bank cued at a player within 450 px lights it and launches nothing).
- **Anchor:** author a carrier spawn with `WORLD_X_VIEW_Y` (x in world pixels, y in the view): the follower places the hull after its `_ready()`, so `world_anchored_x` is overwritten and harmless.
- **A mirrored carrier copy** (`mirror` on its spawn) gets mirrored launch routes but unchanged cue params on an unflipped hull, so its drones would cross the hull: author a second carrier spawn instead.
- Draws no random numbers; writes no motion. Gate `tests/integration/test_route_actions_carrier.gd`.

### Encounter use

In the hub the Carrier is a member of an `Encounter`; the let-go rule, the leash and its threat cost are the shared rules of [encounters](../../../../docs/game/systems/encounters.md), and its own `lose_radius`, `idle_radius` and `threat_cost` are under Stats (`CarrierBrain` builds its `AnchorIdle` from them). Hub draw 20, on the 3400 ring at −112.5°, anchor about (−1301, −3141), footprint = `idle_radius` + `leash_radius`; unengaged it launches nothing, engaged its drones land in its escort container and join its encounter ([hub map](../../../../docs/architecture/modules/open_space.md#patrols)). `EncounterDirector._adopt()` sets each adopted child's `EnemyBrain.idle_host`, because the carrier answers duck-typed `dock_point(member)`. The children circle it while idle and, every 3–5 laps, one at a time, fly a dock leg to a live hangar's `Mouth`. The API: `dock_point(member)` (the claimed hangar's mouth while it lives, else the live hangar nearest the member; `Vector2.INF` with none), `dock_outward(member)` (hangar centre → mouth), `dock_claim(member) -> bool` (one holder; a freed or queued holder counts as none), `dock_release(member)`, `docked_member()`; `CarrierHangars.nearest_live_hangar()` / `is_live()` / `mouth_position()` / `mouth_outward()` never offer a destroyed hangar. The docking mechanics are on [global_enemy_ai.md](../../../../docs/architecture/modules/global_enemy_ai.md).

Squad messages ([squads](../../../../docs/game/systems/squads.md)), Open Space only:

| Message | Read | Effect |
|---|---|---|
| support alive (`comms.support_alive`, refreshed by `Encounter` every tick) | every tick | `CarrierHangars.set_support(alive)`: while true, each opening sets the next due time `launch_period` × `supported_launch_scale` after it and both live caps rise by `supported_cap_bonus`; a period already set is not recomputed |
| `FORMATION_BROKEN` | in SCREEN or PANIC | `CarrierHangars.pull_forward()` gives the earliest-due live, closed hangar that may launch `due = min(due, clock)` once; the door telegraph still runs and the caps still apply, so it opens within a tick and launches `door_open_seconds` later. Read in any other phase the message is dropped (it never fires when SCREEN begins); a carrier handed the channel after the break (the reinforcement carrier) reads no history, so its first launch stays at `first_launch_delay` |

The `carrier_missiles` encounter (a Carrier and a Missile Corvette, threat 21, never on Easy) is where the Corvette's rockets meet the drones. Gates `tests/integration/test_carrier_hangars.gd` (the squad-reaction rows), `tests/integration/test_idle_escort.gd`, `tests/integration/test_escort_bait.gd`.

### Placement

`b.carrier().at(x, y)` (`WaveBuilder.CARRIER`) in code. **Never in an `ENEMIES_CLEARED` section:** its rockets outlive it. In Assault a wave spawn is world-anchored in x (`world_anchored_x`, the turret-group rule), so `.at(x, y)` lands at world x `640 + 2·x` whatever the camera's pan. In a level it is a route spawn of an `AssaultLayout`. The layout lint (L2, `no_pop_in`) needs a 140 + 16 px edge margin (the rectangle's half-size) ([assault_levels.md](../../../../docs/architecture/modules/assault_levels.md)).

**Level 1** (`assault/scenes/levels/edelia/1/level_1_layout.tscn`): one Carrier in Planet Approach's 65.0 s wave on a drawn `WORLD_X_VIEW_Y` route (90 px/s, a 13 s hold at view (750, 120) on `carrier_hold`, then 130 px/s). Cues, in seconds into the hold: port `battery` 0.5, port `launch` 1.5, starboard `side_beam` 1.9, starboard `battery` 5.9, starboard `launch` 6.5, port `side_beam` 8.7, `bow_cannon` 9.0, `pulse_ring` 10.5, `missiles` 11.0 (each `launch` is 2 drones onto its `Drones` launch path). **By difficulty:** Easy has no port `side_beam`; Very Hard adds a one-burst port `battery` at 6.7, while the starboard battery is firing. It is gone before the 98.0 s laser columns. The beams lie at view y 160, beside the hull: a warning not to climb past it. Their times are clean windows measured against the other ships' routes at all four difficulties (starboard starts 1.84–2.14 or from 8.62, port 2.14–2.44 or from 7.10): retime a neighbouring wave and `test_level1_patterns.gd` fails. `missiles` is refused until the player has opened the core, and spares one who has climbed within 450 px of the hull centre. No `stern_gun` cue: the hull hangs nose-down, so its stern points off the top of the view. Gate `tests/integration/test_level1_patterns.gd`.

### Tests

Gates: `tests/integration/test_carrier.gd`, `tests/integration/test_carrier_phases.gd` (the phase ladder), `tests/integration/test_carrier_side_beam.gd` (the side beam and the attack gate), `tests/integration/test_carrier_ram.gd` (the final ram, with `tests/helpers/difficulty_inequalities.gd`, `carrier_ram_lane`), `tests/integration/test_carrier_density.gd` (bullet density), `tests/integration/test_carrier_hangars.gd` (the hangars), `tests/integration/test_route_actions_carrier.gd` (on a route), `tests/integration/test_level1_patterns.gd` (level 1), `tests/integration/test_mode_compatibility.gd` (both modes, the ladder included), `tests/integration/test_heavy_hazards.gd` (wells; it keeps the hull centre 100 px from a wreck's edge, more than the half width of 88) and `tests/integration/test_gun_line_of_sight.gd`, `tests/integration/test_difficulty_heavies.gd` (the difficulty maps).

**Bullet density.** `test_carrier_density.gd` pins the hull in the Assault view with its hangars live and counts every round, rocket and beam in each rung at four player spots, against the bosses' frozen bounds (mean ≤ 13.3 /s, any 2 s ≤ 30). Measured worst mean / 2 s peak: `screen` 2.2 / 6, `underway` 2.0 / 7, `core_exposed` 2.6 / 10. `overload` adds no weapon in Assault, so it is not measured apart.

Rules for a new test:

- `test_carrier.gd`'s `_spawn` keeps the hangars quiet (`first_launch_delay` 1e6, launch counts 0), because a launch instantiates two ships. A row about launches gives its own values.
- A row that stands at the ship's side from `underway` on meets a side beam. If it needs none, write `side_beam_first_delay = 1e6`.
- A row that lowers the core to 240 HP in Open Space meets a ram. If it needs none, write `ram_first_delay = 1e6`.
- A row that keeps a wreck inside the hull across physics frames frees or disables its `HullCrusher`, or the wreck is crushed ([global_hazards.md](../../../../docs/architecture/modules/global_hazards.md) → *Hull crushing*).
- The squad-reaction rows of `test_carrier_hangars.gd` stand after its support-channel marker.

### Files

```text
carrier/
├── ENEMY.md                    ← this file
├── carrier.tscn / .gd          (Carrier extends BaseEnemy)
├── carrier_brain.gd            (CarrierBrain)
├── carrier_route_actions.gd    (its route actions: launch, battery, bow_cannon, pulse_ring, side_beam, missiles, stern_gun)
├── carrier_engine_plume.gd     (CarrierEnginePlume: the code-drawn engine flame, each engine's Light)
├── carrier_pulse_ring.tscn     (the anti-approach ring: an inherited energy_ring.tscn, exports only)
├── carrier_side_beam.tscn      (the side beam: an inherited beam.tscn, exports only; one on each gun part)
├── carrier_hangars.gd          (CarrierHangars: the hangars' front over BossReinforcements, door states and art)
├── carrier_hangar_doors.gd     (CarrierHangarDoors: the doors, the open-bay art crossfaded over the closed sprite)
└── carrier_config.gd / .tres   (CarrierConfig)
```
