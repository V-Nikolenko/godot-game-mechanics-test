# Mines — the mine family

**Status:** Implemented

Mines are small charges that sit where they were laid, or drift or creep slowly, arm, warn and go off when a ship comes near. Learn where they lie and keep out of their circles: they stay until something sets them off, and enemies steer round them too.

**Concepts:** [projectiles](../../../../../docs/game/systems/projectiles.md) (shot down, what outlives the launcher) · [hazards](../../../../../docs/game/systems/hazards.md) (how a mine is felt and avoided) · [attack warnings](../../../../../docs/game/systems/attack_warnings.md#other-signs) · [jamming and EMP](../../../../../docs/game/systems/jamming_and_emp.md) (what a pulse or EMP mine does to boost and abilities) · [bombs](../BOMBS.md) (the base every mine shares) · [Mine Layer](../../../enemies/mine_layer/ENEMY.md) · [Bomber](../../../enemies/bomber/ENEMY.md) · [Minefield](../../../hazards/minefield/HAZARD.md) · [scoring](../../../../../docs/game/systems/scoring.md#points-for-kills)

**On this page:** [Design](#design) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Rules of play

- **Not a ship.** A mine is a small round object, never counted as an enemy and never scored.
- **Set off by being near.** Once it has armed, a mine goes off when a ship it is hostile to comes inside its watch circle. A mine laid by an enemy is set off by you only. A mine placed in the world is set off by enemies as well, and its blast hurts both sides.
- **Warning first.** A mine that has been set off blinks for a moment, and the blast follows. The circle shows how far the blast reaches; a pulse or EMP mine also shows its wider effect ring. The colours and circles are on [attack warnings](../../../../../docs/game/systems/attack_warnings.md#other-signs).
- **Shooting it.** One bullet or rocket of yours defuses a mine: a pop and no blast. The chain mine is the exception: a shot sets it off.
- **Enemies steer round it.** Every live mine is a hazard that enemies avoid, with a margin around its watch circle; a ship that does not avoid hazards flies straight in, which is how you lure it ([hazards](../../../../../docs/game/systems/hazards.md#how-enemies-avoid-hazards)). A mine never pushes a ship.
- **They stay.** A mine outlives the ship that laid it ([projectiles](../../../../../docs/game/systems/projectiles.md#what-stays-when-its-owner-dies)). It lasts as long as its layer allows: some end after a time, some never.
- **Big hulls.** A big hull (Heavy Gunship, Carrier, Space Fortress, Dreadnought) is reached where the blast or EMP touches its hull, not its centre; on an armoured one the nearest open part pays.
- **Ending.** A mine that reaches the end of its life fades with no blast.
- **Difficulty.** The mines have no difficulty of their own. What a difficulty changes is how often the layer lays them ([difficulty](../../../../../docs/game/systems/difficulty.md)).

### Proximity mine

The plain mine: it waits where it lies, arms and blasts. It is the Bomber's mine and the Mine Layer's most common one.

### Drifting mine

Drifts slowly along one direction. A drifting mine laid by a ship leaves for good and fades far away; a placed one drifts back and forth within a short leash of its place and never leaves.

### Homing mine

Lies still until you come near, then notices you (an eye opens on it) and creeps toward you slowly, keeps following until you are well away, and stops creeping when it has strayed far from where it was laid.

### Chain mine

When it goes off, every live mine near it is set off a moment later, without its own warning, so a close field goes up as a ripple. Dashed fuse lines join mines that are close enough to chain. A shot sets it off, which is the way to start a ripple from a distance. Only chain mines pass the chain on.

### Pulse mine

Its blast is weak, but it also weakens the boost of every player inside its pulse ring for a few seconds. A violet ring spreads when it goes off.

### EMP mine

It has no blast. It sets off an EMP over a wide area, with a blue-white ring: an enemy-laid mine hits you and seeker rockets; a placed one hits everyone ([jamming and EMP](../../../../../docs/game/systems/jamming_and_emp.md)). The warning shows the radius.

### Who lays them

| Launcher | Kinds | Link |
|---|---|---|
| Mine Layer | proximity, chain, pulse, homing (drifting and EMP only if its weights are raised) | [Mine Layer](../../../enemies/mine_layer/ENEMY.md) |
| Bomber | proximity | [Bomber](../../../enemies/bomber/ENEMY.md) |
| Minefield (placed) | every variant by weight, hostile to both sides | [Minefield](../../../hazards/minefield/HAZARD.md) |

### Rules every mine follows

A mine is never counted as an enemy and never scored; a shot defuses it except a chain mine; a mine is a hazard from the moment it is launched, not while it idles in its pool. The contract, the hazard rules and the traps are under Implementation.

## Stats

Times in s, distances and radii in px, speeds in px/s. A value the launcher overwrites is named "set by" and its page links here.

### Shared by every variant

| Property | Value | Setting |
|---|---|---|
| Arms after | 0.5 | `arm_delay` (set by the Mine Layer and the Bomber at the drop) |
| Watch radius | 80 | `trigger_radius` |
| Warning after being set off | 0.25 | `warning_time` |
| Blast radius / damage | 48 / 30 (pulse 8, EMP 0) | `blast_radius`, `blast_damage` |
| Health | 1 | `Health.max_health` |
| Body radius | 11 | `body_radius` |
| Hazard margin | 60 (the avoided circle is 140) | `hazard_pad` |
| Hazard weight | 1.0 | `avoid_weight` of the registered `HazardInfo` (kind `&"mine"`) |
| Eject | set by the layer | `eject_time` (script default 0.3) |
| Fade when its life ends | 0.3 | `fizzle_time` (script default) |
| Placed | self-owned, life 0 | `placed`, `placed_life` (script defaults false, 0.0) |

### Per variant

| Variant | Scene | Own values | Life | Setting |
|---|---|---|---|---|
| PROXIMITY | `../mine.tscn` | none | 8, backstop 10 | `mine_life`; `ProjectileLifetime` `max_time` |
| DRIFTING | `drifting_mine.tscn` | drifts at 35 along `drift_direction`; unleashed it fizzles after 1400 px; placed it ping-pongs within `drift_leash` | 0 (never), backstop 60 | `drift_speed`, `drift_max_distance`, `drift_leash` (a Minefield sets 120) |
| HOMING | `homing_mine.tscn` | notices within 260, creeps at 60 (turn rate 2.0), keeps the player until 380, holds at 900 from where it was laid | 30, backstop 40 | `notice_radius`, `home_speed`, `home_turn_rate`, `home_lose_radius`, `home_max_distance` |
| CHAIN | `chain_mine.tscn` | sets off every live mine within 150 after 0.2; a shot detonates it; fuse links refreshed every 0.5 s | 30, backstop 40 | `chain_radius`, `chain_delay`, `shot_detonates`; `LINK_REFRESH` constant |
| PULSE | `pulse_mine.tscn` | blast damage 8; on detonation every player within 170 gets a boost disruption of strength 0.6 for 2.5 s; `PulseRing` | 30, backstop 40 | `pulse_radius`, `disrupt_strength`, `disrupt_seconds`, `blast_damage` |
| EMP | `emp_mine.tscn` | blast damage 0; an EMP of radius 190 for 2.0 s; `EmpRing` | 30, backstop 40 | `emp_radius`, `emp_seconds`, `blast_damage` |

The life of a laid mine is overwritten by its layer: the Mine Layer sets Assault 9 s, Open Space 0 with a backstop of 240 s ([Mine Layer](../../../enemies/mine_layer/ENEMY.md#stats)); the Bomber sets 8 s ([Bomber](../../../enemies/bomber/ENEMY.md#stats)); a placed mine has life 0 and no backstop. The proximity mine's backstop of 10 s is its scene's `ProjectileLifetime` and ends one that a layer left with a life of 0.

**Warning rule** (asserted from scene exports for every scene, with a synthetic boundary): `(trigger_radius + effect_radius) / warning_time >= 440 + own_speed` — 512 ≥ 500 for HOMING, 512 ≥ 475 for DRIFTING, 1080 ≥ 440 for EMP.

The longest a mine can live after a drop, `EnemyMineScenes.tail_of(variant, life)`: `min(life + max(fizzle_time, warning + the largest chain_delay), backstop)`, so with the Mine Layer's Assault life 9 s the worst variant is 9 + 0.25 + 0.2 = 9.45 s ([Mine Layer](../../../enemies/mine_layer/ENEMY.md#route-actions)); with life 0 it is unbounded.

Pools: the Mine Layer sizes them with `EnemyMineScenes.pool_size_for(variant, cfg)`: PROXIMITY `max_live_mines + 2`, any other variant with weight above 0 `ceil(max_live_mines × w / sum of weights) + 2`, weight 0 none.

Measured avoidance of one mine (`Steering.context_avoid`): `hazard_avoidance` ≥ 0.8 keeps a ship ≥ 145 px from its centre, 0.6–0.7 skirts it at 90–110 px, 0.5 grazes it; a smaller pad or weight lets a 0.6 ship cut inside the trigger. The same numbers measured at a whole field are on the [minefield's page](../../../hazards/minefield/HAZARD.md#what-enemies-do-at-a-field).

## Implementation

### Owner scripts

- `enemy_mine.gd` — `EnemyMine extends EnemyOrdnance` (all variants), with `enum Variant { PROXIMITY, DRIFTING, HOMING, CHAIN, PULSE, EMP }` (append-only, one scene per variant) and `enum Hostility { PLAYER, ALL }`. `EnemyOrdnance` keeps the bomb paths and exposes `_reset_props()`, `_move_mine()`, `_trigger_seen()` and `_on_detonated()` for the subclass; its contract, the proximity poll and the blast are on [BOMBS.md](../BOMBS.md#implementation). The PROXIMITY scene's script is `EnemyMine` too (`warning_time` 0.25).
- `enemy_mine_scenes.gd` — `EnemyMineScenes`: `scene_for(variant)` is null for an unbuilt variant; `pool_size_for(variant, cfg)` reads the flat weights `w_proximity` … `w_emp` of a config duck-typed; `export_of(variant, property, fallback, node_path)` reads a scene's exports through `PackedScene.get_state()` without instancing it, so a gate never types a number; `tail_of()` and `max_chain_delay()`.
- `pulse_ring.gd` — `PulseRing` (violet expanding `Line2D`, 0.3 s, self-freeing); `emp_ring.gd` — `EmpRing` (blue-white jagged `Line2D`, 0.35 s, self-freeing). Both are spawned into the mine's parent and carry no effect of their own.
- Sprites: `assault/assets/sprites/projectiles/mines/mine_{proximity,drifting,homing,chain,pulse,emp}.png` (24 × 24), `mine_homing_eye.png` (16 × 16), `minefield_beacon.png` (32 × 32), `view: "high top-down"`. No glow is painted in; the armed blink, warning blink, effect ring and chain links are code-drawn over the `Sprite`.

### The contract with a launcher

- **Contract:** `signal expired` once per life, `reset()`, `launch(dir, speed, target_point)`; a pooled mine never frees itself; never in `enemies`, never scored; any player bullet or rocket defuses it (a pop, no blast) except a CHAIN mine, which detonates.
- **Hostility:** PLAYER (laid mines) — layer-128 hurtboxes only, `ContactBlast`. ALL (placed mines) — also a layer-512 area whose `get_parent()` is in group `enemies`, and `Hazards.pulse_damage` for the blast (it hurts both sides). `BaseEnemy` does not join `enemies`: a new enemy that places mines it must see joins the group in its own `_ready()`.
- **Hazard:** `kind = &"mine"`, `radius = trigger_radius + hazard_pad` (140), `avoid_weight` 1.0, registered on `launch()`, **not in `_enter_tree()`** (a pooled mine idles in its `BulletPool`; a mine registered while idle would be a phantom hazard), unregistered in `_mark_done()` / `_exit_tree()` / `retire()` / when a fizzle starts (a fading mine is no hazard), re-registered after a `reparent()`. Any later pooled hazard follows the same rule. A mine never writes a ship's velocity, position or rotation. `is_live()` and `is_fizzling()` read its state. The pre-approved levers on `mine.tscn`, in this order, are `hazard_pad = 0`, then `registers_hazard = false` (neither was needed). No pull, slow or LOS.
- **Lifetime:** `mine_life` 0 = never fizzles; `retire()` fades without a blast and emits `expired`. `placed = true` → self-owned (`expired` → `queue_free`), no `ProjectileLifetime` backstop, `use_world_rect` off too (a mine authored above the Assault corridor does not expire on its first tick), `mine_life = placed_life` (0), set up by a deferred `_start_if_placed()` queued by `_ready()`; the `ProximityArea` mask is set from `hostility` in `launch()`, because Godot readies children before their parent and a `Minefield` configures its children in its own `_ready()`. A lone mine dropped into any scene arms, registers and triggers. `carry_velocity` is added to the reported hazard velocity only.
- **Chain:** a CHAIN detonation calls `chain_trigger(chain_delay)` on every live mine whose centre is within `chain_radius` (found with `Hazards.around`, kind `&"mine"`); a chained mine skips its warning; only CHAIN mines propagate.
- **Pulse and EMP:** a PULSE detonation calls `apply_boost_disruption(strength, seconds)` on every node in group `player` that has the method and whose centre is within `pulse_radius`. An EMP detonation calls `EmpPulse.emit(…, emp_radius, emp_seconds, self)` with `TARGET_PLAYER | TARGET_SEEKERS` for an enemy-laid mine and `TARGET_ALL` for a placed one. A mine with `blast_damage` 0 makes no blast at all.
- **Drifting and homing:** both write `position` only (a hazard, never a ship's velocity), so a moving parent carries them and the Assault corridor needs no physics. A HOMING mine shows its `Eye` sprite while noticing.
- **The Bomber** drops PROXIMITY mines with its own overrides (`arm_delay`, `eject_time`, `mine_life` 8 s); they are hazards now, and no Bomber or level-1 gate needed a lever.
- **The Mine Layer** sets only `arm_delay`, `eject_time` and the life; its pools and the fall back to PROXIMITY are on its page.

### Traps

- `enemy_mine.gd` must not name its own `class_name` (`as EnemyMine`, `Array[EnemyMine]`): the self-reference leaks at exit and fails `verify.sh` with every test green.
- A mine never stands in a section that waits for every enemy to be gone (`ENEMIES_CLEARED`): a persistent mine would hold it open. Layout lint L8 `clears_in_time` counts a laid mine's life.
- A pooled mine must not register in `_enter_tree()`: see the hazard rule above (`test_hazards.gd`, `test_enemy_mines.gd`).

### Tests

`tests/integration/test_enemy_mines.gd` (every variant's trigger, scene numbers, the warning rule, art, chain ripple and boundaries, pulse and EMP application, real-physics rows; both harnesses),
`tests/integration/test_enemy_ordnance.gd` (the unchanged bomb and PROXIMITY paths), `tests/unit/test_emp_pulse.gd`, `tests/integration/test_player_boost_disruption.gd`,
`tests/unit/test_hazards.gd`, `tests/integration/test_minefield.gd`, `tests/integration/test_mine_layer.gd`, `tests/integration/test_route_actions_ordnance.gd` (the `lay` cue), `tests/integration/test_sector_hub_patrol.gd`.

### Files

```text
mines/
├── MINES.md                 ← this file
├── enemy_mine.gd            EnemyMine extends EnemyOrdnance (all variants)
├── enemy_mine_scenes.gd     EnemyMineScenes: scene_for / pool_size_for / export_of / tail_of
├── drifting_mine.tscn  homing_mine.tscn  chain_mine.tscn  pulse_mine.tscn  emp_mine.tscn
├── pulse_ring.gd            PulseRing  (violet expanding Line2D, self-freeing)
└── emp_ring.gd              EmpRing    (blue-white jagged Line2D, self-freeing)
../mine.tscn                 the PROXIMITY variant (the Bomber's mine; same path, no UID)
```
