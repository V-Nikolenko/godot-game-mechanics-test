# Destructible parts — how large enemies are taken apart piece by piece

**Status:** Implemented

A large enemy is a hull with parts on it: guns, engines, hangars, shield generators and a core. Each part has its own health
and is destroyed on its own. You choose which part to shoot, and what a part does for its ship is lost when you destroy it.

**Concepts:** [health and armour](health_and_armour.md) (what a hull, a plate or a shield does with a hit) ·
[projectiles](projectiles.md) (what each shot reaches) · [hazards](hazards.md#big-ships) (blasts on a big hull) ·
[wrecks and cover](wrecks_and_cover.md) (what the ship leaves when it dies) · [boss phases](boss_phases.md) (what opens the locked parts and
what the ship does as parts fall) · the four ships: [Heavy Gunship](../../../assault/scenes/enemies/heavy_gunship/ENEMY.md),
[Carrier](../../../assault/scenes/enemies/carrier/ENEMY.md),
[Space Fortress](../../../assault/scenes/enemies/space_fortress/ENEMY.md),
[Dreadnought](../../../assault/scenes/enemies/dreadnought/ENEMY.md)

**On this page:** [Which ships are built from parts](#which-ships-are-built-from-parts) ·
[What reaches a part](#what-reaches-a-part) · [What a hit does to the ship](#what-a-hit-does-to-the-ship) ·
[Locked parts](#locked-parts) · [Destroyed parts](#destroyed-parts) · [Parts that cannot be destroyed](#parts-that-cannot-be-destroyed) ·
[Shields on parts](#shields-on-parts) · [Interactions](#interactions) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Rules of play

#### Which ships are built from parts

Four ships are built this way. The health of every part is in the ship's own document.

| Ship | Parts | How the ship dies | How the hull answers a hit |
|---|---|---|---|
| Heavy Gunship | two side batteries, a nose cannon, a rear missile pod, two vents | its hull health runs out | an ordinary hull that takes hits |
| Carrier | two engines, two side guns, two hangars, a core | the core is destroyed | armour: it refuses every hit |
| Space Fortress | five batteries, a hangar, two shield generators, a core | the core is destroyed | armour: it refuses every hit |
| Dreadnought | a torpedo tube, a missile rack, two broadsides, a shield generator, two engines, a core | the core is destroyed | armour: it refuses every hit |

- **Every part has its own health** and takes its own damage. A part is destroyed when that health is gone.
- **Parts are not enemies.** They are not scored on their own. The ship is the enemy, and its death is what is scored
  (see [scoring](scoring.md)).
- **A destroyed part stays destroyed.** Nothing brings it back or opens it again.

#### What reaches a part

A part is hurt by the same shots that hurt any enemy, with the differences below. What each shot does in general is on
[projectiles](projectiles.md).

- **Your bullets and rockets** fly through an armoured hull and hit the first part they meet. The hull does not use them up,
  so a shot crosses it at full damage. On the Heavy Gunship the hull is a body of its own and takes the shot too (see
  [below](#what-a-hit-does-to-the-ship)).
- **Your Mining Laser** burns the open parts that lie on its line. It passes over the hull of the three armoured ships. A
  locked part refuses the burn. See [the Mining Laser](projectiles.md#the-mining-laser).
- **The Plasma Nova** hits every live part on the map at once, wherever it is. A locked part refuses it.
- **Rocks, drifting wrecks and debris** that touch a part hurt it like any ship.
- **Enemy rockets** hurt a part they touch once they are armed. The Heavy Gunship's and the Carrier's own rockets pass their
  own parts altogether. The Space Fortress's and the Dreadnought's own rockets are kept off their parts only until they
  arm, which is when they are clear of the hull. After that they hurt those ships' parts like any other. See
  [friendly fire](projectiles.md#friendly-fire).
- **Enemy beams and rings** never hurt the ship that fired them or its group. Those that cross one of the three armoured
  ships from another ship hurt the open part they cross, the one nearest to where they came from. A beam does one hit each time it strikes again, and a ring does one hit. With no open part crossed,
  the armour only flashes. On the Heavy Gunship they hurt the hull like any ship.
- **Mines, gravity wells and other blasts** that touch one of the three armoured ships are paid by the nearest open part, one
  part for each blast. The part need not lie inside the blast. A locked or destroyed part is never picked, and a ship
  with no open part is not reached. On the Heavy Gunship the hull pays. See [big ships](hazards.md#big-ships).
- **A part's type of damage can be limited.** A part may accept only some kinds of shot. No part of the four ships does
  today, so every kind that reaches a part hurts it.

#### What a hit does to the ship

- **On the three armoured ships, a hit on a part does nothing to the hull.** The hull's health is never lowered by
  parts. Only the death of the core ends the ship.
- **On the Heavy Gunship, a hit on a part is also a hit on the hull.** Each part sits with its outer edge exactly on the
  edge of the hull. A shot that enters through that edge touches the part and the hull in the same moment, and both take it.
  A shot that enters anywhere else hurts only the hull. Destroying every part does not kill the ship: only its hull health does.
- **A part can pass a share of every hit to the hull.** Only the two vents of the Heavy Gunship do it, and they pass all
  of it. See [parts that cannot be destroyed](#parts-that-cannot-be-destroyed).
- **The core is the ship.** When the core of the Carrier, the Space Fortress or the Dreadnought is destroyed, the ship dies
  at that moment, whatever else is left on it. The core is locked until it is meant to be hit (see below).
- **What a lost part costs the ship** is told in the ship's own document: a gun is silent for good, an engine slows or
  bends the ship's path, a hangar launches no more. What a lost part changes in the fight is on [boss phases](boss_phases.md).

#### Locked parts

- **A locked part takes nothing.** Whatever hits it, from a bullet to a beam, the Plasma Nova or a level laser, it only flashes white and loses no
  health. The shot is not used up: it flies on and can hit what lies behind.
- **A locked part is not a target.** Blasts and enemy beams skip it, and guided rockets aim at open parts.
- **The ship opens its parts.** What opens a locked part depends on the ship: a hangar opens while its doors are open, the
  shield generators and the core of the Space Fortress open at their own phases, the core of the Carrier opens when enough
  of its outer parts are gone. The Dreadnought locks nothing, so you choose the order. The Heavy Gunship's vents open while the
  ship vents. Which part opens when is in the ship's document.
- **A part can lock again.** A part that was opened can be closed, and while it is closed it takes nothing.
- **A shield on a locked part does nothing.** See [shields on parts](#shields-on-parts).

#### Destroyed parts

- **The part stays on the hull as wreckage.** It changes to a broken look, its guns stop for good, its light goes out and it blows up
  once. The explosion does not turn with a spinning hull.
- **A wreckage part blocks nothing.** Ships and shots pass through it, and it is no cover. Guided rockets no longer aim at it.
- **A shot that kills a part is used up.** It does not carry on to the next part. A shot that arrives after the part is
  destroyed passes through.
- **A part shows its damage.** Once it is down to half its health it throws sparks, so you can see which part is close to
  falling.
- **A destroyed part leaves no cover of its own.** The wreckage goes with the hull. The cover a ship leaves when it
  dies is described on [wrecks and cover](wrecks_and_cover.md).

#### Parts that cannot be destroyed

A part may have no health to lose. The two vents of the Heavy Gunship are such parts.

- **It never becomes a wreck.** It takes any hit that reaches it, and nothing is ever taken from it.
- **It is open only when the ship opens it.** Closed, it refuses like any locked part, and the shot only hurts the hull once.
  Open, it passes every hit on to the hull as well, so a shot through its edge hurts the hull twice.

#### Shields on parts

- **A shield can cover one part.** A shield on a part protects that part and nothing else. It takes the hit before the
  part does. The Heavy Gunship's nose cannon has one, and the Space Fortress, the Carrier and the Dreadnought keep
  bubbles over some of their parts. See [enemy shields](health_and_armour.md#enemy-shields).
- **A shield on a locked part absorbs nothing**, because the part takes nothing.
- **A shield on a part does not protect the hull.** On the Heavy Gunship a shot through the cannon's edge still
  hurts the hull.

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Armour and deflection | An armoured hull refuses a hit, and the shot flies on to the part behind it. | [health and armour](health_and_armour.md#deflection-and-breakable-plates) |
| Enemy shields | A shield can cover a part, and does nothing on a locked one. | [health and armour](health_and_armour.md#enemy-shields) |
| Projectiles | Each shot has its own list of what it reaches. Parts are on that list. | [projectiles](projectiles.md) |
| Blasts on big hulls | The nearest open part pays, one for each blast. | [hazards](hazards.md#big-ships) |
| Wrecks and cover | A destroyed part leaves no wreck of its own. A dead ship leaves pieces of hull. | [wrecks and cover](wrecks_and_cover.md) |
| Boss phases | What a lost part opens, speeds up or silences. | [boss phases](boss_phases.md) |
| Scoring | Only the ship's death is scored, not a part's. | [scoring](scoring.md) |
| Jamming and EMP | An EMP is measured from the edge of a big hull, not from its centre. | [jamming and EMP](jamming_and_emp.md) |

## Stats

What every part shares. The health, place and role of each part are in the document of its ship.

| Property | Value | Setting |
|---|---|---|
| Health of a part | 100 unless the part sets its own | `max_health` |
| Indestructible part | 0 health | `max_health` = 0 |
| Share of a hit passed to the hull | 0 on every part but the Heavy Gunship's vents (1.0) | `hull_share` |
| Starts open | yes (false for the parts a ship opens later) | `starts_vulnerable` |
| Sparks begin at | 0.5 of its health | `damaged_ratio` |
| Role | weapon, engine, hangar, core or weak point | `role` |
| Colour of a wreck without its own picture | grey-blue tint | `EnemyModule.WRECK_TINT` |

Per-ship health of parts: [Heavy Gunship](../../../assault/scenes/enemies/heavy_gunship/ENEMY.md#parts-modules-enemymodules-modularhull-beside-them),
[Carrier](../../../assault/scenes/enemies/carrier/ENEMY.md#parts-modules-enemymodules-modularhull-beside-them),
[Space Fortress](../../../assault/scenes/enemies/space_fortress/ENEMY.md#parts-modules-enemymodules-modularhull-beside-them),
[Dreadnought](../../../assault/scenes/enemies/dreadnought/ENEMY.md#parts-modules-enemymodules-modularhull-beside-them).

## Implementation

### Owner scripts

`global/components/enemy_module.gd` (`EnemyModule`, one part) and `global/components/modular_hull.gd` (`ModularHull`, the
ship's list of parts, forwards `hull_share`, builds the parts' gun mounts). Each ship's own script decides what a lost part
means. The code description, the scene shape, the API and the traps are in
[global_combat.md](../../architecture/modules/global_combat.md#destructible-parts).

### Who uses it

The Heavy Gunship, the Carrier, the Space Fortress and the Dreadnought. A blast or beam on the three armoured ships asks the
ship which part pays (`hull_reach.gd`).

### Tests

`tests/integration/test_enemy_module.gd` (fixture `tests/helpers/fixture_modular_host.tscn`: an armoured root and an open,
a locked and a laser-only part) covers the hit rule, locking, destruction, `hull_share` and the beam and nova.
The ships' own `test_*_incoming_damage_paths.gd` and `test_heavy_hazards.gd` cover what reaches a part on each ship.
