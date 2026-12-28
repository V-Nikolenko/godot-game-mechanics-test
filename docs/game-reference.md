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
