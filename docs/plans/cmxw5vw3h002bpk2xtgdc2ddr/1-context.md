# Context — t5, the deterministic level clock (Phase 15)

Epic plan: `docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md` §2.6 (this task), §2.4 (t3's `AssaultFrame` / `follow_offset()`), §4.1 (allotment 0.9 s).

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/systems/wave_manager/wave_manager.gd` | Section clock in `_process`; `_spawn_with_delay` awaits `create_timer(delay)`; `_spawn_ship` reads `cam.global_position + cam.offset` (shake included) | Becomes `advance()` from `_physics_process`, a pending list, `pending_count()`, `level_seed` stamping, static `spawn_position()` |
| `assault/scenes/systems/level_director/level_director.gd` | DURATION in `_process`; `_wait_tick` from `process_frame`; waits on `Time.get_ticks_msec()` | Physics-frame waits, physics-time deadlines, the clear-wait also waits for `pending_count() == 0` |
| `assault/scenes/levels/edelia/1/level_1_director.gd` | `PROCESS_MODE_ALWAYS`; schedule drained in `_process`; columns built at `:238`; bonus drone at `:192` reads `cam.offset` | `_physics_process` + `paused` guard; columns `physics_clock` + `hit_mask_override = 128`; bonus drone through `spawn_position()` |
| `assault/scenes/hazards/laser_ray/laser_ray.gd` | Warn / active / OFF on `create_timer`; INIT / INCREASE / DISSOLVE ended by `animation_finished` (idle time); 0.1 s re-hit `Timer` on idle | `physics_clock` export counts every phase per physics tick; static `lethal_window()` |
| `assault/scenes/hazards/laser_ray/laser_wall.tscn` | 12 rays, `warn_duration 3.0`, `registers_hazard` | `physics_clock = true`, `hit_mask_override = 128` on all 12 |
| `assault/scenes/structures/turret_group/turret_group.gd` | Spawns members deferred; members get no seed, so each `DefenseTurret` brain randomizes and its mounts draw a random scan offset / dir (`turret_mount.gd:92-97`) | `@export var rng_seed := 0`, forwarded `hash([seed, index])` |
| `assault/scenes/systems/routes/assault_frame.gd` (t3) | `camera(tree)`, `view_offset(cam)` (shake-free on `ArenaCamera`, `offset` on a plain `Camera2D`) | Reused by `spawn_position()` — no second camera lookup |
| `global/enemy_ai/enemy_brain.gd:44,77` | `rng_seed` 0 = randomize, else seed | What the seed stamp writes |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `AssaultFrame.camera()` / `view_offset()` | The camera and its shake-free pan |
| `EncounterDirector._spawn_instance()` (`encounter_director.gd:637-641`) | The precedent for stamping `Brain.rng_seed` before `add_child()` |
| `tests/helpers/level1_slice_replay.gd::ray_timing()` | The SpriteFrames length formula (Σ durations ÷ speed): init 0.2, increase 0.56, dissolve 0.84 s |
| `tests/helpers/enemy_ai_harness.gd` (`HARNESS.assault()`) | Assault rig with an `ArenaCamera` for the turret-group seed row |
| `tests/README.md` → *Gate time* rule 1 | The scaled-clock pattern (time_scale, ticks, max steps scaled together) |

## Conventions that constrain this
- Tests first; real-physics rows on a scaled clock with the originals restored in `after_each`; `check-test-leaks.sh` after touching awaits.
- Clocks: `x -= delta`, over at `x <= 1e-6`. Signals declared with arity. Per-frame logging behind `OS.is_stdout_verbose()`.
- Sanctioned test edits only (task text): `_wm._process` callers, the three wall-clock files' budgets / clock driving / comments.
- The `_cancelled` / `_exit_tree()` seam of `LevelDirector` is kept exactly.
