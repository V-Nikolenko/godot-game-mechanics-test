# Bombs — gravity bomb, pursuit bomb and energy torpedo

**Status:** Implemented

The gravity bomb, the pursuit bomb and the energy torpedo are slow explosives that your own shots can take out before they go off. Shoot them down, or fly out of the circle they watch.

**Concepts:** [projectiles](../../../../docs/game/systems/projectiles.md) (shot down, what outlives the launcher, where a shot ends) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [hazards](../../../../docs/game/systems/hazards.md) · [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [scoring](../../../../docs/game/systems/scoring.md#points-for-kills) · [mines](mines/MINES.md) · [Bomber](../../enemies/bomber/ENEMY.md) · [Dreadnought](../../enemies/dreadnought/ENEMY.md)

**On this page:** [Design](#design) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Rules of play

The three kinds are one script with different settings. The mines are the same script too, but they have their own page: [MINES.md](mines/MINES.md).

- **Not a ship.** A bomb is a small round object, not an enemy. It is never counted as an enemy and never scores ([scoring](../../../../docs/game/systems/scoring.md#points-for-kills)).
- **Set off by being near.** Once it has armed, a bomb sets itself off when your ship is inside its watch circle, even if you were already inside when it armed. An enemy standing in the circle does nothing.
- **A bomb that goes off blasts.** The blast is a short burst of fixed size that hurts you once. It leaves no damage behind except the gravity bomb's slow field.
- **Shooting it down.** One bullet or one rocket of yours defuses a gravity bomb or a pursuit bomb: a pop and no blast. The torpedo has health and takes several shots. The pop and the shot-down rules are on [projectiles](../../../../docs/game/systems/projectiles.md#what-can-be-shot-down).
- **The warning is not shared.** The gravity bomb and the torpedo blink for a while after you set them off; the circle on the ground shows the blast. The pursuit bomb blasts at once and gives no such warning. All three show a slow red blink as soon as they are armed. The colours and the circle are on [attack warnings](../../../../docs/game/systems/attack_warnings.md#other-signs).
- **They outlive their launcher.** A bomb or torpedo that has been launched finishes its flight when the ship that fired it dies ([projectiles](../../../../docs/game/systems/projectiles.md#what-stays-when-its-owner-dies)).
- **Pulls bend them.** All three bend in a gravity well or an anomaly without changing speed; a gravity bomb's distance count follows the bent path ([hazards](../../../../docs/game/systems/hazards.md#who-feels-a-hazard)).
- **Nothing blocks them.** They fly through wrecks and asteroids ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md#what-each-kind-of-cover-blocks)).
- **Running out.** A bomb that outlasts its time or its distance, or leaves the Assault world rectangle, expires with no blast.
- **Difficulty.** The bombs have no difficulty of their own: their timings and guidance are the same at every level. What a difficulty changes is how often the launcher fires them ([difficulty](../../../../docs/game/systems/difficulty.md)).

### Gravity bomb

A dark bomb that flies in a straight line at the speed it was dropped. It does not look for you: it goes off when you come near, or by itself once it has travelled a little past the point it was aimed at. When it goes off it leaves a slowing field where it burst; a bomb you shoot down leaves none ([Gravity Field](../../hazards/gravity_field/HAZARD.md)). It has a long warning blink after being set off, so there is time to leave the circle.

### Pursuit bomb

A small bomb with an orange line that shows its heading. It starts slowly and turns toward where you are going for a short time, then freezes its heading and speeds up. It is armed from the moment it leaves and blasts the moment you are inside its circle. A player who turns hard after it has frozen its heading escapes it. Inside a lit jamming field it stops steering, keeps its heading and steers again when it leaves ([jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md#guided-rockets-in-a-jamming-field)).

### Energy torpedo

A large, slow torpedo with a sprite of its own. It steers for a long time at a gentle rate, then flies straight and speeds up. It arms late, has a short warning blink, and the largest blast of the three. It is the only one with real health: it takes three Standard shots of yours to defuse. It steers by the same rule as the pursuit bomb, so a lit jamming field makes it hold its heading. How the tube that fires it gives its warning and when it fires is on the [Dreadnought](../../enemies/dreadnought/ENEMY.md) page.

### Who fires them

| Launcher | Kinds | Link |
|---|---|---|
| Bomber | gravity bomb and pursuit bomb (it also lays mines, see [MINES.md](mines/MINES.md)) | [Bomber](../../enemies/bomber/ENEMY.md) |
| Dreadnought, through its torpedo tube | energy torpedo | [Dreadnought](../../enemies/dreadnought/ENEMY.md) |

No other ship drops or fires a gravity bomb, a pursuit bomb or the torpedo.

## Stats

Times in s, distances and radii in px, speeds in px/s. The Bomber overwrites some of these values at the drop with fields of its own config; they are named "set by the Bomber" and listed in the [Bomber's Stats](../../enemies/bomber/ENEMY.md#stats). The torpedo's launch speed is set by the tube ([Dreadnought](../../enemies/dreadnought/ENEMY.md)).

### Gravity bomb (`gravity_bomb.tscn`)

| Property | Value | Setting |
|---|---|---|
| Health | 1 | `Health.max_health` |
| Hurt radius | 11 | `HurtBox/CollisionShape2D` radius |
| Watch radius | 80 | `trigger_radius` (set by the Bomber) |
| Arms after | 0.3 | `arm_delay` (set by the Bomber) |
| Warning after being set off | 1.0 | `warning_time` (set by the Bomber) |
| Blast radius / damage | 48 / 40 | `blast_radius`, `blast_damage` (set by the Bomber) |
| Blast frames | 3 | `blast_frames` (script default) |
| Goes off by itself past its aim point after | 120 px | `max_travel_margin` (script default) |
| Launch speed | set by the Bomber | none in the scene |
| Ends at | 16 s or 1800 px | `ProjectileLifetime` `max_time`, `max_distance` |
| Body radius | 9 | `body_radius` (script default) |

### Pursuit bomb (`pursuit_bomb.tscn`)

| Property | Value | Setting |
|---|---|---|
| Health | 1 | `Health.max_health` |
| Hurt radius | 11 | `HurtBox/CollisionShape2D` radius |
| Watch radius | 48 | `trigger_radius` (set by the Bomber) |
| Arms after | 0 | `arm_delay` |
| Warning after being set off | none: blasts at once | `warning_time` 0.0 |
| Blast radius / damage | 40 / 30 | `blast_radius`, `blast_damage` (set by the Bomber) |
| Steers for | 1.5 | `steer_window` (set by the Bomber) |
| Turn rate | 1.2 rad/s | `turn_rate` (set by the Bomber) |
| Aims ahead of your velocity by | 0.6 | `steer_lead` (script default; set by the Bomber) |
| Speed after the steering ends | up to 380, at 600 px/s² | `final_speed` (set by the Bomber), `accel` (script default) |
| Launch speed | set by the Bomber | none in the scene |
| Ends at | 10 s or 2400 px | `ProjectileLifetime` `max_time`, `max_distance` |
| Body radius | 8 | `body_radius` |

### Energy torpedo (`energy_torpedo.tscn`)

| Property | Value | Setting |
|---|---|---|
| Health | 120 | `Health.max_health` |
| Hurt radius | 16 | `HurtBox/CollisionShape2D` radius |
| Watch radius | 70 | `trigger_radius` |
| Arms after | 0.6 | `arm_delay` |
| Warning after being set off | 0.5 | `warning_time` |
| Blast radius / damage | 72 / 25 | `blast_radius`, `blast_damage` |
| Steers for | 3.0 | `steer_window` |
| Turn rate | 0.6 rad/s | `turn_rate` |
| Aims ahead of your velocity by | 1.0 | `steer_lead` |
| Speed after the steering ends | up to 320, at 200 px/s² | `final_speed`, `accel` |
| Launch speed | set by the torpedo tube | `launch_speed` of `torpedo_tube_mount.tscn` |
| Ends at | 10 s or 2400 px | `ProjectileLifetime` `max_time`, `max_distance` |
| Body radius | 14 | `body_radius` |

Shots to defuse the torpedo: its health divided by the damage of one Standard bullet (50), rounded up, so 3.

## Implementation

### Owner scripts

- `enemy_ordnance.gd` — `EnemyOrdnance` (an `Area2D`), with `enum Kind { GRAVITY_BOMB, MINE, PURSUIT_BOMB }`. One script serves the three bombs, the mine and `EnemyMine`. The scenes set `kind` and the exports; the energy torpedo is a second `PURSUIT_BOMB` scene.
- `enemy_ordnance_scenes.gd` — `EnemyOrdnanceScenes`: the scene constants `GRAVITY_BOMB`, `MINE`, `PURSUIT_BOMB` and `ENERGY_TORPEDO` (named, not in `scene_for(kind)`, which is keyed by `Kind`), `export_of()` and `pool_size_for()`. `pool_size_for()` sizes only a mine pool; it returns a flat 4 for any bomb.
- `gravity_bomb.tscn`, `pursuit_bomb.tscn`, `energy_torpedo.tscn` — the scenes. Each has a `HurtBox` (layer 512, mask 96), a `Health`, a `ProximityArea` (mask 128), a `ProjectileLifetime` and a `Pop` explosion; the torpedo adds a `Sprite` (`energy_torpedo.png`).
- `mine.tscn` and `mines/` — the mines: [MINES.md](mines/MINES.md).

### The contract with a launcher

- `signal expired` is the only end-of-life signal, emitted once per life by a blast, a defuse or the `ProjectileLifetime` backstop. A pool recycles the bomb on it; an unpooled bomb is freed by `expired`. Nothing in the script frees itself.
- `reset()` restores the authored exports and the health, and is called by `BulletPool.acquire()`. `launch(dir, speed, target_point)` starts a life. The launcher sets its overrides before `launch()`. `launch()` fixes how far a gravity bomb may travel: the distance to the target point plus `max_travel_margin`.
- The bomb moves itself on one accumulated clock of `_physics_process` deltas, with no `Timer`. The watch is a poll of `ProximityArea.get_overlapping_areas()` each tick once armed, not an `area_entered` signal, so a player already inside the radius when it arms still sets it off.
- A blast is `ContactBlast.spawn()` into the bomb's parent, so it outlives the bomb. A gravity bomb's blast also calls `_leave_gravity_field()`, which instances the field into the hazard container (nothing, when there is none). A shot is `_defuse()`: a pop, no blast, no field.
- `hazard_pull_scale()` is 1.0 for every kind except a mine, so `_bend()` turns the heading of all three in a pull (`Hazards.bend_heading()`).
- A pursuit bomb or torpedo steers with `Steering.turn_toward()` toward `TargetInfo` `predicted_position(steer_lead)`, or the point it was aimed at when there is no target. It skips the turn while `Hazards.jammer_at()` finds a lit jammer, keeping heading and speed.
- Its blast is a `ContactBlast` on layer 256 with mask 0.
- It is in no group `enemies`, so homing rockets, EMP and beams ignore it. It never scores.

### Pools

- The Bomber builds `GravityBombPool`, `MinePool` and `PursuitBombPool` as direct children of the Bomber, all with `persist_after_owner_death`, of size 4 / 10 / 4. A bomb pool is sized by `Bomber._bomb_pool_size()`: the larger of 4 and `ceil(max_time / min_run_period)` of its scene. `difficulty_pool_sizes()` builds all three sizes, and a shorter run period on Hard and Very Hard only grows them.
- The Dreadnought's torpedo tube owns one persistent `TorpedoPool`, sized `ceil(max_time / ((charge_seconds + cooldown_seconds) × pool_period_factor)) + 1`: 3 at factor 1.0, 4 at 0.45. A dry pool counts `torpedoes_refused` and fires nothing.

### Traps

- `EnemyOrdnanceScenes.pool_size_for()` does not size the bomb pools. Guard: `test_pool_size_for_bombs_is_four` in `test_enemy_ordnance.gd`.
- The ordnance speeds are not in the round speed list of `test_enemy_bullet_lifetime.gd`; that test has a row for each kind (`test_the_gravity_bomb_clears_its_lifetime_at_its_slowest_fired_speed`, `test_the_pursuit_bomb_clears_its_lifetime_through_both_of_its_speeds`, `test_the_energy_torpedo_clears_its_lifetime_through_both_of_its_speeds`). A gravity bomb dropped slower than `max_distance / max_time` (112.5 px/s) would be ended by its clock before its distance.
- A launcher must set the overrides before `launch()`: `launch()` reads `max_travel_margin` and sets the proximity radius at once.

### Tests

| File | What it covers |
|---|---|
| `tests/integration/test_enemy_ordnance.gd` | blast once, warning, trigger, defuse, backstop, `reset()`, pooled reuse, outliving the ship, scene structure, the gravity field, the torpedo's numbers, steering, jammer |
| `tests/integration/test_hazard_projectiles.gd` | gravity and pursuit bombs bend toward a well at unchanged speed; the distance cap on a curved path |
| `tests/integration/test_enemy_bullet_lifetime.gd` | each kind clears its lifetime at its launch speeds |
| `tests/integration/test_turret_mount_variants.gd` | the torpedo tube's launch, pool and refused count |
| `tests/integration/test_bomber.gd`, `test_route_actions_ordnance.gd` | the Bomber's drops and pool sizes |
| `tests/integration/test_ordnance_reactions.gd` | the Bomber's reaction to a boost (it lays mines) |

### Files

```text
enemy_ordnance/
├── BOMBS.md                  ← this file
├── enemy_ordnance.gd         EnemyOrdnance
├── enemy_ordnance_scenes.gd  EnemyOrdnanceScenes
├── gravity_bomb.tscn
├── pursuit_bomb.tscn
├── energy_torpedo.tscn
├── mine.tscn                 the proximity mine: see mines/MINES.md
└── mines/                    MINES.md and the mine scripts
```
