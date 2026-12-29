# Hazards — dangers in the world, and how ships feel and avoid them

**Status:** Implemented

A hazard is a danger that sits in the field or is left behind by an event: a pull, a swirl, a slow, a burn, a rock or a
column of laser light. Ships of both sides feel it, enemies try to steer round it, and you can lead enemies into it.

**Concepts:** [health and armour](health_and_armour.md) (what a burn does to a ship that is shielded or armoured) ·
[projectiles](projectiles.md) (what bends in a field, and what hits a rock) · [jamming and EMP](jamming_and_emp.md) (the EMP zone and the
jamming fields) · [wrecks and cover](wrecks_and_cover.md) (wrecks, which are hazards and cover) ·
[mines](../../../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md) · [enemy behaviour](enemy_behaviour.md) · [race](race.md)

**On this page:** [The kinds of hazard](#the-kinds-of-hazard) · [How a field acts](#how-a-field-acts) ·
[Who feels a hazard](#who-feels-a-hazard) · [Hull stress](#hull-stress) · [Big ships](#big-ships) ·
[Rocks and laser columns](#rocks-and-laser-columns) · [How enemies avoid hazards](#how-enemies-avoid-hazards) ·
[Using hazards as bait](#using-hazards-as-bait) · [Interactions](#interactions) · [Stats](#stats) ·
[Implementation](#implementation)

## Design

### Rules of play

#### The kinds of hazard

Each has its own document with its values; this page tells the rules they share.

| Hazard | What it does | Document |
|---|---|---|
| Gravity well | Pulls ships toward a core and burns the hulls close to it. Permanent. | [Gravity Well](../../../assault/scenes/hazards/gravity_well/HAZARD.md) |
| Energy anomaly | Swirls ships sideways while it is lit. Pulses on a rhythm. | [Energy Anomaly](../../../assault/scenes/hazards/energy_anomaly/HAZARD.md) |
| Gravity field | Slows ships. A gravity bomb leaves it where it burst, and it fades. | [Gravity Field](../../../assault/scenes/hazards/gravity_field/HAZARD.md) |
| Reactor field | Burns ships. An explosive wreck leaves it where it blew up. | [Reactor Field](../../../assault/scenes/hazards/reactor_field/HAZARD.md) |
| Engine wake | Burns ships. A capital ship leaves it behind its engines, and it never hurts the ship that left it. | [Engine Wake](../../../assault/scenes/hazards/engine_wake/HAZARD.md) |
| EMP zone, jamming field | Knock out or lock the systems of whoever is inside. | [jamming and EMP](jamming_and_emp.md) |
| Big and small asteroid | Drifting rocks that hurt on touch. A big one breaks into small ones. | [Big Asteroid](../../../assault/scenes/hazards/big_asteroid/HAZARD.md), [Small Asteroid](../../../assault/scenes/hazards/small_asteroid/HAZARD.md) |
| Laser ray | A column of laser light that warns first and then kills what it touches. | [Laser Ray](../../../assault/scenes/hazards/laser_ray/HAZARD.md) |
| Minefield | A placed cluster of mines with a blinking buoy. | [Minefield](../../../assault/scenes/hazards/minefield/HAZARD.md) |
| Wrecks and debris | Dead hulls that give cover, and drifting scrap that hurts on touch. | [wrecks and cover](wrecks_and_cover.md) |

#### How a field acts

- **Fields are felt, not hit.** A ship, a shot and a beam fly through a field as through empty space. A field has no
  body to run into, and none of them blocks anyone's line of sight.
- **A pull** drags toward the centre. It is at full strength in the core and fades to nothing at the rim.
- **A swirl** pushes sideways around the centre, one way for each anomaly. It only acts while the anomaly is lit, and the
  anomaly shows its warning, its lit phase and its quiet phase. It never turns a ship, only moves it.
- **A slow** takes a share of a ship's thrust, top speed, dash and boost. It never touches turning or firing.
- **Hull stress** is damage dealt to every ship inside a field's burning area, again and again for as long as it stays.
- **Fields add up, slows do not.** Pulls and swirls from several fields are summed. Slows are not: only the strongest
  counts, and no slow ever takes more than half of a ship's speed.
- **A field that is dark does not act.** An anomaly in its quiet phase does nothing, and enemies stop avoiding it.

#### Who feels a hazard

Both sides feel hazards. Enemies feel them in proportion to their mass: a light drone is dragged easily, a heavy ship
hardly at all. You feel them in full.

- **Open Space:** a pull works on your velocity. Your thrust loses to a well when you are close to its core, so you have to
  boost out. An engine boost ignores the pull for as long as it runs.
- **Assault:** a pull makes your ship drift, and you are kept inside the arena. A slow cuts your movement and dash speed.
- **Bending:** guided rockets of both sides and every bomb (gravity bomb, pursuit bomb, energy torpedo; see [BOMBS.md](../../../assault/scenes/projectiles/enemy_ordnance/BOMBS.md)) bend in a pull. Bullets, enemy rounds, mines and beams fly
  straight.
- **A level's route ships feel no pull.** They keep their scripted flight and fire; in the first level these are its Heavy
  Gunships and its Carrier. Other enemies that fly freely feel it.

#### Hull stress

- A shield does not catch a burn. It reaches the hull of an enemy whatever shield the enemy feeds. Armour that refuses
  every hit refuses a burn too: a Ram Corvette with its plates, and the armoured bosses. Your own shield charge absorbs a
  burn like any other hit.
- A hazard that burns hurts both sides, the player and the enemies alike, and never a ship it exempts, such as the ship
  that left an engine wake.
- A burn is the same for every ship inside the area. A ship is inside when its centre is, except the large ships below.

> **Undecided:** allied fighters take no hull stress, no blast from an exploding wreck and no placed mine, although beams
> and rocks hurt them. Whether that is meant is written nowhere.

#### Big ships

The Heavy Gunship, the Carrier, the Space Fortress and the Dreadnought are too big to be judged by their centre.

- A burn or a blast reaches one of them when it touches its **hull**, not its centre. The edge of the hull counts.
- One blast pays once. On the three armoured ships the nearest part that is open and can be hurt takes it; a locked part is
  never picked. On the Heavy Gunship the hull takes it.
- A ship that is dying, or has no part open, is not reached.
- The part need not lie inside the blast: it is enough that the hull does.

#### Rocks and laser columns

Two hazards hurt by touch and are not fields.

- **Asteroids** drift down a path the level has fixed. They hurt every ship that touches them: you, allied fighters
  and every enemy ship, and the armour of a heavy ship decides how much gets through. Enemy
  rockets, beams and rings break a rock, and your rockets do. Your ordinary guns do not: a bullet is used up on a big
  rock. A big rock that breaks throws a few small ones, more slowly, in the direction it was flying; a small one breaks
  into nothing.
- **Laser columns** warn with a thin line and then kill. In a level they hurt only the player's side: you and your allied
  fighters, never an enemy. A shield charge or the moment of invincibility after a hit only delays it, because the column
  strikes again while you stay in it. Lasers set up by the race track hit every kind of ship: see [race](race.md#lasers).

#### How enemies avoid hazards

- **Each ship has its own nerve.** A ship's profile says how readily it steers round a danger, how close it will skim the
  edge, and how much of a pull or slow it feels. A drone skims the very rim of a well; a sniper keeps well clear. The
  values are in each enemy's document, and the table of all of them is in the
  [enemy roster](../../enemy-roster.md#hazard-profile-and-wrecks).
- **A clear way is not changed.** A ship only bends its course when something is in its way. Then it takes the clearest
  heading nearest to the one it wanted, keeps to the side it chose and never stops dead: it circles the edge.
- **It avoids what is registered as a danger:** every field while it is acting or warning, mines, laser columns before and
  while they are lit (it steers round the ends of a wall), and wrecks. It does not steer round asteroids. A ship ignores a
  cover it is itself using, a twin pair ignores its own beam, and the ship that left an engine wake ignores it.
- **A committed attack ignores hazards.** Every burst, dash or charge flies straight in. A ship that starts one while a
  well lies in its way is still pulled by it, and cannot turn aside.
- **A ship on a level route avoids nothing.** It flies its drawn path.
- **Ships that fly along their nose** (the Dreadnought) turn their heading round a hazard instead of sliding sideways.
- A few ships switch avoidance off for a reason of their own, for example near a fixed destination; that is told in their
  documents.

#### Using hazards as bait

Because a committed run cannot be bent, you can lure ships into a hazard: stand so that a charging Ram Corvette, a Swarm
Drone's burst or a twin-laser drone's advance crosses a well. The Ram Corvette does the same to you on purpose and lines
up its charge to shove you into a well. Wrecks and rocks the enemy uses as cover are told on [wrecks and cover](wrecks_and_cover.md).

### States

A pulsing field (an anomaly, an EMP zone, a jamming field) cycles through **warning**, **active** and **quiet**. It acts
only while active and shows its warning before. A field that has a lifespan (a gravity field, a reactor field, an engine
wake) fades and then frees itself. A laser column warns, charges, fires and dissolves.

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Shields and armour | A burn skips enemy shields; armour that refuses hits refuses it too. | [health and armour](health_and_armour.md) |
| Projectiles | Guided rockets and bombs bend in a field; other shots fly straight. | [projectiles](projectiles.md) |
| Wrecks | An exploding wreck leaves a reactor field; wrecks are avoided and used as cover. | [wrecks and cover](wrecks_and_cover.md) |
| EMP and jamming | The EMP zone and the jamming field are hazards that act on abilities. | [jamming and EMP](jamming_and_emp.md) |
| Mines | A placed mine is a hazard for steering and a blast for damage. | [MINES.md](../../../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md) |
| Enemy behaviour | Avoidance is part of how an enemy flies; a committed attack ignores it. | [enemy behaviour](enemy_behaviour.md) |
| Level routes | A route ship avoids nothing and feels no pull. | [enemy_routes.md](enemy_routes.md#who-flies-a-route) |
| Race | The race track places asteroids, walls and lasers with their own rules. | [race](race.md) |

## Stats

Values of one hazard are in its document. This table puts side by side the ones that decide how the hazards compare.

| Property | Value | Setting |
|---|---|---|
| Strongest slow, whatever the fields | 50 % of speed | `Hazards.MAX_PENALTY` |
| Gravity well: reach / core / pull | 420 px / 90 px / 520 px/s² | `radius`, `core_radius`, `pull_force` |
| Gravity well: burn | 5 every 0.5 s, within 150 px of the centre | `stress_damage`, `stress_period`, `damage_radius` |
| Energy anomaly: reach / swirl | 300 px / 260 px/s² | `radius`, `tangential_force` |
| Energy anomaly: warning / active / quiet | 1.0 s / 2.5 s / 3.0 s | `cycle_telegraph`, `cycle_active`, `cycle_quiet` |
| Gravity field: reach / slow / life | 150 px / 40 % / 3.5 s | `radius`, `movement_penalty`, `duration` |
| Reactor field: reach / burn / life | 90 px / 4 every 0.5 s / 2.0 s | `radius`, `stress_damage`, `duration` |
| Engine wake: reach / burn / life | 40 px / 5 every 0.5 s / 3.0 s | `radius`, `stress_damage`, `duration` |
| Big / small asteroid: touch damage | 40 / 30 | `contact_damage` |
| Big asteroid: shards | 2 to 4, at half the rock's speed | `split_min`, `split_max`, `split_speed_factor` |
| Laser ray: damage | 9999 (kills) | `_KILL_DAMAGE` in `laser_ray.gd` |
| Avoidance: look-ahead | 0.6 s | `Steering.CONTEXT_LOOKAHEAD` |
| Avoidance: heading choices | 16 | `Steering.CONTEXT_SLOTS` |

## Implementation

### Owner scripts

`global/hazards/hazards.gd` (the registry and the sums), `hazard_field.gd` (the field every pull, swirl, slow and burn
shares), `hazard_info.gd` (what a hazard reports), `hazard_drift.gd` (a ship's drift), `hull_reach.gd` (big hulls) and
`global/enemy_ai/enemy_mover.gd` with `steering.gd` (avoidance). The hazards themselves are in
`assault/scenes/hazards/<name>/`. How they work: [global_hazards.md](../../architecture/modules/global_hazards.md). What a node must do to count as a hazard (answer `hazard_info()`, register and unregister): [the hazard contract](../../architecture/modules/global_hazards.md#the-hazard-contract).

### Who uses it

Assault and Open Space, for both players and every ship that flies free. A hazard is only planted if the level has a place
for it: a level or hub without one gets none of the wrecks, burning fields or slows that events would leave.

### Traps

- A hazard created while the game is running is attached late, through `spawn_into()`, because kills happen inside a physics
  step. A pooled hazard (a mine) registers when it is launched, not when it enters the tree.
- In a test, a hazard needs `add_child_autofree`: the registry is shared by every test. Switching `monitorable` on an
  overlapping area reports nothing, so switch the shape too.
- A ship with mass sets `hazard_fine_drift`, or a weak pull is rounded to nothing.

### Tests

`tests/unit/test_hazards.gd` (registry and sums), `test_hazard_field.gd` (the field), `test_context_avoidance.gd`
(avoidance), `test_enemy_mover.gd` (the mover), `tests/integration/test_player_hazards.gd` (pull and slow on both ships),
`test_heavy_hazards.gd` (big hulls), and one test file for each hazard in its `HAZARD.md`.
