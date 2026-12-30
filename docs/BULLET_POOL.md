# Bullet pool

`BulletPool` (`global/components/bullet_pool.gd`) keeps a fixed set of projectiles ready for one shooter and hands them out
and takes them back. Enemy rounds, rockets, bombs and mines, the Hacker's darts and the race's bolts are pooled; the
player's own bullets are not (an ally fighter's are).

**The pool is smart, bullets are dumb.** A projectile knows nothing about pooling. It has a signal `expired` and, if it
wants a clean state on reuse, a `reset()` method. The pool listens to the signal and does everything else. That is why the
same bullet scene works unpooled (a player bullet connects `expired` to its own `queue_free`), in a test and in a pool.

Who can hit whom, what can be shot down and what stays when its owner dies are rules of play:
[projectiles](game/systems/projectiles.md). The values of the rounds are in
[ROUNDS.md](../assault/scenes/projectiles/enemy_bullet/ROUNDS.md), those of the rockets in
[ROCKETS.md](../assault/scenes/projectiles/enemy_rockets/ROCKETS.md).

## How a pool works

```
Level
├── EnemyContainer          ← live rounds are children of this node
│   ├── Ship
│   │   └── BulletPool      ← idle rounds: disabled, invisible, children of the pool
│   ├── Round (live)
│   └── Round (live)
```

- **Setting up.** `_ready()` finds the container (below) and instances `pool_size` copies of `bullet_scene`. Each is
  disabled, hidden, added under the pool and listed as idle. The pool connects one bound method to each round's
  `expired`.
- **Taking a round.** `acquire(spawn_pos)` pops the last idle round, moves it under the container, places it at
  `spawn_pos`, calls its `reset()` if it has one, enables and shows it, and lists it as active. The shooter then aims it.
  Rounds come back last in, first out.
- **Reset.** `EnemyBullet.reset()` restores direction down, rotation 0, and the speed and damage **the scene was authored
  with** (read in `_ready()`), so a round that a pattern retuned comes back as itself. It also re-arms its
  `ProjectileLifetime`. Rockets and ordnance restore their authored exports the same way.
- **What ends a round.** A hit, or its `ProjectileLifetime` (time, distance, world rectangle: see
  [global_combat.md](architecture/modules/global_combat.md) → *ProjectileLifetime*). Both only emit `expired`; neither
  frees anything.
- **Returning a round.** `expired` marks the round as pending and queues the recycle for later in the frame, because it
  usually comes from a physics callback, where Godot forbids changing a collision object. The recycle hides and disables the
  round and moves it back under the pool. A round that `expired` twice in one frame (a hit and its lifetime), or one that
  the pool no longer owns, is ignored: the recycle checks that the round is in the active list. If the pool itself is being
  freed, the round is freed instead.
- **A rocket's `expired` comes two physics ticks after its end.** It is hidden and its shapes are off in between,
  because a recycled `Area2D` that re-enters the tree re-emits `area_entered` for what it overlaps until the physics
  server has delivered the exit. A launcher that counts `expired` must allow for that.

## The container

Live rounds travel in a container, not under their ship, so they do not move with it. `resolved_container()` picks, first
match wins:

