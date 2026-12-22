# Context — t3: AssaultFrame, shake-free view, RouteFollower, EMP on route ships

Epic `cmug256uq0059m52wv34kmb52` (Phase 15), plan task t3, epic plan §2.4 (approved). Builds on t2 (`assault/scenes/systems/routes/`:
`EnemyRoute`, `RouteStop`, `RouteCue`, `RouteSample`, `RouteTimeline`).

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/systems/arena_camera.gd` | Assault camera; pans by `offset`; `_physics_process` writes `offset = _follow_offset + CameraShake.get_offset()` (:146); `enemy_view_rect()` (:102) uses `global_position + offset` | Gets `_applied_shake`, `follow_offset()`, shake-free `enemy_view_rect()` |
| `global/systems/camera_shake.gd` | Autoload; `get_offset()` draws fresh `randf_range` per call while trauma > 0 | Why the view rect jitters today |
| `global/enemy_ai/enemy_world.gd` | `view_rect()` / `projectile_world_rect()` duck-typed over the `assault_arena` group | The end rule reads these; unchanged |
| `assault/scenes/enemies/base_enemy.gd` | `suspend_ai()` (:161), `answers_emp()` (:184, `is_ai_driven()`), `apply_emp()` (:192, calls `_mover.halt()` + `_brain.on_emp_started()` on a start), `_step_emp()` (:218), `_physics_process` counts the EMP window (:130) | Gets `set_route_driven` / `is_route_driven`, `answers_emp` widened, brain guard in `apply_emp`, `step_emp` public |
| `assault/scenes/enemies/carrier/carrier.gd` | `apply_emp()` override (:149) calls `_carrier_brain.on_emp_refreshed()` on a refresh | Needs the suspended-brain guard |
| `space_fortress.gd:454`, `dreadnought.gd:439`, `jamming_structure.gd:71` | Other `apply_emp()` overrides; all only call `super` (brain call lives in the base) | Covered by the base guard; no edit |
| `global/ship_modules/emp_blast_module.gd` | `try_activate()` routes by `answers_emp()`; else `_stun_enemy()` = `PROCESS_MODE_DISABLED` + `SceneTreeTimer` 5 s | Route ships must take the `apply_emp` path |
| `assault/scenes/enemies/enemy_path_mover.gd` | The old rail: suspension sequence (:62–71), rotation `vel.angle() - sprite_forward_angle_of` | Reference for the follower's suspension sequence and facing |
| `global/enemy_ai/enemy_mover.gd:365` | `EnemyMover.sprite_forward_angle_of(node)` | Follower facing convention |
| `global/components/contact_profile.gd` | `set_armed()` / `is_armed()` (RAMMING / EXPLOSIVE / ARMOR only) | "contact armed" assertion |
| `assault/scenes/systems/routes/route_timeline.gd` | `sample(t)`, `total_time()`, `cue_time(cue)` | The follower's only motion source |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `tests/helpers/fixture_enemy.tscn` + `fixture_brain.gd` | BaseEnemy with mover and a counting brain (`tick_count`, `suspended_count`, `emp_started_count`); no shapes (the test adds a body + hurtbox circle) |
| `tests/helpers/enemy_ai_harness.gd` | `assault()` root with an `ArenaCamera` at (640, 360) and a player in group `player` |
| `test_emp_blast_module.gd` / `test_enemy_emp.gd` | The 8× real-physics clock helper and the real-bullet pattern (`bullet.tscn`, rotation 0 flies up, `expired -> queue_free`) |
| `BaseEnemy.suspend_ai()` | Brain `on_suspended()` once, mover halt, contact armed, EMP cleared |

## Conventions that constrain this
- Routes are view pixels; no `WORLD_SCALE`. Clock rule `x -= delta`, over at `x <= 1e-6`.
- Signals declared with arity; per-frame prints behind `OS.is_stdout_verbose()`.
- The follower is the single writer of a route ship's position / rotation; the mover is halted and not stepped.
- Existing gates stay green unedited (`test_emp_blast_module.gd`, `test_enemy_emp.gd`, camera tests). No existing test reads `CameraShake` inside `enemy_view_rect()` (grep: only `test_camera_shake.gd`, the boost verb, the specialist pin, load integrity reference the autoload).
