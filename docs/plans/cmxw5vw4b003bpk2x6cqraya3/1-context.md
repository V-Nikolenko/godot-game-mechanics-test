# Context — t14: Bombers, Mine Layers and Missile Corvettes drop and launch their ordnance on cue

Epic plan: `docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md` §2.5 (cues, t4) and §2.15 (this task). This file only maps the code.

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/systems/routes/route_actions.gd` | `RouteActions` base: `describe()` / `entry()`, `start` / `tick` / `cancel` / `busy`, helpers `aim_point(lead)`, `in_view()`, `player()`, `_state_light()`; static `script_for_script()` finds `<root basename>_route_actions.gd` | Each family adds one subclass file beside its root script |
| `assault/scenes/systems/routes/route_follower.gd` | Fires cues (`start`), ticks actions after cues on the same physics tick, `cancel()` on route end / actor exit / EMP window start; does **not** tick actions while exiting | Timing reference = `follower.route_time()`; an eased visual (hatch, glow) must be reset in `cancel()` |
| `assault/scenes/enemies/bomber/bomber.gd` | `Bomber.drop(kind, dir, speed, target_point)` — the seam; `_process` rail clock (to delete) | `mines` / `gravity_bomb` / `pursuit_bomb` go through `drop()` |
| `assault/scenes/enemies/bomber/bomber_brain.gd` | RUN phase: light ARMED, mines by distance, gravity bomb along `_heading()`, pursuit bomb at `damped_aim_point` | "as the brain does it": light ARMED while dropping, nose = `sprite_forward_angle_of` |
| `assault/scenes/enemies/bomber/bomber_config.gd` / `.tres` | `rail_bomb_interval` / `rail_bomb_speed` / `rail_bomb_range` (to delete); `gravity_bomb_speed`, `pursuit_launch_speed`, `mine_*`, `gravity_release_lead` | Defaults of the actions |
| `assault/scenes/enemies/mine_layer/mine_layer.gd` | `MineLayer.drop_mine(variant, rest_point)` (Assault life, eject to the rest point), `set_hatch_open()` / `hatch_open()`, `_process` rail clock (to delete) | `lay` seam; hatch |
| `assault/scenes/enemies/mine_layer/mine_layer_brain.gd` | `_ease_hatch()`: hatch open for all of LAY, eased over `config.hatch_seconds`; light ARMED in LAY | `lay` copies this |
| `assault/scenes/enemies/mine_layer/mine_layer_config.gd` | `rail_mine_interval` (to delete); `assault_mine_life` 9.0, `hatch_seconds` | tail, hatch |
| `assault/scenes/enemies/missile_corvette/missile_corvette.gd` | `fire(kind, aim_point)` (alternates tubes), `next_tube_position()`, `set_tube_glow()`, `launch_velocity()` (observed per physics tick while suspended), `_process` rail clock + `RAIL_AIM_RANGE` (to delete) | `salvo` seam |
| `assault/scenes/enemies/missile_corvette/missile_corvette_brain.gd` | `salvo_size(kind)`, TELEGRAPH (light CHARGING, glow `t / telegraph`), SALVO (light ARMED, first rocket on the telegraph's last tick, `_flash` decay over `salvo_gap`, glow `lerp(SALVO_GLOW_FLOOR, 1, flash)`), Warhead pair `± warhead_offset` across | `salvo` copies the lights and glow |
| `missile_corvette_config.gd` / `.tres` | `rail_rocket_interval` (to delete, also in the `.tres`) | |
| `assault/scenes/projectiles/enemy_ordnance/enemy_ordnance.gd` | Mine end: fizzle at `mine_life` (+ `fizzle_time`), or set off → `warning_time` → blast; gravity bomb ends at `_max_travel`; `ProjectileLifetime` backstop | `ordnance_tail` bounds |
| `assault/scenes/projectiles/enemy_ordnance/mines/enemy_mine_scenes.gd` | `EnemyMineScenes.export_of(variant, prop, fallback, node_path)` via `get_state()` | editor-safe tail reads |
| `assault/scenes/projectiles/enemy_rockets/enemy_rocket_scenes.gd` | `EnemyRocketScenes.max_time_of(kind)`, `export_of` | rocket tail |
| `assault/layout/layout_lint.gd:600-615` | L8 takes the max `ordnance_tail` over a copy's cue actions (per action, not per params) | tail must be the worst case over the action's params |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `assault/scenes/enemies/sniper/sniper_route_actions.gd` (t13) | The pattern: subclass, `describe()` reading the shipped `.tres` via `load()`, timing on `follower.route_time()`, light handling, `_end()` idempotent |
| `assault/scenes/enemies/razor_drone/razor_drone_route_actions.gd` (t12) | Same, plus a `fires` action released only in view |
| `tests/integration/test_route_actions_sniper.gd` | Harness: `enemy_ai_harness.gd` Assault world, camera physics off, a `RouteFollower` hand-ticked at 1/64 via `f._physics_process(DT)` |
| `tests/helpers/enemy_ai_harness.gd` | Assault harness: view = (0,0)–(1280,720), the pool container is the harness root |

## Conventions that constrain this
- Route points are view pixels; no `WORLD_SCALE`. Actions aim at the player when they fire, release only while `in_view()`, draw no RNG.
- `describe()` is static data (no actor, no config instance, no tree): shipped `.tres` via `load()`, scene numbers via `get_state()`.
- Flat configs; deleting `rail_*` fields means deleting them from the `.tres` too (only the corvette's `.tres` sets one).
- Sanctioned test edits only in the files §2.15 names; Open Space rows unedited.
- Gate time allotment 0.7 s (× 1.5 ceiling).
