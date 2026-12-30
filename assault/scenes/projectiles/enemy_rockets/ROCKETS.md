# Enemy rockets — the rockets of enemy ships

**Status:** Implemented

Enemy rockets are slow, visible warheads that fly straight, chase, split apart or wait to go off. They hurt you only with their
burst, hurt any enemy they touch, and a single shot of yours takes one down.

**Concepts:** [projectiles](../../../../docs/game/systems/projectiles.md) (shoot-down, friendly fire, what outlives the launcher,
where a rocket ends) · [health and armour](../../../../docs/game/systems/health_and_armour.md) ·
[jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [BULLET_POOL.md](../../../../docs/BULLET_POOL.md) ·
the launchers, under [Who fires them](#who-fires-them)

**On this page:** [Design](#design) · [Stats](#stats) · [Implementation](#implementation)

## Design

There are five kinds. They are one script with different settings in their scenes; there is no per-kind code. A rocket is
not a ship: it is never counted as an enemy and never scores. It is drawn nose-up and leaves a trail behind it.

| Kind | What it does |
|---|---|
| Dumb | Flies straight at the point it was aimed at, fast. |
| Pursuit | Turns toward where you are going for a few seconds, then holds its heading. |
| Cluster | Turns slowly toward you. Near you, or after a short time, it splits into four fast submunitions on a fan, with no blast of its own. |
| Delayed Warhead | Slow and wide. After a short arming time it stops dead when you come near, blinks, and then goes off in a large blast. |
| Submunition | One of a Cluster's four. Flies straight and fast, frees itself, and has the smallest blast. |

### Rules of play

- **Impact and blast.** A rocket that has armed bursts on the first thing it touches. The touch hurts enemies, bombs and
  mines, plates and asteroids; it never hurts you or your allies. The blast it leaves is the only thing that does. One
  rocket is one hit against you: the blast gets through your invulnerability window only once.
- **Arming.** A rocket does not arm until it is clear of its launcher. The Heavy Gunship and the Carrier are spared by their own rockets
  for good. An armoured hull lets a rocket through. See [projectiles](../../../../docs/game/systems/projectiles.md#friendly-fire).
- **Shooting down.** One bullet or one rocket of yours destroys a rocket with no blast, and your shot is used up. Other
  enemy rockets and plain contact damage do not. A Cluster shot before it splits leaves nothing.
- **Running out.** A rocket that outlasts its time or its distance fizzles: a pop and no blast.
- **Cover.** A steering rocket goes round a wreck or asteroid that lies between it and its aim point, unless you are
  very close to that blocker. A big blocker that the rocket was launched close to is still hit. A rocket that has stopped
  steering flies straight. A Dumb rocket and a submunition never steer, so cover stops them. A rocket from an Easy
  ship does not go round cover either. See [global_enemy_ai.md](../../../../docs/architecture/modules/global_enemy_ai.md) → *Going round cover*.
- **Launchers that mix kinds** swap a Dumb rocket for a Pursuit one when cover blocks the line, because a Dumb rocket
  would die on it. A rocket battery does this only when it ever fires Pursuit, so the Dreadnought's fan stays plain; the
  Missile Corvette does it too. It is not done on Easy. Standing in a lit jamming field turns a guided draw into Dumb,
  and that rule and an ordered kind win.
- **Jamming and EMP.** A steering rocket is a seeker: a jamming field or an EMP pulse ends its guidance for that life.
  It flies straight and still bursts. See [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md).
- **Difficulty.** A launcher tunes how sharply its rockets turn and how far they lead you to its ship's level, between
  taking the rocket and launching it. See [difficulty](../../../../docs/game/systems/difficulty.md).
- **Fairness of the Warhead.** Its warning is long enough to leave: the distance between the trigger and the edge of the
  blast, divided by the warning, is at least what the slowest crosser you can fly needs.

### Warhead and Cluster in detail

- **Cluster:** it ends without a blast when it splits. The submunitions are launched with no launcher, so nothing spares
  anything. They fan about the predicted point of the player.
- **Warhead:** after its arming time it watches for your hurtbox, and anyone's hurtbox on the player's side, within its
  trigger radius. On the first hit it stops, blinks for the warning time, and bursts. Its sprite glows dimly in flight and
  blinks while it counts down. The values are under Stats.

### Who fires them

| Launcher | Kinds | What its page holds |
|---|---|---|
| [Missile Corvette](../../enemies/missile_corvette/ENEMY.md) | all four launched kinds, from four pools of its own | its salvos, aim points, warning and per-level pace |
| Rocket battery mounts: [Defense Turret](../../enemies/defense_turret/ENEMY.md), [Heavy Gunship](../../enemies/heavy_gunship/ENEMY.md), [Carrier](../../enemies/carrier/ENEMY.md), [Space Fortress](../../enemies/space_fortress/ENEMY.md) | Dumb and Pursuit | each mount's salvo, cooldown and pools |
| [Dreadnought](../../enemies/dreadnought/ENEMY.md)'s missile fan | a fan of Dumb rockets | the fan's size, spread and pools |

A launcher takes a rocket from a pool, tunes it to its own difficulty and launches it; it never changes a rocket's damage,
speeds or blast.

## Stats

Each value is the export of `enemy_rocket.gd` that the kind's scene sets. Speeds in px/s, `turn_rate` in rad/s, times in s,
distances and radii in px.

| Kind | Scene | `launch_speed` → `cruise_speed`, `accel`, `boost_seconds` | `turn_rate` for `guidance_seconds` | `impact_damage` | `blast_radius`, `blast_damage` | `max_time` / `max_distance` |
|---|---|---|---|---|---|---|
| Dumb | `dumb_rocket.tscn` | 140 → 520, 900, 0.25 | none | 16 | 36, 16 | 4 / 1800 |
| Pursuit | `pursuit_rocket.tscn` | 120 → 440, 600, 0.35 | 1.6 for 3.0; `lead_max` 0.8 | 18 | 40, 18 | 6 / 2400 |
| Cluster | `cluster_rocket.tscn` | 120 → 380, 600, 0.35 | 0.7 for 4.0 | 16 | 36, 16 | 4 / 1200 |
| Delayed Warhead | `delayed_warhead.tscn` | 100 → 240, 300, 0.35 | 0.6 for 4.0 | 12 | 110, 30 | 7.0 / 1300 |
| Submunition | `submunition.tscn` | 520 (no `accel`, no boost) | none | 8 | 22, 8 | 1.2 / 600 |

Settings of one kind only:

- **Cluster:** it splits within `split_distance` 260 px of you or at `split_time` 2.0 s, into `cluster_count` 4 on a
  `cluster_fan_deg` 36° fan.
- **Delayed Warhead:** `trigger_radius` 70 px, armed after `prox_arm_seconds` 0.6, `warning_time` 0.4 s. It blinks at
  12 Hz during the warning. Fairness inequality: (trigger + blast) / warning = 450 ≥ 420 px/s (the slowest crosser).
- **All kinds:** `arm_clearance` 8 px past the launcher's clear radius and the rocket's own `body_radius` before the
  impact box opens. A launcher's speed along the launch direction is added to the rocket's.
- A difficulty level moves `turn_rate` up to a ceiling of 1.76 and `lead_max` up to a ceiling of 1.0 (see [difficulty](../../../../docs/game/systems/difficulty.md)); the per-level values are in the table below. A PURSUIT rocket keeps a turn radius of at least 250 px. `guidance_seconds` and `warning_time` are never tagged. `goes_round_cover` and `swaps_blocked_dumb` are off on Easy only.
- Set by the launcher: the pool sizes. The Missile Corvette's are Dumb 3, Pursuit 6, Cluster 3, Warhead 4, and its [document](../../enemies/missile_corvette/ENEMY.md) holds its salvos. Rocket battery mounts fire Dumb and Pursuit rockets, and the Dreadnought's missile rack fires a fan of five Dumb rockets; their documents hold the salvos.

### Per level

The launcher applies its ship's difficulty to the rocket between `acquire()` and `launch()`. The base values are the scenes' exports above; each level multiplies them by the factors of `EnemyDifficulty` (`guidance` 0.75 / 1.0 / 1.15 / 1.2 for `turn_rate`, `lead` 0.6 / 1.0 / 1.2 / 1.2 for `lead_max`), capped by the ceilings. `lead_max` is 0.8 in every steering kind's scene.

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Pursuit `turn_rate` (rad/s, ceiling 1.76) | 1.2 | 1.6 | 1.76 | 1.76 | `pursuit_rocket.tscn` → `turn_rate`; `EnemyRocket.DIFFICULTY_LEVERS` (`guidance`) and `DIFFICULTY_CEILINGS` |
| Cluster `turn_rate` (rad/s) | 0.525 | 0.7 | 0.805 | 0.84 | `cluster_rocket.tscn` → `turn_rate`; `DIFFICULTY_LEVERS` (`guidance`) |
| Delayed Warhead `turn_rate` (rad/s) | 0.45 | 0.6 | 0.69 | 0.72 | `delayed_warhead.tscn` → `turn_rate`; `DIFFICULTY_LEVERS` (`guidance`) |
| `lead_max` (s, ceiling 1.0) | 0.48 | 0.8 | 0.96 | 0.96 | `lead_max` in each steering scene; `DIFFICULTY_LEVERS` (`lead`) and `DIFFICULTY_CEILINGS` |
| `goes_round_cover` | off | on | on | on | `EnemyRocket.DIFFICULTY_VALUES` |

The Dumb rocket and the submunition never steer, so none of these moves them. Registry rules `pursuit_turn_radius` and `rocket_launcher_speed`; gate `test_difficulty_weapons.gd`.

## Implementation

### Owner scripts

- `enemy_rocket.gd` (`EnemyRocket`, an `Area2D`; `enum Kind { DUMB, PURSUIT, CLUSTER, WARHEAD, SUBMUNITION }`): one script,
  `kind` plus exports. A sibling of `EnemyOrdnance`; never in group `enemies`. Its art is nose-up, so `rotation = heading.angle() + PI / 2` and the trail's local +Y exhaust leaves the tail.
- `enemy_rocket_scenes.gd` (`EnemyRocketScenes`): `scene_for(kind)`, `pool_size_for(kind, cfg)` (`count × ceil(max_time /
  cfg.salvo_period_min)`) and `export_of(kind, property, fallback)`, which reads a rocket scene's export without
  instantiating it (the Corvette reads `cruise_speed` for its intercepts).
- `RocketTrail` (`global/components/rocket_trail.gd`): the exhaust, `offset_behind` per scene at the tail of its art. The art is
  `assault/assets/sprites/projectiles/`: `enemy_rocket.png` (Pursuit tinted violet), `enemy_cluster_rocket.png`,
  `enemy_submunition.png`, `enemy_warhead.png`, with a code-built `BlinkLight` glow. The only `_draw()` left is the
  Warhead's blast-radius ring.

### The contract with a launcher

- `launch(dir, aim_point, launcher)`. The launcher answers `launch_velocity()` (its component along `dir` is inherited),
  `rocket_clear_radius()` and, for the two heavy ships, `rockets_pass_through()`. A launcher that answers it true is
  spared through `HitBox.exempt_host`: neither it nor anything under it is hurt or sets the rocket off.
- **Collision, no layer renamed:** the impact `HitBox` is on layer 32 only (`CollisionLayers.PLAYER_ROCKETS`; the name is older than
  enemy rockets), mask 640 (128 | 512), closed until the rocket is `rocket_clear_radius() + body_radius + arm_clearance` from
  the launcher's **current** position. The shoot-down `HurtBox` is on 512 with mask 96. The shoot-down is resolved by the
  rocket's own `area_entered`: a player bullet or missile defuses it; another rocket's HitBox and a `CONTACT` HitBox are ignored.
  An armoured hull lets it through (`ArmorQuery`). The blast is a `ContactBlast` on layer 256.
- **Guidance:** Pursuit steers by lead pursuit (`TargetInfo.intercept`, else `predicted_position(lead_max)`) capped by
  `Steering.turn_toward`. With no player there is no turn. After the window the heading freezes. The turn is at
  `CoverDetour.steer_point()`, not `aim_point()`: one `CoverDetour` per life; `goes_round_cover` false skips it.
  `RocketBatteryMount.pick_kind()` and `MissileCorvetteBrain._roll_kind()` ask `CoverDetour.shot_is_blocked()` after their draws, with `swaps_blocked_dumb` false on Easy.
- **Seeker group:** a steering rocket (`turn_rate > 0`) is in `SeekingOrdnance.ENEMY_GROUP` from `launch()` to `_mark_done()` or
  `reset()`. `jam_guidance(source)` (`EmpPulse.TARGET_SEEKERS`) ends its guidance window.
- **Lifetime:** `ProjectileLifetime` as a child; expiry is a fizzle. After a detonation or a shoot-down `expired` is emitted
  **two physics ticks later** (`_end_after_overlaps()`): an immediate pool recycle made the recycled rocket hit the enemy
  again. A launcher that counts `expired` must allow that lag.
- **Pools:** direct children of the enemy root with `persist_after_owner_death`. Submunitions are unpooled and own themselves,
  one per fan slot, into the Cluster's own container. See [BULLET_POOL.md](../../../../docs/BULLET_POOL.md).
- **Difficulty:** the launcher sets `turn_rate` and `lead_max` on the rocket between `acquire()` and `launch()`
  (`DIFFICULTY_LEVERS`; [global_enemy_ai.md](../../../../docs/architecture/modules/global_enemy_ai.md) → *Enemy difficulty*).
- Code description: [assault.md](../../../../docs/architecture/modules/assault.md) → *Projectiles & bullet pool*.

### Tests

- `tests/integration/test_enemy_rockets.gd` is an intent spec with `tests/helpers/rocket_launcher_fixture.gd` as the launcher.
  - Guidance and dodging are hand-ticked in both harnesses. Shoot-down, friendly fire (impact hurts enemies, plates and
    asteroids; the real player scenes take the blast only) and the pool hand-over run on real physics.
  - Cluster rows: it splits at `split_distance` or `split_time` into a 36° fan of four unpooled, self-freeing submunitions;
    no blast, nothing if shot first, and the split survives a freed launcher.
  - Delayed Warhead rows: a polled trigger, a dead stop, the blink, the fairness rule and the 420 / 700 px/s crossers.
  - The launcher inequality rows read `missile_corvette_config.tres`.
  - In the cover rows, launch a ring of rockets at once: a lone launch costs about 0.12 s.
- `tests/integration/test_enemy_bullet_lifetime.gd`: the lifetime row of every kind.
- `tests/integration/test_escort_bait.gd`: rockets baited into an escort.
