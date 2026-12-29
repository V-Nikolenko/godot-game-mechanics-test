# Mines — the mine family

**Role:** persistent area denial. A mine sits where it was laid (or drifts / creeps slowly), arms, and detonates when a ship enters its trigger radius; enemies steer round
it through the hazard registry. Laid by the Mine Layer (`assault/scenes/enemies/mine_layer/`) and the Bomber, or placed in a `Minefield`
(`assault/scenes/hazards/minefield/`). The mines' own numbers and code are here; the Mine Layer's passes are in its
[ENEMY.md](../../../enemies/mine_layer/ENEMY.md) and the field in its [HAZARD.md](../../../hazards/minefield/HAZARD.md). What a pulse or EMP mine does
to the player's boost and abilities: [jamming and EMP](../../../../../docs/game/systems/jamming_and_emp.md).

## Files

```
mines/
├── MINES.md                 ← this file
├── enemy_mine.gd            EnemyMine extends EnemyOrdnance (all variants)
├── enemy_mine_scenes.gd     EnemyMineScenes: scene_for / pool_size_for / export_of
├── drifting_mine.tscn  homing_mine.tscn  chain_mine.tscn  pulse_mine.tscn  emp_mine.tscn
├── pulse_ring.gd            PulseRing  (violet expanding Line2D, self-freeing)
└── emp_ring.gd              EmpRing    (blue-white jagged Line2D, self-freeing)
../mine.tscn                 the PROXIMITY variant (the Bomber's mine; same path, no UID)
```

`EnemyMine extends EnemyOrdnance` and has `enum Variant { PROXIMITY, DRIFTING, HOMING, CHAIN, PULSE, EMP }` and `enum Hostility { PLAYER, ALL }`. `EnemyOrdnance` keeps the bomb paths and exposes
`_reset_props()`, `_move_mine()`, `_trigger_seen()` and `_on_detonated()` for the subclass. The PROXIMITY scene's script is `EnemyMine` too (`warning_time` 0.25).
`EnemyMineScenes`: `scene_for(variant)` is null for an unbuilt variant; `pool_size_for(variant, cfg)` reads the flat weights `w_proximity` … `w_emp` of a config duck-typed;
`export_of(variant, property, fallback, node_path)` reads a scene's exports through `PackedScene.get_state()` without instancing it, so a gate never types a number.

Sprites: `assault/assets/sprites/projectiles/mines/mine_{proximity,drifting,homing,chain,pulse,emp}.png` (24 × 24), `mine_homing_eye.png` (16 × 16), `minefield_beacon.png` (32 × 32);
PixelLab `create_image_pixen`, `view: "high top-down"`. No glow is painted in; the armed blink, warning blink, effect ring and chain links are code-drawn over the `Sprite`.

## Variants

`EnemyMine.Variant` is append-only. One scene per variant.

| Variant | Scene | Trigger | Own behaviour | Effect |
|---|---|---|---|---|
| PROXIMITY | `../mine.tscn` | 80 | none | blast 48 / 30 |
| DRIFTING | `drifting_mine.tscn` | 80 | `drift_speed` 35 along `drift_direction` (`drift_max_distance` 1400, or a `drift_leash` ping-pong when placed); `mine_life` 0, backstop 60 s | blast 48 / 30 |
| HOMING | `homing_mine.tscn` | 80 | notices within `notice_radius` 260, creeps at `home_speed` 60 (`home_turn_rate` 2.0), keeps the player until 380, holds at `home_max_distance` 900; `Eye` sprite while noticing | blast 48 / 30 |
| CHAIN | `chain_mine.tscn` | 80 | `chain_trigger(chain_delay 0.2)` on every live mine within `chain_radius` 150; skips its own warning when chained; `shot_detonates`; dashed fuse links, refreshed every 0.5 s | blast 48 / 30 |
| PULSE | `pulse_mine.tscn` | 80 | on detonation `apply_boost_disruption(0.6, 2.5)` on players within `pulse_radius` 170; `PulseRing` | blast 48 / **8** |
| EMP | `emp_mine.tscn` | 80 | on detonation `EmpPulse.emit(…, emp_radius 190, emp_seconds 2.0, self)` with `TARGET_PLAYER \| TARGET_SEEKERS` for an enemy-laid mine and `TARGET_ALL` for a placed one; `EmpRing`; the warning shows the radius | **no blast** |

