# Big Asteroid — the splitting boulder

**Status:** Implemented

A large, tough rock that drifts down the Assault play-field and breaks into a spreading cone of smaller shards when it
is destroyed. The player has to fly round it, or break it with rockets and then deal with the shards.

**Concepts:** [Small asteroid](../small_asteroid/HAZARD.md) ·
[Enemy beams](../../projectiles/enemy_beams/BEAMS.md) ·
[Asteroids on routes](../../../../docs/architecture/modules/assault_routes.md#asteroids-allies-and-the-bonus-drone) ·
[Scoring](../../../../docs/game/systems/scoring.md)

## Design

### Movement

It flies a straight path that the level fixes when the rock appears. It does not steer and never turns towards anyone.

### Who it affects

- The player, ally fighters and every enemy ship are hurt by flying into it (an enemy's hurtbox takes hazard contact
  unless its `DefenseProfile` switches it off, and no scene does). The armour of a heavy ship (Ram Corvette, Heavy
  Gunship, Carrier, Space Fortress, Dreadnought) decides what gets through.
- Enemies do not steer round it.

### Field or contact rule

- Flying into it costs one ordinary hit. The rock is not harmed by the collision.
- It is meant to kill outright a ship that meets it at high speed, but this never happens in the game today: every hit
  is the ordinary one, however fast the rock flies.

> **Undecided:** whether a fast rock should kill the player outright, as its settings intend.

- It is cover. Enemies that check their line of sight hold fire while it is in the way, enemy beams are cut off at it,
  and guided enemy rockets try to go round it (except on Easy). Ordinary enemy shots fly straight through it.

### How it ends

It is broken, or it flies to the end of its path and leaves the screen. A rock that leaves unbroken pays nothing and
counts as an escape for the score.

### How it is destroyed

- Rockets damage it, the player's and the enemies' alike. So do enemy beams and energy rings.
- The player's guns do not: an ordinary shot is used up on it for nothing, and the sniper shot ends on it. The mining
  laser stops at the rock without hurting it.
- When its health runs out it explodes, awards points and breaks into a few small shards. The shards carry on in the
  rock's direction, fanned out in a narrow cone, more slowly than the rock was flying. A rock that was barely moving
  still throws them at a minimum speed.
- The shards can be shot for points of their own. One slow threat becomes several smaller ones spread across a wider
  path.

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | 100 (the shared asteroid default) | `health_amount` |
| Contact damage | 40 | `contact_damage` (the scene's `ContactHitBox.damage` holds the same) |
| Speed for a one-shot kill (never reached on a route) | 150 px/s | `one_shot_speed_threshold` |
| One-shot damage | 9999 | fixed in `current_contact_damage()` |
| Score | 15 | `score_value` |
| Body, hurt box and contact box radius | 28 px | `CircleShape2D.radius` of each shape |
| Shards on death | 2 to 4 | `split_min`, `split_max` |
| Shard speed | 0.5 × the rock's last measured speed | `split_speed_factor` |
| Slowest shard speed | 35 px/s (70 px/s × the shard speed factor) | `split_fallback_speed` |
| Shard spread either side of the rock's direction | 0.35 rad (about 20°) | `split_cone_spread` |
| Hurt box layer | 512 (`enemy_hurtbox`) | `HurtBox.collision_layer` |
| Hurt box mask | 32 (`player_rockets`) | `HurtBox.collision_mask` |
| Accepted damage type | 1 (`ROCKET`) | `HurtBox.accepted_damage_types` |
| Contact box layer | 1024 (`hazard_contact`) | `ContactHitBox.collision_layer` |
| Sprite sheet | 3 columns × 2 rows of 64 × 64 px tiles | `tile_columns`, `tile_rows`, `tile_size` |

## Implementation

### Nodes

`big_asteroid.tscn` is a `CharacterBody2D` named `BigAsteroid` with a `Sprite2D`, a `CollisionShape2D`, a `Health`, a
`HurtBox` and a `ContactHitBox`. Its script, `big_asteroid.gd`, extends `AsteroidBase` (`../asteroid_base.gd`), which
it shares with the small asteroid. The spawner adds a `RouteFollower`.

### How it works

- **Ready.** The base class joins the group `asteroids`, attaches an `ExplosionEffect`, picks a random tile from
  `big_asteroid_tileset.png`, sets the health and copies the contact damage to the hit box.
- **Movement.** The `RouteFollower` writes `global_position` and switches the asteroid's own physics process off. Nothing
  writes `velocity`, so the script measures the real speed from how far it moved, on the follower's `route_tick()` when
  on a route and in `_process` otherwise, and keeps it in `_last_velocity`.
- **Contact.** The `ContactHitBox` deals `DamageType.CONTACT`. The base class re-evaluates the damage in
  `_physics_process`: `current_contact_damage()` returns the one-shot damage once `velocity.length()` reaches the
  threshold. On a route that process is off and `velocity` stays zero, so the one-shot never triggers.
- **Damage.** The `HurtBox` passes accepted hits to `Health`. A direct `received_damage.emit()` skips the mask and the
  accepted types, which is how enemy beams and rings hurt it. A player bullet detects the hurt box and expires without
  dealing damage. The mining laser's ray stops at the asteroid's body and leaves that body out of its targets.
- **Death.** The base class plays the explosion, sets `was_killed`, emits `died(global_position)`, calls
  `_on_destroyed()` and frees the node.
- **Split.** `_on_destroyed()` draws the shard count with `randi_range(split_min, split_max)`. With a non-zero
  `rng_seed`, which `WaveManager` stamps from the level seed, the count and spread come from the rock's own
  `RandomNumberGenerator`, so a replay splits the same way; without a seed it uses the global calls.
- **Shards.** Each `SmallAsteroid` starts at the rock's position. Its `drift_velocity` is the rock's last direction
  (`Vector2.DOWN` if it never measurably moved) turned by a random angle within the cone, at the shard speed. Shards are
  added to the rock's parent with `call_deferred("add_child")` and announced on `EventBus.enemy_spawned_orphan`, so
  `ScoreTracker` awards points for them. The announcement is a second deferred call, after the add, so the shard has run its `_ready()`
  and carries its scene's `score_value`; announced at once, the tracker would read the default 0 (see
  [assault_levels.md](../../../../docs/architecture/modules/assault_levels.md#spawning)).

### Lifetime

`WaveManager` spawns it from a level layout. It is freed when it is broken, or by its `RouteFollower` once its route is
done and it is out of view.

### How AI avoids it

It registers no hazard, so enemies do not steer round it. Membership of the group `asteroids` makes it a line-of-sight
blocker (`LineOfSight`) and cover for guided enemy rockets to go round (`CoverDetour`).

### Placement

The asteroid belt section of the first level (`level_1_layout.tscn`), each rock on a straight downward route of two
points, the shape `WaveBuilder.straight_route()` builds. `WaveBuilder.big_asteroid()` builds a spawn from code.

### Files

```text
big_asteroid/
├── HAZARD.md           this file
├── big_asteroid.gd     BigAsteroid: splitting on death, speed measurement
└── big_asteroid.tscn   the scene
../asteroid_base.gd     random sprite, contact damage, death handling
```

### Tests

- `tests/integration/test_rail_baselines.gd`: the route movement, and seeded splits.
- `tests/integration/test_assault_determinism.gd`: a replayed split is the same.
- `tests/integration/test_enemy_beams.gd`, `test_energy_ring.gd`: beams and rings against it, and cover.
- `tests/integration/test_level_clock.gd`: the level's lasers never hurt it.
- `tests/integration/test_fortress_incoming_damage_paths.gd`, `test_dreadnought_incoming_damage_paths.gd`: its contact
  hit against a boss.
