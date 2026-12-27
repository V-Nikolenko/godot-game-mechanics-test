# Big Asteroid — The splitting boulder

**Role / threat:** A large, durable obstacle that drifts down the play-field on a two-point `RouteFollower` route (`b.straight_route()`). Its `one_shot_speed_threshold` of 150 px/s is meant to make a fast one fatal (9999 damage), but **on a route it never triggers** (see *On contact*): flying into it costs 40. Even destroyed, it is dangerous — on death it shatters into 2–4 small asteroid shards that inherit its travel direction, turning one slow threat into a spreading cone of faster ones. It awards 15 points when killed.

---

## Stats

| Property | Value |
|---|---|
| HP | 100 (inherited `health_amount` default) |
| Contact damage | 40; the 9999 one-shot at speed ≥ 150 px/s does not trigger on a route |
| Score value | 15 |
| Body / hurt / contact radius | 28.0 px (CircleShape2D each) |
| Movement | Route-driven by a `RouteFollower` (no self-propulsion in script) |
| On death | Splits into 2–4 `SmallAsteroid` shards |
| Sprite | `big_asteroid_tileset.png` (3×2 grid of 64×64 tiles, one picked at random) |
| Scene | `big_asteroid.tscn` |

---

## Behaviour

**Spawning & movement.** `BigAsteroid` extends the shared `asteroid_base.gd`. On `_ready()` it joins the `asteroids` group, attaches an `ExplosionEffect`, picks a random tile region from `big_asteroid_tileset.png`, and seeds its health. The node carries a `RouteFollower` that drives its `global_position` directly; the script never touches `velocity`, so to know its real speed it samples `(global_position - _prev_pos) / delta` (from the follower's `route_tick()` on the physics clock when route-driven, else from `_process`) and caches it as `_last_velocity`.

**On contact.** The `ContactHitBox` (layer 1024, `DamageType.CONTACT`) carries the contact damage. The base class re-evaluates damage every `_physics_process`: `current_contact_damage()` returns 9999 when `velocity.length()` reaches `one_shot_speed_threshold` (150.0), else 40. A `RouteFollower` switches the asteroid's own physics process off and moves it by position, never writing `velocity`, so a route asteroid (every one in level 1) always deals 40.

**How it is destroyed.** Its `HurtBox` (layer 512, mask 32, accepts damage type 1 only) feeds incoming hits into `Health`. When health drops to 0 the base class plays the explosion, sets `was_killed = true`, emits `died(global_position)`, then calls the overridden `_on_destroyed()` before `queue_free()`. `_on_destroyed()` spawns `randi_range(split_min, split_max)` (2–4; from its own `RandomNumberGenerator` when `rng_seed` is non-zero, which `WaveManager` stamps from the level seed, so a replay splits the same way; 0 keeps the global calls) `SmallAsteroid` shards at its position. Each shard's `drift_velocity` is the parent's inherited direction (or `Vector2.DOWN` if it never measurably moved) rotated by a random angle within ±`split_cone_spread` (≈±20°), scaled by `split_speed_factor` (0.5) — with a floor of `split_fallback_speed × split_speed_factor`. Shards are `call_deferred("add_child")`-ed onto the parent and announced to `ScoreTracker` via `EventBus.enemy_spawned_orphan` so killing them still awards points.

---

## Files

```
big_asteroid/
├── HAZARD.md             ← this file
├── big_asteroid.gd       ← BigAsteroid: split-on-death logic, velocity sampling
└── big_asteroid.tscn     ← scene: CharacterBody2D + Health/HurtBox/ContactHitBox + a RouteFollower added by the spawner
```

Inherits shared behaviour from `../asteroid_base.gd` (random sprite, contact damage, death handling).
