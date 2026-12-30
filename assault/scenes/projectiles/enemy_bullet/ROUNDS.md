# Enemy rounds — the bullets of enemy ships and guns

**Status:** Implemented

Rounds are the plain bullets that enemy ships, turrets and cannons fire at you, from quick bolts to slow heavy shells. They
hurt you and your allies, pass every other enemy and cannot be shot down.

**Concepts:** [projectiles](../../../../docs/game/systems/projectiles.md) (who a round can hit, what stops it, what happens
to rounds when the shooter dies) · [health and armour](../../../../docs/game/systems/health_and_armour.md) ·
[BULLET_POOL.md](../../../../docs/BULLET_POOL.md)

## Design

Every round is a plain bullet scene with its own speed, damage, look and lifetime. There is no per-round code and no retuning per shooter: what a round does is what its scene says.

| Round | Look | Fired by |
|---|---|---|
| Pulse | red-pink bolt, thin | Fighter (aimed burst), Razor Drone, turret mounts |
| Scatter | short pink pellet with a tiny hitbox | Fighter (forward burst), the turret's spread cannon mount |
| Gatling Stream | thin red streak | Gatling Interceptor |
| Rail | white-hot core with a glow, and a fading trail behind it | Sniper (its shot and its route cue) |
| Heavy Shell | big pale-pink slug with a dark rim | heavy cannon mounts: the Heavy Gunship's nose cannon, the Carrier's bow cannon, the Space Fortress's heavy artillery and the Dreadnought's two broadsides |
| Ring | stubby red-pink bead | the Space Fortress's core ring |

- The Bomber and the Ram Corvette fire no rounds.
- No enemy fires the orange bolt of the base scene. Only the racers of the race mode do.
- A shooter may fire a round faster or harder than its scene says: the Razor Drone fires Pulse at a higher speed and
  damage, the Space Fortress fires Ring at a lower speed. Such a number is in the shooter's document
  ([Razor Drone](../../enemies/razor_drone/ENEMY.md), [Space Fortress](../../enemies/space_fortress/ENEMY.md)).
- A pooled round that is used again comes back with its **scene's own** speed and damage, never with the numbers of
  the round that used the slot before.
- A round's life ends when it hits you, an ally or a wreck, or when its time, its distance or the corridor ends it.
  What it does to targets is told on [projectiles](../../../../docs/game/systems/projectiles.md).

### The Rail trail

Each Sniper shot that its AI fires also leaves a trail behind the round. The trail follows the round until the round is
over or its owner dies, then fades on its own and removes itself. A round recycled by its pool does not remove the trail:
the trail owns itself.

## Stats

| Round | Speed (px/s) | Damage | Lifetime (s / px) | Width | Setting |
|---|---|---|---|---|---|
| Pulse | 300 | 8 | 8 / 1400 | 3 px | `pulse_round.tscn` → `speed`, `HitBox.damage`, `ProjectileLifetime`, `Visual.width` |
| Scatter | 420 | 6 | 2 / 450 | 4 px, hitbox radius 2 | `scatter_round.tscn` → the same, `CollisionShape2D` radius |
| Gatling Stream | 240 | 4 | 8 / 1400 | 2 px | `gatling_stream_round.tscn` → the same |
| Rail | 2200 | 28 | 4 / 2400 | 3 px core | `rail_round.tscn` → the same |
| Heavy Shell | 160 | 20 | 12 / 1800 | 12 px | `heavy_shell.tscn` → the same |
| Ring | 250 | 10 | 18 / 2400 | 4 px | the base `enemy_bullet.tscn` values (`speed` default, `HitBox.damage`, `ProjectileLifetime`), `ring_round.tscn` → `Visual.width` |

`speed` is an export of `EnemyBullet`, set by each round's scene; the lifetime is `max_time` and `max_distance` of the
round's `ProjectileLifetime`, authored in the scene. All rounds also end at the edge of the Assault corridor (see
[projectiles](../../../../docs/game/systems/projectiles.md#stats)). The values a shooter changes are in its own document.

## Implementation

### Owner scripts

- `enemy_bullet.gd` (`EnemyBullet`): the base round, an `Area2D` that moves itself and emits `expired` when it hits.
  `reset()` restores the speed and damage the scene was authored with (captured in `_ready()`).
- `rounds/enemy_rounds.gd` (`EnemyRounds`): the six scene constants (`PULSE`, `SCATTER`, `GATLING_STREAM`, `RAIL`,
  `HEAVY_SHELL`, `RING`), `pool_size_for(max_burst, round_lifetime, min_burst_period)` and `lifetime_of(scene, speed)`.
  Each round scene in `rounds/` is an inherited scene of `enemy_bullet.tscn` with no script of its own and its own
  `ProjectileLifetime` child.
- `rounds/rail_trail.gd` (`RailTrail`): a code-built `Line2D` in the round's container. It connects to the round's
  `expired` once, because the pool recycles a round instead of freeing it.

### How a shooter uses one

- A shooter picks a round by pointing its `BulletPool.bullet_scene` at one of the constants: **one pool per round per
  shooter, a direct child of the enemy root.** Size it with `EnemyRounds.pool_size_for()`; a single self-timed shot is a
  burst of 1 at its own interval. The shooter's pattern may override `speed` and `damage` on the bullet it takes.
- The Sniper's rail round is pooled in its `RailPool` and joins the round lifetime sweep through
  `SniperConfig.rail_speed`: the AI shot and the route's `rail_shot` fire at that one speed.
- Pool behaviour: [BULLET_POOL.md](../../../../docs/BULLET_POOL.md). Code description:
  [assault.md](../../../../docs/architecture/modules/assault.md) → *Projectiles & bullet pool*.

### Traps

- **A round needs its lifetime to fit its slowest shooter.** `max_distance` divided by the slowest speed any shooter fires
  the round at must be at most `max_time`. The sweep in `test_enemy_bullet_lifetime.gd` reads those speeds from the shooters'
  config fields (`FighterConfig`, `GatlingInterceptorConfig`: `aimed_speed`, `forward_speed`, `round_speed`; a route burst
  fires at the same speeds), never from a typed number, so a retuned shooter cannot outrun its round's life. A synthetic round at
  100 px/s with the shared 18 s / 2400 px caps proves the sweep can fail.
- **A slower round needs its lifetime derived again** and a row in the sweep.

### Tests

- The race mode's racers fire the base scene's orange bolt through `RacerWeapon`; `test_enemy_rounds.gd` also guards that
  no enemy uses it.
- `tests/integration/test_enemy_rounds.gd`: what a round is (an `EnemyBullet` with a `ProjectileLifetime`), `reset()`
  restoring the scene's own speed and damage, the Scatter round expiring at 450 px, and `pool_size_for()`. A fixture shooter
  exercises the Heavy Shell.
- `tests/integration/test_enemy_bullet_lifetime.gd`: the round lifetime sweep, and the rows of rockets, bombs and darts.