Shared: `arm_delay` 0.5 s, `warning_time` 0.25 s, `hazard_pad` 60, `body_radius` 11. **Warning rule** (asserted from scene exports for every scene, with a synthetic boundary):
`(trigger_radius + effect_radius) / warning_time >= 440 + own_speed` — 512 ≥ 500 for HOMING, 512 ≥ 475 for DRIFTING, 1080 ≥ 440 for EMP.

## Rules every mine follows

- **Contract:** `signal expired` once per life, `reset()`, `launch(dir, speed, target_point)`; a pooled mine never frees itself; never in `enemies`, never scored; any player bullet or rocket
  defuses it (a pop, no blast) except a CHAIN mine, which detonates.
- **Hostility:** PLAYER (laid mines) — layer-128 hurtboxes only, `ContactBlast`. ALL (placed mines) — also a layer-512 area whose `get_parent()` is in group `enemies`, and
  `Hazards.pulse_damage` for the blast (it hurts both sides). `BaseEnemy` does not join `enemies`: a new enemy that places mines it must see joins the group in its own `_ready()`.
  A big hull (Heavy Gunship, Carrier, Space Fortress, Dreadnought) is reached where the blast or EMP touches its hull, not its centre
  (`HullReach`); on an armoured one the nearest open part pays.
- **Hazard:** `kind = &"mine"`, `radius = trigger_radius + hazard_pad` 60 (140), `avoid_weight` 1.0, registered on `launch()`, **not in `_enter_tree()`** (a pooled mine idles in its `BulletPool`; a mine registered while idle would be a phantom hazard), unregistered in `_mark_done()` / `_exit_tree()` / `retire()` /
  when a fizzle starts (a fading mine is no hazard), re-registered after a `reparent()`. Any later pooled hazard follows the same rule. A mine never writes a ship's velocity, position or rotation. `is_live()` and `is_fizzling()` read its state. The pre-approved levers on `mine.tscn`, in this order, are `hazard_pad = 0`, then `registers_hazard = false` (neither was needed). No pull, slow or LOS. Measured with `Steering.context_avoid` against one mine: `hazard_avoidance` ≥ 0.8 keeps a ship ≥ 145 px from its centre, 0.6–0.7 skirts it at 90–110 px, 0.5 grazes it; a smaller pad or weight lets a 0.6 ship cut inside the trigger. The same numbers measured at a whole field are in the [minefield's document](../../../hazards/minefield/HAZARD.md).
- **Lifetime:** `mine_life` 0 = never fizzles; `retire()` fades without a blast and emits `expired`. `placed = true` → self-owned (`expired` → `queue_free`), no `ProjectileLifetime` backstop, `use_world_rect` off too (a mine authored above the Assault corridor does not expire on its first tick), `mine_life = placed_life` (0), set up by a
  deferred `_start_if_placed()` queued by `_ready()`; the `ProximityArea` mask is set from `hostility` in `launch()`, because Godot readies children before their parent and a `Minefield` configures its children in its own `_ready()`. A lone mine dropped into any scene arms, registers and triggers. `carry_velocity` is added to the reported hazard velocity only.
- **Chain:** a CHAIN detonation calls `chain_trigger(chain_delay)` on every live mine whose centre is within `chain_radius` (found with `Hazards.around`, kind `&"mine"`); a chained mine skips its warning; only CHAIN mines propagate.
- **Trap:** `enemy_mine.gd` must not name its own `class_name` (`as EnemyMine`, `Array[EnemyMine]`): the self-reference leaks at exit and fails `verify.sh` with every test green.
- **The Bomber** drops PROXIMITY mines with its own overrides (`arm_delay`, `eject_time`, `mine_life` 8 s); they are hazards now, and no Bomber or level-1 gate needed a lever.

## Tests

`tests/integration/test_enemy_mines.gd` (every variant's trigger, scene numbers, the warning rule, art, chain ripple and boundaries, pulse and EMP application, real-physics rows; both harnesses),
`tests/integration/test_enemy_ordnance.gd` (the unchanged bomb and PROXIMITY paths), `tests/unit/test_emp_pulse.gd`, `tests/integration/test_player_boost_disruption.gd`,
`tests/unit/test_hazards.gd`, `tests/integration/test_minefield.gd`, `tests/integration/test_mine_layer.gd`, `tests/integration/test_route_actions_ordnance.gd` (the `lay` cue), `tests/integration/test_sector_hub_patrol.gd`.

A mine never stands in a section that waits for every enemy to be gone (`ENEMIES_CLEARED`): a persistent mine would hold it open. Layout lint L8 `clears_in_time` counts a laid mine's life.