1. the `container` export, when it is set;
2. the nearest ancestor in group `BulletPool.CONTAINER_GROUP` (`projectile_container`): the level's `enemy_container` (set
   by `WaveManager`), the hub's `EnemyContainer`, and a boss's escort container (the nearest wins, so an escort's pool uses
   its boss's escort node);
3. the grandparent (pool → ship → container), logged under `--verbose`.

The race has no group ancestor, so its pool (`racer_weapon.gd`) uses the grandparent. **A pool is a direct child of the
ship's root**, never of an `AttackController`: with a group ancestor the container is found at any depth, but where there is
none (a bare test harness) the grandparent of a deeper pool would be the ship itself. A ship is added to the container
before its `_ready()` builds the pool, so the container is known when the pool starts. Gate:
`tests/integration/test_bullet_pool_container.gd`.

## Using a pool from a ship

A scene authors a `BulletPool` node with `bullet_scene` and `pool_size` set, or code builds one and adds it as a child. Then:

```gdscript
var round := pool.acquire(muzzle.global_position) as EnemyBullet
if round == null:
	return           # pool empty: the shot is dropped
round.set_direction(dir)
```

- **One pool per round per shooter.** The Fighter has two: Pulse for its aimed burst, Scatter for its forward burst.
- **Sizing.** `EnemyRounds.pool_size_for(max_burst, round_lifetime, min_burst_period)` = `max_burst × ceil(round_lifetime /
  min_burst_period)`, taking the larger of the AI burst and the route burst (a self-timed shot is a burst of 1 at its own
  interval). The Fighter's `AimedPool` is 20 (a burst of 5 × ceil(4.67 s / 1.2 s)), its `ForwardPool` 8, the Gatling's `StreamPool` 36. Rockets and ordnance use
  `EnemyRocketScenes.pool_size_for()` and `EnemyOrdnanceScenes.pool_size_for()`; a test gates each authored size against its
  formula. Do not size a pool by feel: a shorter burst period under a harder difficulty grows the pools.
- **Pools as root children.** The Fighter's `AimedPool` and `ForwardPool`, the Gatling's `StreamPool`, the Sniper's
  `RailPool`, the Bomber's three pools, the Corvette's four and the Mine Layer's four are all direct children of the enemy
  root. `test_fighter.gd` asserts it for the Fighter.

## When a pool runs dry

`acquire()` returns `null`. It also warns "Pool exhausted", but only the first time that pool runs dry (and every time under
`--verbose`): a refused shooter asks again every tick, and the repeats once overflowed the gate's output. The shot is
silently lost, so the pool is too small.

## Cancelling and outliving the owner

A pool leaving the tree decides what happens to its live rounds in `_exit_tree()`:

- **Default: they are removed with the pool.** `cancel_active()` frees every live round and empties the active list, so no
  enemy round outlives its shooter, an `ENEMIES_CLEARED` deadline needs no flight time, and a leaving ship's rounds vanish
  mid-screen.
- **`persist_after_owner_death = true`: they stay.** For each live round the pool disconnects its recycle method and
  connects a one-shot `expired → queue_free`, then drops it from the active list, so the round has exactly one owner at
  every moment: itself. A round whose `expired` has already fired this frame is freed on the spot, because nothing would
  emit it again. `cancel_active()` ignores the flag. Who uses the flag: the Bomber, the Mine Layer and the Missile Corvette,
  the rocket batteries of turrets, the Dreadnought's missile fan and its torpedoes ([projectiles](game/systems/projectiles.md)
  → *What stays when its owner dies*).

Traps:

- **A persisting projectile needs its own lifetime cap.** It keeps ticking in the container, measured from its origin, not
  from its owner (which is gone). A persisting pool of an uncapped projectile would leak it. Every bomb, mine and rocket
  carries a cap of its own, by time, distance or both.
- **Persisting ordnance holds an `ENEMIES_CLEARED` section open**, because it sits in the container whose child count the
  section polls. A Bomber or a Missile Corvette must never spawn in such a section. It never enters `enemies` or
  `ScoreTracker`.
- **Cluster submunitions are not pooled.** The cluster rocket instances them into its own parent, connects each
  `expired → queue_free`, and each frees itself.
- **`cancel_active()` shrinks the pool for good.** Only the recycle puts a round back into the idle list, so capacity is not
  recovered, and `acquire()` works only while the idle list is not empty. That is right for a dying ship and wrong as a
  general "clear the screen" call.
- **A lingering boss must silence its weapons itself.** The Space Fortress stays `death_duration` (2.4 s) after its core
  dies, so `_exit_tree()` does not run at its death. `FortressBrain.silence()` calls `cancel_active()` on the core-ring pool
  when the death starts; without it the wreck keeps a ring of live bullets in the air, which kills the player after the boss
  is dead and holds `ENEMIES_CLEARED` open.

## Tests

- `tests/unit/test_bullet_pool.gd`: taking, returning, the double `expired`, `cancel_active()` and its shrinking,
  `persist_after_owner_death`.
- `tests/integration/test_bullet_pool_container.gd`: the export, the group and the grandparent, in that order.
- `tests/integration/test_enemy_bullet_lifetime.gd`: each round's lifetime fits the slowest speed any shooter fires it at;
  speeds come from config fields, never typed in the test.
- `tests/integration/test_enemy_ordnance.gd`, `test_bomber.gd`, `test_enemy_rockets.gd`, `test_missile_corvette.gd`:
  persisting pools, with the fixture `tests/helpers/rocket_launcher_fixture.gd`.
- `tests/integration/test_player_bullet_lifetime.gd`: the player's bullets stay pool-agnostic.
