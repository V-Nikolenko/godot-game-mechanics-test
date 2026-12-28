# Game reference

Every significant thing in the game, one row each, with a link to the best text about it.
How the game fits together: [game-structure.md](game-structure.md). How the code is built:
[architecture/PROJECT.md](architecture/PROJECT.md). How rows are kept:
[the writing rules](standards/documentation.md#10-the-index).

**Status** is one of `Implemented` (it runs in the game's code), `Experimental` (it runs, but is treated as a trial),
`Designed, not implemented` (an approved plan exists, the code does not, or only partly) and `Proposed` (only an idea).
A note may follow the label.

**Document** is the best current text, which may be a section of a larger page. `not documented yet` means there is none.
The word in backticks after a name is the id the code uses.

## Enemy ships

Verbs, sizes, distances and where each one appears:
[Roster at a glance](enemy-roster.md#roster-at-a-glance).

| Name | What it is | Status | Document |
|---|---|---|---|
| Swarm Drone (`swarm_drone`) | A small drone that spirals in, stops, then lunges at the player and explodes on contact. | Implemented | [ENEMY.md](../assault/scenes/enemies/swarm_drone/ENEMY.md) |
| Razor Drone (`razor_drone`) | A blade-like drone that circles the player, fakes lunges and then really dashes. | Implemented | [ENEMY.md](../assault/scenes/enemies/razor_drone/ENEMY.md) |
| Bonus Drone (`bonus_drone`) | A harmless gold drone that streaks past and is worth a large score bonus. | Implemented | [ENEMY.md](../assault/scenes/enemies/bonus_drone/ENEMY.md) |
| Fighter (`fighter`) | The basic gunship, which makes firing runs past the player, alone or in formation. | Implemented | [ENEMY.md](../assault/scenes/enemies/fighter/ENEMY.md) |
| Gatling Interceptor (`gatling_interceptor`) | A gunship that holds a flank, pours a warned stream of fire and swings to the other side. | Implemented | [ENEMY.md](../assault/scenes/enemies/gatling_interceptor/ENEMY.md) |
| Bomber (`bomber`) | A wide, slow ship that leaves bombs and mines behind to force the player out of a lane. | Implemented | [ENEMY.md](../assault/scenes/enemies/bomber/ENEMY.md) |
| Sniper (`sniper`) | A marksman that holds long range, locks a visible aim line and fires a very fast shot. | Implemented | [ENEMY.md](../assault/scenes/enemies/sniper/ENEMY.md) |
| Ram Corvette (`ram_corvette`) | A charging ship whose armour plates must be broken by rockets or a heavy shot before its hull can be hurt. | Implemented | [ENEMY.md](../assault/scenes/enemies/ram_corvette/ENEMY.md) |
| Missile Corvette (`missile_corvette`) | A broad gunboat that keeps its distance and fires salvos of rockets from its nose. | Implemented | [ENEMY.md](../assault/scenes/enemies/missile_corvette/ENEMY.md) |
| Support Ship (`support_ship`) | An unarmed ship that repairs, shields and drags to safety the most dangerous ally near it. | Implemented | [ENEMY.md](../assault/scenes/enemies/support_ship/ENEMY.md) |
| Mine Layer (`mine_layer`) | A ship that crosses the player's path and drops mines that stay behind. | Implemented | [ENEMY.md](../assault/scenes/enemies/mine_layer/ENEMY.md) |
| Laser Tender (`laser_tender`) | A slow ship that launches a pair of drones to throw a moving laser wall across the player's route. | Implemented | [ENEMY.md](../assault/scenes/enemies/laser_tender/ENEMY.md) |
| Twin-Laser Drones (`twin_laser_drone`) | A mirrored pair of drones that stretch a laser between them and advance with it. | Implemented | [ENEMY.md](../assault/scenes/enemies/twin_laser_drone/ENEMY.md) |
| Hacker Frigate (`hacker_frigate`) | A frigate that keeps out of the player's aim and turns their homing missiles back on them. | Implemented | [ENEMY.md](../assault/scenes/enemies/hacker_frigate/ENEMY.md) |
| Hacker Disruptor (`hacker_disruptor`) | A variant of the Hacker Frigate whose finished pulse also locks the player's abilities. | Implemented — placed nowhere | [ENEMY.md](../assault/scenes/enemies/hacker_frigate/ENEMY.md#variants) |
| Heavy Gunship (`heavy_gunship`) | A slow gun platform built from parts, whose weapons can be shot off side by side. | Implemented | [ENEMY.md](../assault/scenes/enemies/heavy_gunship/ENEMY.md) |
| Carrier (`carrier`) | A huge armoured ship that launches drones and is taken apart piece by piece until its core opens. | Implemented | [ENEMY.md](../assault/scenes/enemies/carrier/ENEMY.md) |
| Salvage Drone (`salvage_drone`) | An unarmed cache drone in open space that flees, and drops pickups if destroyed before it warps away. | Implemented | [ENEMY.md](../assault/scenes/enemies/salvage_drone/ENEMY.md) |

## Stationary enemies

| Name | What it is | Status | Document |
|---|---|---|---|
| Defense Turret (`defense_turret`) | A fixed gun whose head swings round to find the player and then fires. | Implemented | [ENEMY.md](../assault/scenes/enemies/defense_turret/ENEMY.md) |
| Heavy Emplacement (`heavy_emplacement`) | A large fixed platform with cannons that aim independently of each other. | Implemented | [ENEMY.md](../assault/scenes/enemies/heavy_emplacement/ENEMY.md) |
| Power Source (`power_source`) | A reactor that powers a group of turrets, all of which go dark when it is destroyed. | Implemented | [ENEMY.md](../assault/scenes/enemies/power_source/ENEMY.md) |
| Shield Generator (`shield_generator`) | A dish that wraps the other members of its turret group in shield bubbles. | Implemented | [ENEMY.md](../assault/scenes/enemies/shield_generator/ENEMY.md) |
| Laser Emitter (`laser_emitter`) | A post holding an end of a laser fence, which drops the fence when destroyed. | Implemented | [ENEMY.md](../assault/scenes/enemies/laser_emitter/ENEMY.md) |
| Jamming Structure (`jamming_structure`) | A tower that switches off the player's abilities and rockets inside its field. | Implemented | [ENEMY.md](../assault/scenes/enemies/jamming_structure/ENEMY.md) |
| Sector Jammer (`sector_jammer`) | A jamming tower with a much wider field, standing in open space. | Implemented | [ENEMY.md](../assault/scenes/enemies/jamming_structure/ENEMY.md#variants) |
| Pulsed Jammer (`pulsed_jammer`) | A jamming tower whose field switches on and off in a rhythm. | Implemented | [ENEMY.md](../assault/scenes/enemies/jamming_structure/ENEMY.md#variants) |

## Bosses

| Name | What it is | Status | Document |
|---|---|---|---|
| Space Fortress (`space_fortress`) | An armoured ring fortress that the player circles and takes apart sector by sector. | Implemented | [ENEMY.md](../assault/scenes/enemies/space_fortress/ENEMY.md) |
| Dreadnought (`dreadnought`) | A huge warship that hunts the player while they choose which of its parts to break first. | Implemented | [ENEMY.md](../assault/scenes/enemies/dreadnought/ENEMY.md) |

## Hazards

| Name | What it is | Status | Document |
|---|---|---|---|
| Big Asteroid (`big_asteroid`) | A large drifting rock that breaks into smaller shards when destroyed. | Implemented | [HAZARD.md](../assault/scenes/hazards/big_asteroid/HAZARD.md) |
| Small Asteroid (`small_asteroid`) | A small drifting rock, also thrown out when a big asteroid breaks. | Implemented | [HAZARD.md](../assault/scenes/hazards/small_asteroid/HAZARD.md) |
| Laser Ray (`laser_ray`) | A column of laser light that warns with a thin line and then destroys a player who touches it. | Implemented | [HAZARD.md](../assault/scenes/hazards/laser_ray/HAZARD.md) |
| Wrecks and debris (`wreck`) | Dead hulls and derelicts that give cover from shots, and drifting scrap that hurts on touch. | Implemented | [HAZARD.md](../assault/scenes/hazards/wreck/HAZARD.md) |
| Minefield (`minefield`) | A placed cluster of mines, marked by a blinking buoy, that threatens enemies and the player alike. | Implemented | [HAZARD.md](../assault/scenes/hazards/minefield/HAZARD.md) |
| Gravity Well (`gravity_well`) | A permanent pull that drags ships toward a core that crushes their hulls. | Implemented | [HAZARD.md](../assault/scenes/hazards/gravity_well/HAZARD.md) |
| Gravity Field (`gravity_field`) | A short-lived patch left by a gravity bomb that slows the ships inside it. | Implemented | [HAZARD.md](../assault/scenes/hazards/gravity_field/HAZARD.md) |
| Energy Anomaly (`energy_anomaly`) | A pulsing distortion that swirls ships off course without hurting them. | Implemented | [HAZARD.md](../assault/scenes/hazards/energy_anomaly/HAZARD.md) |
| Reactor Field (`reactor_field`) | A short-lived fire left where an explosive wreck blew up, burning every ship inside. | Implemented | [HAZARD.md](../assault/scenes/hazards/reactor_field/HAZARD.md) |
| Engine Wake (`engine_wake`) | A burning puff of exhaust left by heavy ships, hurting whatever flies through it. | Implemented | [HAZARD.md](../assault/scenes/hazards/engine_wake/HAZARD.md) |
| EMP Zone (`emp_zone`) | A marked area that pulses now and then, knocking out the systems of anyone inside, friend or foe. | Implemented | [HAZARD.md](../assault/scenes/hazards/emp_zone/HAZARD.md) |

## Structures

| Name | What it is | Status | Document |
|---|---|---|---|
| Turret Group (`turret_group`) | Turrets placed around a shared power source, with crossing lines of fire. | Implemented | [STRUCTURE.md](../assault/scenes/structures/turret_group/STRUCTURE.md) |
| Laser Fence (`laser_fence`) | A laser wall strung between a pair of posts, which falls when a post is shot. | Implemented | [STRUCTURE.md](../assault/scenes/structures/laser_fence/STRUCTURE.md) |

## Enemy weapons

| Name | What it is | Status | Document |
|---|---|---|---|
| Enemy rounds (`enemy_bullet`) | The bullets that enemy ships and guns fire, from quick bolts to slow heavy shells. | Implemented | [assault.md](architecture/modules/assault.md#projectiles--bullet-pool) |
| Energy beams (`enemy_beams`) | Warned beams that hold still, sweep, strike far or stretch between two points. | Implemented | [BEAMS.md](../assault/scenes/projectiles/enemy_beams/BEAMS.md) |
| Pulse ring (`energy_ring`) | An expanding ring of energy with gaps for the player to slip through. | Implemented | [BEAMS.md](../assault/scenes/projectiles/enemy_beams/BEAMS.md#pulse-ring-energyring-t3) |
| Enemy rockets (`enemy_rockets`) | Rockets that fly straight, chase, split apart or lie in wait, and can be shot down. | Implemented | [assault.md](architecture/modules/assault.md#projectiles--bullet-pool) |
| Bombs and torpedo (`enemy_ordnance`) | Slow bombs and a heavy torpedo that the player can shoot down before they burst. | Implemented | [assault.md](architecture/modules/assault.md#projectiles--bullet-pool) |
| Mines (`mines`) | Charges that wait or creep, warn and then go off when a ship comes near. | Implemented | [MINES.md](../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md) |
| Hijack pulse (`hijack_pulse`) | Control darts that seize the player's homing missiles and turn them back on the player. | Implemented | [assault.md](architecture/modules/assault.md#projectiles--bullet-pool) |

## Allies

| Name | What it is | Status | Document |
|---|---|---|---|
| Ally Fighter (`ally_fighter`) | A friendly fighter that crosses the battle on a set path, shooting ahead of itself. | Implemented | not documented yet |

## Racers

| Name | What it is | Status | Document |
|---|---|---|---|
| Pacer (`pacer`) | A clean, fast rival that chases boost pads and never attacks. | Implemented — the race cannot be opened from the hub | [RACER.md](../assault/scenes/race/racers/pacer/RACER.md) |
| Bogomol (`bogomol`) | A rival that grabs boost pads and leaves mines on them for those behind. | Implemented — the race cannot be opened from the hub | [RACER.md](../assault/scenes/race/racers/bogomol/RACER.md) |
| Booster Gold (`booster_gold`) | A front-runner that guards the lead and, once passed, shoots and rams its way back. | Implemented — the race cannot be opened from the hub | [RACER.md](../assault/scenes/race/racers/booster_gold/RACER.md) |
| Fang (`fang`) | A hunter that tails whichever ship is ahead, shoots it and lunges through it. | Implemented — the race cannot be opened from the hub | [RACER.md](../assault/scenes/race/racers/fang/RACER.md) |
| Isac (`isac`) | A slow gunner that sprays fire at ships that come near and are ahead of it. | Implemented — the race cannot be opened from the hub | [RACER.md](../assault/scenes/race/racers/isac/RACER.md) |
| Reacher (`reacher`) | A back-marker that hangs behind a ship ahead and fires a telegraphed heavy shot. | Implemented — the race cannot be opened from the hub | [RACER.md](../assault/scenes/race/racers/reacher/RACER.md) |

## Race track pieces

| Name | What it is | Status | Document |
|---|---|---|---|
| Dash panel (`dash_panel`) | A boost pad between side walls that lunges a ship forward and hurts one that clips the frame. | Implemented — the race cannot be opened from the hub | [RACE_HAZARDS.md](../assault/scenes/race/track/RACE_HAZARDS.md#trapped-panels--player-throttle-phase-23-mechanics) |
| Finish line (`finish_line`) | The marker that sets where the race ends and shows it on screen. | Implemented — the race cannot be opened from the hub | not documented yet |
| Track mine (`mine`) | A short-lived mine that Bogomol drops on the track, hurting a ship that comes close. | Implemented — the race cannot be opened from the hub | [RACER.md](../assault/scenes/race/racers/bogomol/RACER.md#mine_drop-bogomol_mine_stategd) |
| Track obstacle (`obstacle`) | A hand-placed block that damages a ship touching it. | Implemented — placed nowhere | not documented yet |
| Race asteroid (`race_asteroid`) | A fixed rock that destroys a ship flying into it, unless rockets break it first. | Implemented — the race cannot be opened from the hub | [RACE_HAZARDS.md](../assault/scenes/race/track/RACE_HAZARDS.md#raceasteroid--static-track-asteroid) |
| Race laser (`race_laser`) | A pulsing laser on the track that the player has to time. | Implemented — the race cannot be opened from the hub | [RACE_HAZARDS.md](../assault/scenes/race/track/RACE_HAZARDS.md#racelaser--pulsing-laser-timing-gate--lateral-band) |
| Race wall (`race_wall`) | A barrier across part of the track that destroys a ship on contact and breaks to rockets. | Implemented — the race cannot be opened from the hub | [RACE_HAZARDS.md](../assault/scenes/race/track/RACE_HAZARDS.md#racewall--breakable-partial-wall) |

## Player characters

| Name | What it is | Status | Document |
|---|---|---|---|
| Assault ship | The fighter flown in the vertical shooter levels, with steered movement, a dash, weapons and ship modules. | Implemented | [assault.md](architecture/modules/assault.md#player-ship) |
| Open Space ship | The ship flown round the hub, with inertia, mouse or key steering and a paid boost. | Implemented | [open_space.md](architecture/modules/open_space.md#32-player-entity--openspaceplayership) |
| Infiltration character | The soldier on foot in the isometric mode, who runs, dashes and jumps. | Experimental | [infiltration.md](architecture/modules/infiltration.md#31-player-controller) |

## Main weapons

| Name | What it is | Status | Document |
|---|---|---|---|
| Standard (`default`) | The starting gun, firing single bullets that stray to either side of the aim. | Implemented | not documented yet |
| Sniper Shot (`sniper_shot`) | A shot charged by holding fire, which steadies its aim, passes through enemies and breaks armour plates. | Implemented | not documented yet |
| Spread (`spread`) | A short-range burst of pellets scattered across a cone. | Implemented | not documented yet |
| Gatling (`gatling`) | A very fast, short-range stream of weak bullets that scatter a little. | Implemented | not documented yet |
| Mining Laser (`mining_laser`) | A continuous beam that burns hotter the longer it stays on a target. | Implemented | not documented yet |

## Sub-weapons

| Name | What it is | Status | Document |
|---|---|---|---|
| Missiles Barrage (`missile_barrage`) | A volley of rockets that fly straight ahead of the ship. | Implemented | [assault.md](architecture/modules/assault.md#player-ship) |
| Homing Missile (`homing_missile`) | A salvo of rockets that seek out the nearest enemies. | Implemented | [assault.md](architecture/modules/assault.md#player-ship) |

## Ship modules

| Name | What it is | Status | Document |
|---|---|---|---|
| Trajectory Calculation (`trajectory_calc`) | A cockpit module that slows time for a while on demand. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#43-trajectorycalcmodule--targeting-computers--bullet-time) |
| EMP Blast (`emp_blast`) | A cockpit module whose pulse stuns enemies wherever they are, sparing asteroids and Ram Corvettes. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#46-empblastmodule--electromagnetic-pulse) |
| AI Targeting (`ai_targeting`) | A cockpit module that draws a line to the nearest enemy and can snap the ship to face it. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#411-aitargetingmodule--targeting-line-passive--active) |
| Repair System (`cockpit_heal`) | A cockpit module that mends the hull while the ship sits still and can patch it at once on demand. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#412-cockpithealmodule--repair-system-passive--active) |
| Increased Armor (`armor_plating`) | An armour module that gives the ship more hull and makes every hit hurt less. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#41-armorplatingmodule--reinforced-hull-plating) |
| Parry (`parry`) | An armour module that blocks all damage for a brief, well-timed moment. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#42-parrymodule--brace-for-impact) |
| Shield Overload (`shield_overload`) | An armour module that spends every shield charge in a burst that damages enemies close by. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#47-shieldoverloadmodule--detonate-your-shield) |
| Final Resort (`final_resort`) | An armour module that gives up hull and shields for much stronger fire, which today only the Mining Laser gets. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#48-finalresortmodule--sacrifice-hull-for-firepower) |
| Weapon Overclock (`overclock`) | A weapons module that lets an overheated gun keep firing at the cost of hull damage. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#45-overclockmodule--bypass-thermal-safeties) |
| Plasma Nova (`plasma_nova`) | A weapons module that burns every enemy at once, then needs a long rest. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#49-plasmanovamodule--screen-clearing-plasma-burst) |
| Heat Flush (`overheat_nullifier`) | A weapons module that cools the guns faster and can dump all their heat on demand. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#410-overheatnullifiermodule--heat-flush-passive--active) |
| Penetrating Rounds (`pierce`) | A weapons module that lets bullets carry on through several enemies, weakening as they go. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#414-piercemodule--penetrating-rounds) |
| Targeting Matrix (`shooting`) | A weapons module that makes the guns fire faster. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#415-shootingmodule--targeting-matrix) |
| Warp Drive (`warp`) | An engines module that turns the Assault dash into a short teleport. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#44-warpmodule--micro-warp-teleport) |
| Boost Drive (`engine_boost`) | An engines module that hurls the ship forward, untouchable and ramming what it meets. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#413-engineboostmodule--boost-drive) |

## Permanent upgrades

| Name | What it is | Status | Document |
|---|---|---|---|
| Shield slots | Extra shield charges that the ship keeps for good. | Implemented | [global.md](architecture/modules/global.md#shield--shield_componentgd-bubble_shieldtscn-ordering-in-damage_reactiongd) |
| Boost charges | Extra boosts that the Open Space ship can hold, kept for good. | Implemented | [open_space.md](architecture/modules/open_space.md#323-the-cost--boostmeter) |

## Pickups

| Name | What it is | Status | Document |
|---|---|---|---|
| Health tank (`health_tank_pickup`) | Restores part of the hull. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Armour tank (`armor_tank_pickup`) | Refills the ship's shields. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Armour and health (`armor_and_health_pickup`) | Restores part of the hull and refills the ship's shields. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Temporary shield (`temporary_shield_up_pickup`) | Adds a spare shield charge that is gone once a hit takes it. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Temporary hull (`temporary_health_up_pickup`) | Adds spare hull points that take damage before the hull does. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Combat stims (`temporary_health_shield_up_pickup`) | Adds both spare hull points and a spare shield charge. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Damage boost (`temporary_damage_up_pickup`) | Strengthens the guns for a short while, which today only the Mining Laser gets. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Shield upgrade (`ship_shield_up_pickup`) | Adds a permanent shield slot. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Boost upgrade (`ship_boost_up_pickup`) | Adds a permanent boost charge. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Module unlocker (`ship_module_unlocker_pickup`) | Unlocks one ship module for good, to be fitted in the ship menu. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Weapon unlocker (`weapon_mode_unlocker_pickup`) | Unlocks one main weapon for good. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Lore log (`lore_log_pickup`) | Adds the next unread lore log to the collection. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |

## Interactables

| Name | What it is | Status | Document |
|---|---|---|---|
| Information log (`info_log_interactable`) | A spot where the player can press a key to read a short message, as often as they like. | Implemented | [global.md](architecture/modules/global.md#interactables-globalinteractables) |

## Lore logs

| Name | What it is | Status | Document |
|---|---|---|---|
| Beacon Static (`beacon_static`) | A navigation beacon's note that its signal is fading for an unknown reason. | Implemented | [global.md](architecture/modules/global.md#resources-globalresources) |
| Edelia Survey, Entry 12 (`edelia_survey`) | A surveyor's worry that part of Edelia reads warmer than it should. | Implemented | [global.md](architecture/modules/global.md#resources-globalresources) |
| Fortuna Station Manifest (`fortuna_manifest`) | The station's intake record of a held transport and a broken docking bay. | Implemented | [global.md](architecture/modules/global.md#resources-globalresources) |

## Destinations and missions

What is broken in opening these: [Known problems](game-structure.md#known-problems).

| Name | What it is | Status | Document |
|---|---|---|---|
| Edelia (`edelia`) | The planet whose list holds the one finished level and the Infiltration missions after it. | Implemented | [open_space.md](architecture/modules/open_space.md#37-how-a-planet-is-defined--planetconfigresource) |
| Voeter K05M (`voeter_k05m`) | A second planet whose missions are all placeholders. | Implemented — all its missions are locked | [open_space.md](architecture/modules/open_space.md#37-how-a-planet-is-defined--planetconfigresource) |
| Fortuna Space Station (`fortuna_station`) | A station in the hub that offers the race. | Implemented | [open_space.md](architecture/modules/open_space.md#37-how-a-planet-is-defined--planetconfigresource) |
| Edelia's Orbit, mission 1 | Break the blockade round Edelia in the vertical shooter level. | Implemented | [open_space.md](architecture/modules/open_space.md#36-how-a-mission-is-defined--mission_data-resources) |
| Edelia, mission 2 | Destroy an enemy antenna on the ground. | Experimental — opens a test level that has no exit | [open_space.md](architecture/modules/open_space.md#36-how-a-mission-is-defined--mission_data-resources) |
| Edelia's Moon Base, mission 3 | Explore an abandoned station on foot. | Experimental — always locked today | [open_space.md](architecture/modules/open_space.md#36-how-a-mission-is-defined--mission_data-resources) |
| Voeter K05M: Assault, mission 4 | A shooter mission that is only a line in the menu. | Proposed — a menu entry without a level | [open_space.md](architecture/modules/open_space.md#36-how-a-mission-is-defined--mission_data-resources) |
| Voeter K05M: Infiltration, mission 5 | A ground mission that stands in for one not yet made. | Experimental — placeholder, always locked today | [open_space.md](architecture/modules/open_space.md#36-how-a-mission-is-defined--mission_data-resources) |
| Voeter K05M Mines, mission 6 | A ground mission in the mines that is not yet made. | Experimental — placeholder, always locked today | [open_space.md](architecture/modules/open_space.md#36-how-a-mission-is-defined--mission_data-resources) |
| Ore Processing Facility, mission 7 | A ground mission against an ore plant that is not yet made. | Experimental — placeholder, always locked today | [open_space.md](architecture/modules/open_space.md#36-how-a-mission-is-defined--mission_data-resources) |
| Race: First Cup, mission 1 | A race against the rival racers. | Implemented — cannot be opened from the hub | [open_space.md](architecture/modules/open_space.md#36-how-a-mission-is-defined--mission_data-resources) |

## Gameplay systems

| Name | What it is | Status | Document |
|---|---|---|---|
| Health, armour and shields | How hull, shield charges and enemy armour decide what a hit does. | Implemented | [global.md](architecture/modules/global.md#5-integration-recipes--how-to-add-x-to-an-entity) |
| Overheat | Firing heats the guns, and too much heat stops them until they cool. | Implemented | [global.md](architecture/modules/global.md#overheat--overheat_componentgd) |
| Dash | A double-tapped burst of movement in Assault, which slips through attacks when it rolls sideways. | Implemented | [assault.md](architecture/modules/assault.md#player-ship) |
| Open Space flight and boost | Flying with inertia round the hub and spending charges on bursts of speed. | Implemented | [open_space.md](architecture/modules/open_space.md#32-player-entity--openspaceplayership) |
| Aiming and camera | The Open Space ship turns toward the cursor while the camera leads and pulls back with speed. | Implemented | [open_space.md](architecture/modules/open_space.md#325-camera-feel--openspacecamerarig) |
| Weapon modes and unlocks | Switching between main weapons, which have to be found before they can be used. | Implemented | [assault.md](architecture/modules/assault.md#player-ship) |
| Weapon loadout | Fitting a few chosen main weapons and sub-weapons into slots and cycling through them. | Designed, not implemented — partly built | [global.md](architecture/modules/global.md#ship-menu--player_menuplayer_menugd-playermenu) |
| Ship modules | Fitting one found ability into each of the ship's module slots. | Implemented | [SHIP_MODULES.md](../global/ship_modules/SHIP_MODULES.md#1-overview) |
| Progression and saves | What the game remembers between sessions. | Implemented | [game-structure.md](game-structure.md#persistence) |
| Pickups | Things collected by flying into them. | Implemented | [global.md](architecture/modules/global.md#pickups-globalpickups) |
| Scoring and combo | Points for kills, multiplied by a streak that breaks when the player is careless or idle. | Implemented | [scoring.md](game/systems/scoring.md) |
| Skill challenges | Timed moments in a level that pay a bonus for getting through unhurt. | Implemented | [assault-spawning-scoring-internals.md](assault-spawning-scoring-internals.md#4-skill-challenges) |
| Waves and level layouts | A level is drawn in the editor as waves of ships and timed events. | Implemented | [assault.md](architecture/modules/assault.md#levels-are-layouts--how-to-draw-one-phase-15-close) |
| Enemy routes | Drawn paths that Assault ships fly, attacking at marked points. | Implemented | [assault.md](architecture/modules/assault.md#enemy-routes--the-drawn-path-data-and-its-math-phase-15-t2) |
| Difficulty | The chosen setting changes how enemies behave and what appears, not how tough they are. | Implemented | [global.md](architecture/modules/global.md#enemy-difficulty-the-seam-the-maps-and-the-applier-phase-16-t3) |
| Encounters | Groups of hub enemies that appear, give chase, give up and come back. | Implemented | [open_space.md](architecture/modules/open_space.md#33-ambient-patrol--swarm-drone-squad-razor-drone-fighter-pair-gatling-pair-sniper-bomber-ram-corvette-missile-corvette-support-ship-mine-layer-laser-tender-twin-laser-drone-pair-and-the-defended-derelict-site) |
| Squads and messages | Ships of a group tell each other what has happened, and some change tactics. | Implemented | [global.md](architecture/modules/global.md#squadcomms--squad_commsgd-phase-14-t2) |
| Boss phases and reinforcements | Large ships change their behaviour as they are damaged and launch escorts. | Implemented | [global.md](architecture/modules/global.md#boss-phase-ladder--bossboss_phasegd-bossboss_phase_drivergd-enemy-rework-phase-11-t1) |
| Destructible parts | Large enemies are made of guns, engines and cores that are destroyed one by one. | Implemented | [global.md](architecture/modules/global.md#destructible-parts-of-a-large-enemy--enemy_modulegd-modular_hullgd-enemy-rework-phase-10) |
| Hazards | Dangers in the world that hurt, pull or block, and that enemies steer round. | Implemented | [global.md](architecture/modules/global.md#hazards--globalhazards-enemy-rework-phase-6) |
| Wrecks and cover | Dead hulls that stop shots and block sight for both sides. | Implemented | [HAZARD.md](../assault/scenes/hazards/wreck/HAZARD.md) |
| Ability jamming and EMP | Jamming fields and pulses that shut off abilities and stun ships. | Implemented | [PROJECT.md](architecture/PROJECT.md#conventions) |
| Mission select and unlocking | Choosing a mission at a destination, with later ones locked until earlier ones are done. | Implemented | [open_space.md](architecture/modules/open_space.md#35-mission-select-overlay--missionselectmenu--missionlistitem) |
| Race | A sprint to a finish line against rival ships, on a track of boost pads and hazards. | Implemented — cannot be opened from the hub | [assault.md](architecture/modules/assault.md#race-sub-mode) |
| Dialog and cutscenes | Scripted conversations and short films between missions. | Implemented — the intro cannot start level 1 | [shell.md](architecture/modules/shell.md#3-cutscenes--cinematic-playback) |
| Menus, HUD and settings | The pause and ship menus, the on-screen readouts and the stored options. | Implemented | [global.md](architecture/modules/global.md#settings-panel--pause_menusettings_panelgd-settingspanel) |
| Infiltration movement | Eight-way walking, dashing and jumping in the isometric mode. | Experimental | [infiltration.md](architecture/modules/infiltration.md#31-player-controller) |
