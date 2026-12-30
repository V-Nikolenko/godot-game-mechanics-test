# Projectiles — who hits whom, what can be shot down and where shots end

**Status:** Implemented

Every shot in a fight follows the same few rules: which side it hurts, whether it can itself be shot down, what is left
when its shooter dies and where it ends. Read the table to know what your shots reach and what an enemy's shots reach,
and read the tactics to use enemy rockets against enemies.

**Concepts:** [health and armour](health_and_armour.md) (what a hit does to the target) · [jamming and EMP](jamming_and_emp.md) (rockets
seized by the Hacker Frigate) · [enemy rounds](../../../assault/scenes/projectiles/enemy_bullet/ROUNDS.md) ·
[enemy rockets](../../../assault/scenes/projectiles/enemy_rockets/ROCKETS.md) ·
[bombs and the torpedo](../../../assault/scenes/projectiles/enemy_ordnance/BOMBS.md) ·
[energy beams](../../../assault/scenes/projectiles/enemy_beams/BEAMS.md) ·
[mines](../../../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md)

**On this page:** [Who can hit whom](#who-can-hit-whom) · [Friendly fire](#friendly-fire) ·
[What can be shot down](#what-can-be-shot-down) · [The Mining Laser](#the-mining-laser) ·
[Piercing](#piercing) · [What stays when its owner dies](#what-stays-when-its-owner-dies) ·
[Where a shot ends](#where-a-shot-ends) · [Interactions](#interactions) · [Stats](#stats) ·
[Implementation](#implementation)

## Design

### Rules of play

#### Who can hit whom

Each kind of shot has a fixed list of what it hurts. "Parts" are the guns, engines and cores of a large enemy (see
[destructible parts](destructible_parts.md)). "Passes" means the shot flies on and nothing happens.

| Shot | You | Allies | Enemy ships and parts | Enemy rockets, bombs, mines | Asteroids | Wrecks |
|---|---|---|---|---|---|---|
| Your bullet, and an ally's | no | no | yes | yes, it is shot down | a small one yes; a big one only uses the bullet up | yes |
| Your rocket | no | no | yes | yes, it is shot down | yes, also a big one | yes |
| The Mining Laser | no | no | only if it is not stopped first, see [below](#the-mining-laser) | no | no, it stops there | no, it stops there |
| Plasma Nova (a ship module) | no | no | every one, wherever it is | no | no | no |
| Enemy round | yes | yes | no, passes | no | passes | stopped, no damage |
| Enemy rocket, on touching something | bursts on you and on allies, no damage by the touch | the same | yes | bombs and mines yes, rockets no | yes | yes |
| Blast of a rocket, a bomb, an enemy-laid mine or a Swarm | yes | yes | no | no | no | no |
| Mine placed in a minefield, exploding wreck, a hull's stress burst | yes | no | yes | no | no | no |
| Enemy beam, lance or ring | yes | yes | yes, except the ships that fired it | no | yes | stopped by it as cover |
| Rock, drifting wreck or debris touching a ship | yes | yes | yes | no | no | no |
| Level laser column | kills, one shield charge saves you | kills | no | no | no | no |

- The table says what *reaches* a target. What the target does with it (armour, shields, plates) is told on
  [Health, armour and shields](health_and_armour.md).
- Only the burst of a rocket, a bomb or an enemy-laid mine hurts you. The touch of a rocket itself never does.
- An enemy round passes every enemy and every asteroid. It stops at a wreck without hurting it: a wreck is cover from
  both sides. See [wrecks and cover](wrecks_and_cover.md).

#### Friendly fire

Enemy rockets and beams are the shots that hurt other enemies, and the player can use that.

- **Rockets hurt any enemy hull, shield or part they touch.** They steer round wrecks and asteroids, never round a ship.
  An enemy between you and the launcher takes the salvo for you. Keep one of a Carrier's drones between a Missile Corvette
  and yourself and the drone takes the rockets. It is a matter of position, not of luck. The launcher's own document
  has the distances and the damage: [Missile Corvette](../../../assault/scenes/enemies/missile_corvette/ENEMY.md). One
  encounter of the hub brings a Carrier and a Missile Corvette together (see [encounters](encounters.md)).
- A rocket is armed only once it is clear of its launcher. The Heavy Gunship's and the Carrier's own rockets pass those two
  ships altogether, and anything under them. Any other ship can be hurt by its own rocket after it has left.
- **Beams and rings spare the ships that fired them** and everything in their group. The escorts of a boss are in the boss's
  group. They hurt every other enemy on their line. See [energy beams](../../../assault/scenes/projectiles/enemy_beams/BEAMS.md).
- Mines you meet in a minefield and the burst of a wreck hurt enemies too, and never your allies.

#### What can be shot down

| Thing | What shoots it down | Result |
|---|---|---|
| Enemy round | nothing: it has no hurtbox | cannot be shot down |
| Enemy rocket, submunition | one bullet or one rocket of yours | it pops with no blast, and your shot is used up too |
| Cluster rocket, before it splits | one shot | it pops and leaves no submunitions |
| Gravity bomb, pursuit bomb, ordinary mine | one shot | defused: a pop, no blast |
| Chain mine | one shot | it **explodes** and sets off the mines near it |
| Energy torpedo | enough damage to take its health | defused |
| Your own homing rocket, after a Hacker Frigate seized it | one bullet, not a rocket | it pops |

- A rocket ignores the touch of another enemy rocket and of ordinary contact damage: only your shots take it down.
- Your Mining Laser and the Plasma Nova reach none of these. They pick their targets from enemy ships, parts and asteroids.
- Blasts never shoot anything down.

#### The Mining Laser

The Mining Laser is one ray from the ship. What it does is decided by the **first solid body** in its line, not by which
enemy it points at. What stops at that body is not burned. What lies close to the line before it is.

| The first solid body in the line | The beam | Who is burned |
|---|---|---|
| An ordinary ship (Fighter, Gatling Interceptor, Sniper, Bomber, drones, Missile Corvette and the other plain ships), an asteroid, a wreck, a Ram Corvette that still has plates | stops there | not that body. Only a target in front of it, such as an open part of a large hull |
| A fixed structure (turret, shield generator, power source, laser post, jamming tower, turret group, laser fence), the Heavy Gunship, a Ram Corvette without plates | runs its full length, whatever comes after | every target close to the line, ordinary ships behind it too |

The hull of the Carrier, the Space Fortress or the Dreadnought is **not solid**: it does not count. Open parts of such a
hull on the line are burned and the beam goes on. The next solid body decides, as in the table. An ordinary ship
behind such a hull is that body, so it stops the beam and is not hurt.

What this means for a fight, as measured in one second of fire:

- A Fighter alone in the line is not hurt, because it is the body that stops the beam.
- A Fighter behind a Defense Turret is burned, and how much depends on how the two lie.
- A Fighter behind a Space Fortress, a Carrier or a Dreadnought is not hurt.
- A Fighter with a turret behind it: neither is hurt.

A target burned for a while heats up and takes more damage the longer the beam stays on it, and cools once the beam leaves.

#### Piercing

A bullet of yours stops at the first hit that does damage. Three things change that:

- **A deflected hit does not count.** When armour refuses the shot, the bullet flies on at full damage and keeps all its
  piercing. That lets a shot cross an armoured hull to the part behind it. A hit that an enemy shield absorbs does use
  the bullet up. See [Health, armour and shields](health_and_armour.md#enemy-shields).
- **The pierce module** lets a bullet go through a few damaging hits. Each further target takes less damage than the one
  before.
- **The Sniper Shot** goes through every enemy at full damage. It stops at an asteroid and does no damage there, and
  at a wreck, where it does its full damage.

#### What stays when its owner dies

When a ship dies, some of what it fired stays and some goes with it.

| Stays and finishes its flight | Goes with the ship |
|---|---|
| The Bomber's bombs and mines, the Mine Layer's mines, the Missile Corvette's rockets, the rockets of rocket batteries and of the Dreadnought's missile fan, and torpedoes | Every enemy round |
| Blasts already started, the gravity field of a bomb, a reactor's field, exhaust puffs already laid, wrecks | Beams, rings, turret rounds, Hacker Frigate darts (a rocket it was turning back fizzles out) |
| Submunitions of a cluster rocket | A boss's escorts: they are killed with it |

A shot that stays needs its own end of life: it expires by time and distance, or it blasts. The rules for each are on its
own page.

#### Where a shot ends

- **Your bullets and warheads** end at the edge of the screen. Your homing rocket ends after a time and a distance.
- **Enemy rounds, rockets and bombs** end after a time and a distance of their own. In an Assault mission they also end a
  little outside the corridor the fight is played in. In the hub there is no corridor: only time and distance count.
- A rocket that runs out of time **fizzles**: a pop and no blast.
- A shot fired at an enemy that has strayed above the visible top of the Assault corridor ends there. That band is off
  the screen and cannot be aimed at, so it is accepted.

### Interactions

| With | What happens | Where it is defined |
|---|---|---|
| Armour, plates, shields | They decide what a shot that reaches a target does | [Health, armour and shields](health_and_armour.md) |
| Wrecks | Stop enemy rounds, take hits from both sides | [wrecks and cover](wrecks_and_cover.md) |
| Hacker Frigate | Seizes your homing rockets and turns them back | [jamming and EMP](jamming_and_emp.md) |
| Ship difficulty | A harder ship tunes how well its rockets steer | [difficulty.md](difficulty.md) |
| Mines | Each variant has its own warning and blast | [MINES.md](../../../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md) |

## Stats

| Property | Value | Setting |
|---|---|---|
| Player bullet and warhead end | the edge of the screen | `VisibleOnScreenNotifier2D` of `bullet.tscn` |
| Homing rocket ends | 6 s, 2400 px, the Assault world rectangle | `ProjectileLifetime` of `homing_missile.tscn` |
| Enemy round, rocket, bomb: Assault world rectangle | x −164 to 1444, y −444 to 1164 (64 px outside the corridor) | `EnemyWorld.projectile_world_rect()` |
| Enemy round, rocket, bomb: time and distance | per scene: see [ROUNDS.md](../../../assault/scenes/projectiles/enemy_bullet/ROUNDS.md), [ROCKETS.md](../../../assault/scenes/projectiles/enemy_rockets/ROCKETS.md), [BOMBS.md](../../../assault/scenes/projectiles/enemy_ordnance/BOMBS.md) | `ProjectileLifetime` `max_time`, `max_distance` |
| Pierce: damage left for each further target | 55 % of the one before | `Bullet.PIERCE_DAMAGE_FACTOR` |
| Pierce: hits one bullet survives | at most 3 | `Bullet.MAX_PIERCE` |
| Mining Laser length | 1200 px | `_RAY_LENGTH` in `beam_behavior.gd` |
| Mining Laser: how close to the line a target must be | 12 px from its centre | `beam_behavior.gd` `tick()` |
| Mining Laser: damage ramp on one target | 1× rising to 3× while the beam stays on it | `_HEAT_RATE`, `_COOL_RATE`, `_MAX_DPS_MULT` |

The damage of a round, a rocket or a bomb is in [ROUNDS.md](../../../assault/scenes/projectiles/enemy_bullet/ROUNDS.md),
[ROCKETS.md](../../../assault/scenes/projectiles/enemy_rockets/ROCKETS.md) and [BOMBS.md](../../../assault/scenes/projectiles/enemy_ordnance/BOMBS.md).

## Implementation

### Owner scripts

- **Layers.** Who can hit whom is the result of the physics layers and masks in
  [global_combat.md](../../architecture/modules/global_combat.md) → *CollisionLayers*: an enemy round is on layer 256 with mask
  1152, your bullet on 64, your rocket and an enemy rocket's touch on 32, a shoot-down hurtbox on 512 with mask 96.
- `bullet.gd` (`Bullet`): your bullet, its pierce, its deflection check and its `free_when_offscreen()`.
- `enemy_bullet.gd` (`EnemyBullet`): the base enemy round. A hit on a hazard-contact area ends it only when the owner
  answers `stops_enemy_rounds()` (a wreck does, an asteroid does not).
- `enemy_rocket.gd`, `enemy_ordnance.gd`, `enemy_mine.gd`: the shoot-down and blast rules of rockets, bombs and mines.
- `beam_behavior.gd` (`BeamBehavior`): the Mining Laser. One ray against layer 1 and the asteroids' layer decides the stop;
  a body that answers `is_laser_blocking()` with false does not stop it.
- `projectile_lifetime.gd` (`ProjectileLifetime`): time, distance and world-rectangle end of an enemy shot.
- `bullet_pool.gd` (`BulletPool`) and its `persist_after_owner_death`: what stays when an owner dies.
  [BULLET_POOL.md](../../BULLET_POOL.md).

Code description: [assault.md](../../architecture/modules/assault.md) → *Projectiles & bullet pool*.

### Traps

- **A projectile that stays after its owner needs its own lifetime.** With `persist_after_owner_death` on, the only things
  that end it are its `ProjectileLifetime` and its own blast.
- **`free_when_offscreen()` is opt-in.** Allies pool the same bullet scene, so a bullet that frees itself would be freed inside the
  pool.
- **Spare a host on the `HitBox`** (`exempt_host`), not in the projectile's handler.
- **A slower round needs its lifetime derived again** and a row in the round lifetime sweep of
  `tests/integration/test_enemy_bullet_lifetime.gd`.
- **A new enemy with a layer-1 body and no `is_laser_blocking()` that answers false** stops the Mining Laser, and takes
  nothing when it is hit first.

### Tests

- `tests/integration/test_player_bullet_lifetime.gd`: your bullet's end, and that a pooled bullet survives leaving the screen.
- `tests/integration/test_enemy_bullet_lifetime.gd`: the round lifetime sweep and every persisting shot's row.
- `tests/integration/test_enemy_rockets.gd`, `test_enemy_ordnance.gd`: shoot-down, friendly fire and blasts.
- `tests/integration/test_escort_bait.gd`: the rockets-into-an-escort tactic, in both modes.
- `tests/integration/test_homing_missile_lifetime.gd`: the homing rocket's end.
