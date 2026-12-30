# Boss phases and reinforcements — how large ships change as you take them apart

**Status:** Implemented

A large ship does not fight the same way from start to end. It steps through a fixed ladder of phases as you destroy its parts or
wear down its hull, launches escorts from particular parts, and in its last phase some of them ram you or burn a trail behind
their engines. Each step tells you that something you did worked, and each part you take out changes what you fight next.

**Concepts:** [destructible parts](destructible_parts.md) (the parts that set these steps off) ·
[health and armour](health_and_armour.md) (what a generator bubble does) · [attack warnings](attack_warnings.md) (the lights and
lanes used here) · [hazards](hazards.md#big-ships) (the wake puff) · [scoring](scoring.md#ships-launched-by-a-carrier-or-a-boss) (what an escort pays) ·
[wrecks and cover](wrecks_and_cover.md#hull-pieces-of-the-heavy-ships) (what the dead ship leaves) · the four ships:
[Heavy Gunship](../../../assault/scenes/enemies/heavy_gunship/ENEMY.md), [Carrier](../../../assault/scenes/enemies/carrier/ENEMY.md),
[Space Fortress](../../../assault/scenes/enemies/space_fortress/ENEMY.md), [Dreadnought](../../../assault/scenes/enemies/dreadnought/ENEMY.md)

**On this page:** [The ladder](#the-ladder) · [The four ladders](#the-four-ladders) · [Reinforcements](#reinforcements) · [The ram](#the-ram) ·
[The exhaust wake](#the-exhaust-wake) · [When a boss dies](#when-a-boss-dies) · [Interactions](#interactions) · [Stats](#stats) ·
[Implementation](#implementation)

## Design

### Rules of play

Four ships use these rules. Three are bosses: the Carrier, the Space Fortress and the Dreadnought. The Heavy Gunship is not a boss
but uses the same ladder, so that one rule serves it in the hub, in Assault and on a route. Never call a boss a "station": the hub has a
Fortuna Space Station of its own.

#### The ladder

- **A ship's phases are a list, and it walks down it one way.** It starts in the first phase. A phase is entered when its
  condition holds, and the ship never goes back: healing a hull or a part does not undo a step, and a later phase never skips the
  one before it.
- **A condition is one of two kinds.** Either a number of parts is destroyed (a count among named parts, or among one kind of
  part), or the health of the ship, or of one part such as the core, has fallen to a fraction. A fraction counts as reached
  exactly at its value, not one point above it.
- **One hit can pass two steps.** When one blow satisfies the condition of the next phase and of the one after it, the ship enters
  both, in order, inside that hit.
- **Every phase after the first changes at least two things** out of six: how it moves, what it fires, what you can hit, the
  space around it, what it launches, and how it looks. A step that changed only one would not be a step. The first phase has nothing
  to change.
- **The ladder decides when; the ship decides what.** The ladder applies nothing. The ship listens to each step and changes
  itself as each step is entered, inside the hit that caused it. On the Carrier, the Space Fortress and the Dreadnought, a step
  entered while the ship is dying changes nothing.
- **It works in every mode.** The ladders are entered the same way in the hub, in Assault and on a route. What a step does can
  differ by mode, and the ship's own document says how.
- **A ship can have two ladders.** When the order of destruction is free, one ordered list cannot describe it, so the ship runs
  two lists side by side. Only the Dreadnought does: one for its hull and one for its engines.

#### The four ladders

| Ship | Phases, in order | What a step changes |
|---|---|---|
| Heavy Gunship | Controlled → Overheat → Emergency | Overheat: its broadside becomes a wall of fire and it builds heat. Emergency: it boosts away from you, adds rear missiles and stops building heat. |
| Carrier | Screen → Underway → Core exposed → Overload | Underway: the bubbles over its engines and hangars are gone for good, and its side beam is armed. Core exposed: the core opens, the missile bank is armed, it panics and launches an emergency wave. Overload: the exhaust burns and, in the hub, it rams. |
| Space Fortress | Batteries → Shields exposed → Core exposed → Critical | Shields exposed: both generators open, the hull spins and fires spokes, and the hangar starts launching. Core exposed: the core opens and the fortress starts to move. Critical: its weapons fire faster, and the hangar launches one more wave. |
| Dreadnought | Hull: Hunting → Critical. Engines: Twin engines → Listing → Crippled | Critical: it rams. Listing: the surviving engine overburns its wake and the path bends. Crippled: it cannot move or lay a wake, and its weapons fire faster. |

What each phase does in detail, and how the ship looks in each, is in the ship's own document. The settings that decide when a step
comes are under [Stats](#stats).

#### Reinforcements

Escorts launch from particular parts, so destroying a part changes what you fight next.

- **The doors warn first.** Before a launch, the part's doors open and its light turns yellow. The warning lasts a moment, so you can
  shoot the escorts as they come out or the part itself. Where a part is locked, as on the Carrier's hangars and the Fortress's
  hangar, it can be hit only while its doors are open.
- **A wrecked bay launches nothing, ever.** A launch that is still behind its doors when its part dies never comes out. The one exception is a part that is meant to
  launch as it dies: a weapon of the Dreadnought launches once from its wreck, after the door warning. That is its only chance: if
  there is no room, nothing comes.
- **A launch happens only if it fits.** The ship has a limit on how many escorts live at once. A launch with room for fewer than its
  full number puts out as many as fit, and one with no room is skipped. The Carrier's hangars do not skip a timed launch: they keep their
  doors shut and open when an escort is gone. A launch caused by a loss is skipped even there.
- **Nothing launches while the ship is not fighting.** While it has not yet engaged you, while an EMP holds it or while it is
  dying, the clocks stand still, queued launches wait and open doors close.
- **What launches depends on the part and the phase.** Some bays launch on a clock once a phase has switched them on. Some launch
  one wave each time a part of their half is destroyed. A ship can also ask for one emergency wave when it enters a phase. The
  [table below](#reinforcements-of-the-ships) lists them. A bay that was lost for good stays lost, whatever the phase.
- **Assault can launch something else.** In Assault a bay can have its own ships, number and rhythm, and a limit on how many
  launches it makes in one life. In Assault, escorts can also fly a drawn route from the bay. The ship's document says which do.
- **Escorts are ordinary ships on the boss's side.** Beams and rings of the boss pass them (see [projectiles](projectiles.md#who-can-hit-whom)). They pay their points and grow your
  combo, but belong to no wave and cost nothing if they get away (see [scoring](scoring.md#ships-launched-by-a-carrier-or-a-boss)).
- **Escorts die with their ship.** When the boss dies or is removed, every escort is destroyed at once and pays nothing.
- **The stretch waits for them, but only up to its time limit.** A part of a mission that ends when every enemy is gone does
  not end while the boss or its escorts remain. It waits at most as long as the stretch allows; then the boss is removed and the
  mission goes on (see [waves and layouts](waves_and_layouts.md#how-a-stretch-ends)).

> **Undecided:** the stretch with the Space Fortress has a long limit and nothing in the fortress's own behaviour ends the
> fight, so after the limit it is removed without a message. Whether the limit is a rule of the fight or only a safety net is
> open (see [discrepancies](../../discrepancies.md#undecided-the-game-may-be-wrong)).

#### The ram

A capital ship can turn on you and charge. One fair set of rules serves the Dreadnought, in its last phase, and the Carrier, once it
is overloaded and only in the hub. The Carrier needs a live engine to ram; in Assault it does not ram.

- **It lines up first.** The ship turns its nose onto where you are going to be, a little ahead of you. If it cannot line up within
  a time, it gives up and tries again soon, and the charge is never crooked.
- **A lane shows where it will go.** The lane is as wide as the hull and as long as the charge. The ship keeps following you for the
  first part of the warning. Then the lights turn white and the line is frozen: where it points is where the ship will go, and you
  have the rest of the warning to get out of the way.
- **The charge is straight and fixed.** It runs to the frozen end point and no further, so crawling afterwards does not make it
  longer. The ship's contact damage is far higher while it charges. The Dreadnought's charge ignores
  hazards, so you can lure it into a well.
- **A charge that would be too short is called off.** The Carrier does not charge a line that is too short once the line is frozen.
- **The ship's own movement decides how the charge ends.** The Dreadnought stops at once; the Carrier is held still in every step except the
  charge, so it does not coast on after it.
- **Then it rests.** After the charge the ship is slow and open to your fire. It rams again only after a long pause. A line-up
  that gave up costs a short pause.
- **Something can call it off.** An EMP, the ship's death or the loss of its last engine ends a ram on the spot: no lane, no boost.
- **The Carrier holds its other attacks.** While a Carrier ram is due, no new side beam, missile salvo or ring starts, and beams
  and rings stay held until its rest is over.
- **In Assault the Dreadnought dives.** It charges only in a narrow cone straight down, and its line stops short of the edge of the view.

#### The exhaust wake

The burning puffs behind a capital ship's engines hurt anything that flies through them. See [hazards](hazards.md#big-ships) for
what a puff does.

- **Each live engine lays a puff every fixed distance it travels.** A ship that stands still lays nothing.
- **It never hurts its own side.** The ship, its escorts and everything in its group fly through it unharmed, and the AI of the
  others steers around it.
- **A destroyed engine stops laying at once.**
- **The Dreadnought lays it while it is engaged, until it is crippled.** Once it lists, the remaining engine burns bigger and longer. Crippled, it lays none.
- **The Carrier lays it only once it is overloaded,** with smaller puffs.
- **There is a limit.** A ship has a fixed number of its own puffs alive at once. Beyond it, a puff is simply not laid.

#### When a boss dies

- **The ship dies at once when its core is destroyed** (see [destructible parts](destructible_parts.md#what-a-hit-does-to-the-ship)).
  It stops firing and its escorts are destroyed in the same moment, unpaid.
- **The Space Fortress and the Dreadnought die slowly.** A chain of blasts runs across the hull, the camera shakes, and the hull
  drifts in a slowing spin and burns dark. Then the hull is removed and leaves its pieces of wreck.
- **The Carrier dies like an ordinary ship,** without the chain of blasts, but its escorts are given a moment so that their
  explosions are seen. It leaves a wreck only by chance.

> The wreck pieces themselves are on [wrecks and cover](wrecks_and_cover.md#hull-pieces-of-the-heavy-ships).

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Destructible parts | The loss of parts is the usual condition for a step. Parts that are locked open at their step. | [destructible parts](destructible_parts.md) |
| Health and armour | A bubble over a part is raised at the start and taken down by a phase. | [health and armour](health_and_armour.md#enemy-shields) |
| Attack warnings | Yellow doors before a launch; white lights once a ram is frozen; the lane. | [attack warnings](attack_warnings.md) |
| Hazards | The wake is a hazard puff that spares the ship's own side. | [hazards](hazards.md#big-ships) |
| Scoring | An escort pays its kill and combo, and nothing once its ship is dying. | [scoring](scoring.md#ships-launched-by-a-carrier-or-a-boss) |
| Jamming and EMP | An EMP stops the clocks, closes the doors and calls off a ram. | [jamming and EMP](jamming_and_emp.md) |
| Wrecks and cover | The dead ship leaves pieces of hull. | [wrecks and cover](wrecks_and_cover.md#hull-pieces-of-the-heavy-ships) |

## Stats

What the shared part owns is the rule. The values come from each ship's own configuration, so the table names the setting. A value
that is not listed there is fixed in the ship's scene.

### The settings of the ladders

| Ship | Phase | Entered when | Setting |
|---|---|---|---|
| Heavy Gunship | Overheat | hull health at or below 60 % | `overheat_ratio` |
| Heavy Gunship | Emergency | hull health at or below 30 % | `emergency_ratio` |
| Carrier | Underway | 2 of its 6 outer parts (guns, engines, hangars) are destroyed | `underway_count` |
| Carrier | Core exposed | 3 of its 6 outer parts are destroyed | `core_exposure_count` |
| Carrier | Overload | core health at or below 40 % | `overload_ratio` |
| Space Fortress | Shields exposed | 2 of its 5 batteries are destroyed | `shields_exposed_battery_losses` |
| Space Fortress | Core exposed | both shield generators are destroyed | the scene |
| Space Fortress | Critical | core health at or below 40 % | `critical_core_ratio` |
| Dreadnought, hull | Critical | core health at or below 35 % | `critical_core_ratio` |
| Dreadnought, engines | Listing | 1 of its 2 engines is destroyed | the scene |
| Dreadnought, engines | Crippled | both engines are destroyed | the scene |

The Space Fortress's, the Carrier's and the Dreadnought's config wins over the scene: the ship writes it onto its own copy of the
phase before the ladder starts.

### Reinforcements of the ships

| Ship | Bay | Launches | Setting |
|---|---|---|---|
| Space Fortress | hangar | from Shields exposed, 3 drones every 12 s, the first after 2 s (Assault: 2 per 14 s) | `count`, `period`, `assault_count`, `assault_period` of the bay |
| Space Fortress | hangar, once | 4 drones on entering Critical, if the hangar lives | `hangar_surge_count` |
| Space Fortress | north and south shield generators | 2 defenders each time one part of that half is destroyed (north: artillery, missile battery, hangar; south: spread, pulse, sweep battery) | `count`, `watch_ids` of the bay |
| Dreadnought | each of its 4 weapons | 2 Gatling Interceptors out of the wreck, once | `count` of the bay |
| Carrier | each hangar | 2 children every 9 s while there is room (port first at 3 s, starboard 4 s later); Assault: once per hangar per life | `launch_period`, `first_launch_delay`, `starboard_launch_delay` |
| Carrier | a gun of the same side | one more launch of the same size when the gun is destroyed | `loss_count` |

| Property | Space Fortress | Dreadnought | Carrier | Setting |
|---|---|---|---|---|
| Live escorts at most, hub | 6 | 6 | 6 (3 per hangar) | `escort_cap_open_space`, `carrier_live_cap`, `hangar_live_cap` |
| Live escorts at most, Assault | 4 | 4 | 6, and one launch per hangar per life | `escort_cap_assault`, `assault_launch_limit` of the bay |
| Door warning | 0.8 s (defenders 1.0 s), held open 2.0 s | 0.8 s, held open 0.6 s | 0.8 s, held open 2.0 s | `door_seconds`, `open_hold_seconds`, `door_open_seconds`, `door_hold_seconds` |
| Launch boost | 300 px/s for 0.4 s | 300 px/s for 0.4 s | 300 px/s for 0.4 s | `escort_boost_speed`, `escort_boost_seconds`, `launch_boost_speed`, `launch_boost_seconds` |
| Escorts kept after the ship goes | until the hull is freed | until the hull is freed | 1.0 s | `ESCORT_LINGER` (Carrier) |

### The ram

| Property | Dreadnought | Carrier | Setting |
|---|---|---|---|
| Rams in | Critical, with an engine alive, in both modes | Overload, hub only, with an engine alive | the ship's brain |
| First ram after the phase begins | 2.0 s | 0.5 s | `ram_first_delay` |
| Gives up lining up after | 6.5 s | 5.0 s | `ram_line_up_cap` |
| Aim tolerance | 8° | 8° | `ram_aim_tolerance_deg` |
| Warning, and how much of it follows you | 1.2 s, the first 40 % | 1.2 s, the first 40 % | `ram_wind_up_seconds`, `ram_track_fraction` |
| Charge speed and longest charge | 560 px/s, 2.0 s | 560 px/s, 2.0 s | `ram_speed`, `ram_max_time` |
| Overshoot past your position | 300 px (Assault 150) | 200 px | `ram_overshoot`, `assault_ram_overshoot` |
| Shortest charge allowed | no minimum | 240 px | `ram_min_length` |
| Contact damage while charging, and otherwise | 35, otherwise 25 | 35, otherwise 15 | `ram_damage`, `collision_damage` |
| Rest after a charge | 2.0 s | 2.0 s | `ram_recover_seconds` |
| Next ram after a charge | 8.0 s | 8.0 s | `ram_cooldown` |
| Next ram after a called-off line-up | 2.0 s | 2.0 s | `ram_retry_delay` |
| Assault dive | within 50° of straight down, 16 px from the edge | none | `assault_ram_max_from_vertical`, `assault_ram_edge_margin` |

### The exhaust wake

| Property | Dreadnought | Carrier | Setting |
|---|---|---|---|
| Lays when | engaged and not crippled, with an engine alive | overloaded | the ship's brain; the Carrier's root |
| One puff every | 48 px of travel | 48 px of travel | `wake_spacing`, `exhaust_spacing` |
| Own puffs alive at most | 40 | 24 | `wake_max_live`, `exhaust_max_live` |
| Size of a puff | 1.0 (Listing: 1.3 wide and 1.3 longer) | 0.8 | `listing_wake_radius_factor`, `listing_wake_life_factor`, `exhaust_radius_factor` |

### When a boss dies

| Property | Value | Setting |
|---|---|---|
| Death sequence of the Space Fortress and the Dreadnought | 2.4 s, 10 blasts | `death_sequence_duration`, `death_blast_count` |

## Implementation

### Owner scripts

All in `global/boss/`: `BossPhase` and `BossPhaseDriver` (the ladder), `ReinforcementBay`, `BossReinforcements` and `EscortContainer`
(escorts), `ShieldSector` (the bubbles), `RamCycle` and `RamLane` (the ram), `WakeTrail` (the wake), `BossDeathSequence` (the
death). Each ship's own script decides what a step, a launch or a ram means. The code description, the API and the traps are in
[global_combat.md](../../architecture/modules/global_combat.md#boss-phase-ladder).

### Who uses it

The Carrier, the Space Fortress, the Dreadnought and the Heavy Gunship (ladder only). Which of the four use the death sequence,
the ram and the wake is in the tables above.

### Tests

`tests/unit/test_boss_phase_driver.gd` and `tests/integration/test_boss_phase_rules.gd` (every ladder shipped) cover the ladder.
`tests/integration/test_boss_reinforcements.gd` and `test_boss_escort_routes.gd` cover the launcher. `tests/unit/test_ram_cycle.gd`,
`test_dreadnought_ram.gd`, `test_carrier_ram.gd` cover the ram. `tests/unit/test_wake_trail.gd` and `test_dreadnought_wake.gd`
cover the wake. `tests/integration/test_boss_death_sequence.gd` covers the death.
