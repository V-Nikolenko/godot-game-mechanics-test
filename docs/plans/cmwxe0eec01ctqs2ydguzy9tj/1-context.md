# Context — Ph12 t7: the Dreadnought's movement

Epic plan: `docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md` §2.1 (phase tracks), §2.7 (movement, rows §2.7.4), §2.15, §2.16. Built on t6 (the shell,
`docs/plans/cmwxe0ee801cpqs2ygkhtpp09/`).

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/dreadnought/dreadnought_brain.gd` | t6 shell brain: phase field, `on_boss_phase(track, id)`, attack gate, bays tick, empty snapshots, `heading()` from `actor.rotation` | t7 fills the movement here (all of it) |
| `assault/scenes/enemies/dreadnought/dreadnought.gd` | root: forwards both tracks to the brain after writing `_dead_engine_side` (+1 port / −1 starboard) on `listing` | the brain reads `dead_engine_side()` from it in `on_boss_phase` |
| `assault/scenes/enemies/dreadnought/dreadnought.tscn` | `EnemyMover`: `max_turn_rate` 2.5, `turn_lerp` 0, accel / braking 0, `constraint_mode` 1 (NONE) | epic §2.7.3 asks AUTO (the corridor filter; t10's ram also assumes it) |
| `assault/scenes/enemies/dreadnought/dreadnought_config.gd/.tres` | flat config; groups Parts … Ram | t7 appends group `Movement` |
| `assault/scenes/enemies/dreadnought/ENEMY.md` | per-entity doc | movement section + the camera-pan known limit |
| `tests/helpers/dreadnought_fixture.gd` | `spawn` (quiet, physics off, `engaged`, `anchor`), `hand_tick` (fortress tick), `kill_part`, `ladder` | every movement row uses it |
| `tests/integration/test_dreadnought.gd` | t6 rows; `BUILT_KEYS = {VISUALS}`; asserts the movement snapshot is `[]` | t7 adds MOVEMENT to `BUILT_KEYS`, updates the shell row |
| `global/enemy_ai/enemy_mover.gd` | single writer; `face_toward` + `max_turn_rate` set the rotation; `request_velocity` with accel 0 is applied as-is; constraint filter last | the brain's heading turn is the only thing that bends the path |
| `assault/scenes/enemies/base_enemy.gd` | `_physics_process`: brain.tick then mover.step; EMP skips the brain and steps the mover | no change |
| `assault/scenes/systems/assault_corridor_constraint.gd` | velocity filter, visible rect x −100…1380, y −380…1100 | the stadium (x 140…1140 centres, y 160…400) lies inside it, so it is a no-op once entered |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `global/enemy_ai/anchor_idle.gd` | IDLE → NOTICING → COMBAT perception with `perceive_radius` / `notice_time` (fortress / Carrier pattern) |
| `global/enemy_ai/target_info.gd` | `TargetInfo.player(tree)`, `predicted_position(t)` (the hunt lead) |
| `assault/scenes/enemies/carrier/carrier_brain.gd` | precedent for engine-count speed / turn factors, `_start()` resolution of mode / anchor |
| `assault/scenes/enemies/space_fortress/fortress_brain.gd` | precedent for Assault ENTER → engaged, `movement_snapshot()` from fields written only in `on_boss_phase` |
| `tests/helpers/enemy_ai_harness.gd` | both harnesses (Assault adds an `ArenaCamera` at (640, 360)) |
| `test_dreadnought.gd::_assert_declared_changes` | the §25 check, extended by adding MOVEMENT to `BUILT_KEYS` |

## Conventions that constrain this

- Brain requests only (`request_velocity`, `face_toward`); gated by `test_enemy_mover_single_writer.gd` (sweeps `*_brain.gd` for receiver writes).
- Clocks are `x -= delta` / accumulators, no timers. Randomness only from `rng` (the seeded side choice).
- Nose local +y; starboard of heading h = `Vector2(-h.y, h.x)`, port = `Vector2(h.y, -h.x)`; starboard turn = heading angle increases.
- Every number in the flat config; snapshot fields written only in `on_boss_phase`.
- Assault: `EnemyWorld.arena(tree) != null`; spawn x is world-anchored by the root before the first tick.
- Gate-time allotment 2.0 s; tests hand-ticked with the fixture's `hand_tick`, quiet spawn.
